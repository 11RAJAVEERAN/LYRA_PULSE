"""Shared, audited attendance edits used by the admin log and day-adjustment API."""
import datetime as dt
from collections import defaultdict
from types import SimpleNamespace

from django.db import transaction
from django.db.models import Q
from django.utils import timezone
from rest_framework.exceptions import NotFound, ValidationError

from apps.accounts.scope import scope_queryset
from apps.branches.models import Branch
from apps.employees.models import Employee
from apps.shifts.models import ShiftAssignment, ShiftScheduleRevision

from .models import (
    Attendance, AttendanceAdjustment, AttendanceAdjustmentAudit, AttendanceEvent,
    AttendancePunchAudit,
)


def week_off_pairs(employee_ids, days):
    days = list(days)
    if not employee_ids or not days:
        return set()
    start, end = min(days), max(days)
    assignments = {}
    query = ShiftAssignment.objects.filter(employee_id__in=employee_ids, effective_from__lte=end).filter(
        Q(effective_to__isnull=True) | Q(effective_to__gte=start)
    ).prefetch_related("week_offs").order_by("employee_id", "-effective_from", "-pk")
    for assignment in query:
        assignments.setdefault(assignment.employee_id, []).append((
            assignment.effective_from, assignment.effective_to,
            {week_off.weekday for week_off in assignment.week_offs.all()},
        ))
    return {
        (employee_id, day)
        for employee_id in employee_ids
        for day in days
        if any(
            effective_from <= day and (effective_to is None or effective_to >= day)
            and day.strftime("%A").upper() in week_offs
            for effective_from, effective_to, week_offs in assignments.get(employee_id, [])
        )
    }


def _scoped_employees(user):
    return scope_queryset(
        Employee.objects.select_related("user", "branch", "department", "designation"), user, "branch"
    )


def get_scoped_employee(user, employee_id):
    employee = _scoped_employees(user).filter(pk=employee_id).first()
    if employee is None:
        raise NotFound("Employee not found.")
    return employee


def _validate_branch_scope(user, branch_id):
    if branch_id is None:
        raise ValidationError({"branch_id": "A branch is required for attendance changes."})
    branch = scope_queryset(Branch.objects.filter(pk=branch_id), user, "id").first()
    if branch is None:
        raise ValidationError({"branch_id": "Branch is outside your access scope."})
    return branch


def _local_timestamp(day, punch_time):
    value = timezone.make_aware(dt.datetime.combine(day, punch_time), timezone.get_current_timezone())
    if value > timezone.now():
        raise ValidationError({"time": "Future attendance punches cannot be created or edited."})
    return value


def _validate_day(employee, day):
    if day > timezone.localdate():
        raise ValidationError({"attendance_date": "Future attendance dates cannot be changed."})
    if employee.joining_date and day < employee.joining_date:
        raise ValidationError({"attendance_date": "Attendance cannot be added before the employee's joining date."})


def _validate_session_sequence(sessions):
    ordered = sorted(sessions, key=lambda row: (row.check_in_at, row.pk or 0))
    for index, session in enumerate(ordered):
        if session.check_out_at is not None and session.check_out_at <= session.check_in_at:
            raise ValidationError({"time": "Each Out punch must be later than its In punch."})
        if index < len(ordered) - 1:
            next_session = ordered[index + 1]
            if session.check_out_at is None:
                raise ValidationError({"time": "An open session must be completed before another In punch."})
            if next_session.check_in_at <= session.check_out_at:
                raise ValidationError({"time": "Attendance sessions cannot overlap or contain duplicate consecutive punches."})


def _working_seconds(sessions):
    values = []
    for session in sessions:
        if session.check_out_at is None:
            values.append(None)
            continue
        seconds = int((session.check_out_at - session.check_in_at).total_seconds())
        values.append(seconds if seconds >= 0 else None)
    return None if not any(value is not None for value in values) else sum(value or 0 for value in values)


def _duration(seconds):
    if seconds is None:
        return None
    hours, remainder = divmod(seconds, 3600)
    return f"{hours:02d}h {remainder // 60:02d}m"


def _break_seconds(sessions):
    from .admin_services import total_break_seconds

    return total_break_seconds(sessions)


def _effective_first_last(sessions):
    if not sessions:
        return None, None
    punches = [row.check_in_at for row in sessions if row.check_in_at]
    punches.extend(row.check_out_at for row in sessions if row.check_out_at and row.check_out_at >= row.check_in_at)
    return min(punches) if punches else None, max(punches) if punches else None
    return min(punches) if punches else None, max(punches) if len(punches) > 1 else None


def _label(code):
    return {
        "FD": "Full Day",
        "HD": "Half Day",
        "A": "Absent",
        "WO": "Week Off",
        "LV": "Leave",
    }.get(code, code)


def _full_day_credited_working_seconds(employee, attendance_date):
    from .calculation_service import calculate_attendance_day

    calculation = calculate_attendance_day(
        employee,
        attendance_date,
        [],
        branch_id=employee.branch_id,
    )
    scheduled_minutes = calculation.scheduled_net_work_minutes
    if (
        calculation.shift_id is None
        or calculation.scheduled_start is None
        or calculation.scheduled_end is None
        or scheduled_minutes is None
        or scheduled_minutes <= 0
    ):
        raise ValidationError({
            "attendance_date": (
                "A valid working shift must be assigned to this employee "
                "for the selected date before marking Full Day."
            )
        })
    return scheduled_minutes * 60


def _schedule_for_day(employee, attendance_date, assignments=None, revisions=None):
    if assignments is None:
        assignments = list(ShiftAssignment.objects.filter(
            employee=employee, effective_from__lte=attendance_date,
        ).filter(Q(effective_to__isnull=True) | Q(effective_to__gte=attendance_date))
          .select_related("shift").order_by("-effective_from", "-pk"))
    assignment = next((item for item in assignments
                       if item.shift.branch_id == employee.branch_id), None)
    if assignment is None:
        return None
    if revisions is None:
        revision = assignment.shift.schedule_revisions.filter(
            effective_from__lte=attendance_date,
        ).prefetch_related("days").order_by("-effective_from", "-pk").first()
        revision_days = list(revision.days.all()) if revision else []
    else:
        applicable = [item for item in revisions.get(assignment.shift_id, [])
                      if item.effective_from <= attendance_date]
        revision_days = list(max(applicable, key=lambda item: (item.effective_from, item.pk)).days.all()) if applicable else []
    if not revision_days:
        return None
    day = next((item for item in revision_days
                if item.weekday == attendance_date.strftime("%A").upper() and item.is_working
                and item.start_time and item.end_time), None)
    if day is None:
        day = next((item for item in sorted(revision_days, key=lambda item: item.weekday)
                    if item.is_working and item.start_time and item.end_time), None)
    return day


def _is_full_shift(employee, attendance_date, sessions, schedule):
    completed = [session for session in sessions if session.check_out_at]
    if not completed:
        return False
    if schedule is None:
        # Keep the existing full-day default when no effective shift schedule exists.
        return True
    local_end = dt.datetime.combine(attendance_date, schedule.end_time)
    if schedule.ends_next_day:
        local_end += dt.timedelta(days=1)
    shift_end = timezone.make_aware(local_end, timezone.get_current_timezone())
    if max(session.check_out_at for session in completed) >= shift_end:
        return True
    expected = schedule.scheduled_working_seconds
    if expected is None:
        return False
    return (_working_seconds(sessions) or 0) >= expected


def apply_attendance_classifications(rows, adjustments, week_offs, approved_leaves=None):
    """Set the same shift-aware classification for Attendance Master and reports."""
    rows = list(rows)
    if not rows:
        return rows
    approved_leaves = approved_leaves or {}
    employee_ids = {row.employee.pk for row in rows}
    dates = [row.attendance_date for row in rows]
    start, end = min(dates), max(dates)
    assignments_by_employee = defaultdict(list)
    assignments = ShiftAssignment.objects.filter(
        employee_id__in=employee_ids, effective_from__lte=end,
    ).filter(Q(effective_to__isnull=True) | Q(effective_to__gte=start)).select_related("shift").order_by(
        "employee_id", "-effective_from", "-pk",
    )
    for assignment in assignments:
        assignments_by_employee[assignment.employee_id].append(assignment)
    shift_ids = {item.shift_id for items in assignments_by_employee.values() for item in items}
    revisions_by_shift = defaultdict(list)
    for revision in ShiftScheduleRevision.objects.filter(
        shift_id__in=shift_ids, effective_from__lte=end,
    ).prefetch_related("days").order_by("shift_id", "effective_from", "pk"):
        revisions_by_shift[revision.shift_id].append(revision)

    for row in rows:
        key = (row.employee.pk, row.attendance_date)
        adjustment = adjustments.get(key)
        schedule = _schedule_for_day(
            row.employee, row.attendance_date,
            assignments=assignments_by_employee.get(row.employee.pk, []), revisions=revisions_by_shift,
        )
        full_shift = _is_full_shift(row.employee, row.attendance_date, row.sessions, schedule)
        if full_shift and adjustment is None:
            row.classification = "FD"
        elif adjustment:
            row.classification = adjustment
        elif key in week_offs and not row.sessions:
            row.classification = "WO"
        elif key in approved_leaves and not row.sessions:
            row.classification = "LV"
        else:
            row.classification = "A"
    return rows


def _iso(value):
    return timezone.localtime(value).isoformat() if value else None


def get_attendance_log(user, *, employee_id, branch_id, start_date, end_date, selected_date):
    employee = get_scoped_employee(user, employee_id)
    if branch_id is not None:
        _validate_branch_scope(user, branch_id)
        if employee.branch_id != branch_id and not Attendance.objects.filter(
            employee=employee, branch_id=branch_id, attendance_date__range=(start_date, end_date)
        ).exists():
            raise NotFound("Employee attendance not found in this branch.")
    sessions = list(Attendance.objects.filter(
        employee=employee, attendance_date__range=(start_date, end_date)
    ).select_related("branch").prefetch_related("actions").order_by("attendance_date", "check_in_at", "pk"))
    adjustments = {
        item.attendance_date: item
        for item in AttendanceAdjustment.objects.filter(employee=employee, attendance_date__range=(start_date, end_date))
    }
    audits = list(AttendancePunchAudit.objects.filter(
        employee=employee, attendance_date__range=(start_date, end_date)
    ).select_related("actor").order_by("changed_at", "pk"))
    audits_by_attendance = {}
    for audit in audits:
        audits_by_attendance.setdefault(audit.attendance_id, []).append({
            "operation": audit.operation,
            "action": audit.punch_action,
            "previous_at": _iso(audit.previous_at),
            "new_at": _iso(audit.new_at),
            "actor": audit.actor.full_name or audit.actor.phone_number,
            "changed_at": _iso(audit.changed_at),
            "reason": audit.reason,
        })
    adjustment_audits = defaultdict(list)
    for item in AttendanceAdjustmentAudit.objects.filter(
        employee=employee, attendance_date__range=(start_date, end_date)
    ).select_related("actor").order_by("changed_at", "pk"):
        adjustment_audits[item.attendance_date].append({
            "previous_code": item.previous_code,
            "new_code": item.new_code,
            "actor": item.actor.full_name or item.actor.phone_number,
            "changed_at": _iso(item.changed_at),
            "reason": item.reason,
        })
    by_day = {}
    for session in sessions:
        by_day.setdefault(session.attendance_date, []).append(session)
    dates = [start_date + dt.timedelta(days=offset) for offset in range((end_date - start_date).days + 1)]
    week_offs = week_off_pairs({employee.pk}, dates)
    classification_rows = {
        day: SimpleNamespace(employee=employee, attendance_date=day, sessions=by_day.get(day, []))
        for day in dates
    }
    from apps.leaves.models import LeaveRequest

    approved_leaves = {}
    for leave in (
        LeaveRequest.objects.filter(
            employee=employee,
            status=LeaveRequest.Status.APPROVED,
            start_date__lte=end_date,
            end_date__gte=start_date,
        ).order_by("-applied_at", "-pk")
    ):
        for day in dates:
            key = (employee.pk, day)
            if leave.start_date <= day <= leave.end_date and key not in approved_leaves:
                approved_leaves[key] = leave
    apply_attendance_classifications(
        list(classification_rows.values()),
        {(employee.pk, day): item.code for day, item in adjustments.items()},
        week_offs,
        approved_leaves,
    )
    from .calculation_service import calculate_attendance_day

    calculations = {}
    for day in dates:
        adjustment = adjustments.get(day)
        calculations[day] = calculate_attendance_day(
            employee,
            day,
            by_day.get(day, []),
            branch_id=employee.branch_id,
            adjustment=adjustment.code if adjustment else None,
            week_off=(employee.pk, day) in week_offs,
        )
    can_edit = user.role == user.Role.SUPERADMIN or user.has_perm("employees.change_employee")
    output = []
    for day in dates:
        day_sessions = by_day.get(day, [])
        adjustment = adjustments.get(day)
        code = classification_rows[day].classification
        first, last = _effective_first_last(day_sessions)
        work_seconds = _working_seconds(day_sessions)
        break_seconds = _break_seconds(day_sessions)
        output.append({
            "date": day.isoformat(),
            "day": day.strftime("%A"),
            "classification": code,
            "classification_display": _label(code),
            "adjusted": adjustment is not None,
            "editable": not employee.joining_date or day >= employee.joining_date,
            "first_punch_at": _iso(first),
            "last_punch_at": _iso(last),
            "working_seconds": work_seconds,
            "working_hours_display": _duration(work_seconds),
            "break_seconds": break_seconds,
            "break_hours_display": _duration(break_seconds),
            "credited_working_seconds": (
                adjustment.credited_working_seconds if adjustment else None
            ),
            "calculation": calculations[day].as_dict(),
            "adjustment_audit": adjustment_audits.get(day, []),
            "sessions": [{
                "id": session.pk,
                "branch_id": session.branch_id,
                "source": session.source,
                "check_in_at": _iso(session.check_in_at),
                "check_out_at": _iso(session.check_out_at),
                "actions": [{
                    "action": action.action, "method": action.method,
                    "occurred_at": _iso(action.occurred_at), "actor_id": action.actor_id,
                } for action in session.actions.all()],
                "audit": audits_by_attendance.get(session.pk, []),
            } for session in day_sessions],
        })
    branch = employee.branch
    return {
        "employee": {
            "id": employee.pk,
            "employee_code": employee.employee_code,
            "name": (f"{employee.user.first_name} {employee.user.last_name}".strip()
                     or employee.display_name or employee.employee_code),
            "branch_id": branch.pk if branch else None,
            "branch_name": branch.name if branch else None,
        },
        "branch_id": branch_id or (branch.pk if branch else None),
        "selected_date": selected_date.isoformat(),
        "start_date": start_date.isoformat(),
        "end_date": end_date.isoformat(),
        "can_edit": can_edit,
        "dates": output,
    }


def _locked_employee(actor, employee_id, attendance_date):
    # Employee scope joins nullable relations (department/designation). Lock only the
    # employee row so PostgreSQL does not try to FOR UPDATE the nullable join side.
    employee = _scoped_employees(actor).select_for_update(of=("self",)).filter(pk=employee_id).first()
    if employee is None:
        raise NotFound("Employee not found.")
    _validate_day(employee, attendance_date)
    return employee


def _audit_punch(*, attendance, action, operation, previous_at, new_at, actor, reason=""):
    return AttendancePunchAudit.objects.create(
        attendance=attendance, employee=attendance.employee, branch=attendance.branch,
        attendance_date=attendance.attendance_date, punch_action=action, operation=operation,
        previous_at=previous_at, new_at=new_at, actor=actor, reason=reason,
    )


@transaction.atomic
def update_attendance_punch(actor, *, attendance_id, employee_id, branch_id, attendance_date, action, punch_time, reason=""):
    employee = _locked_employee(actor, employee_id, attendance_date)
    branch = _validate_branch_scope(actor, branch_id)
    attendance = Attendance.objects.select_for_update().filter(
        pk=attendance_id, employee=employee, attendance_date=attendance_date
    ).select_related("branch").first()
    if attendance is None:
        raise NotFound("Attendance session not found.")
    if branch.pk not in {employee.branch_id, attendance.branch_id}:
        raise ValidationError({"branch_id": "Branch does not match this attendance session."})
    field = "check_in_at" if action == AttendanceEvent.Action.CHECK_IN else "check_out_at"
    previous_at = getattr(attendance, field)
    if previous_at is None:
        raise ValidationError({"action": "This punch does not exist. Use Add Punch to create it."})
    new_at = _local_timestamp(attendance_date, punch_time)
    if new_at == previous_at:
        return attendance

    sessions = list(Attendance.objects.select_for_update().filter(
        employee=employee, attendance_date=attendance_date
    ).order_by("check_in_at", "pk"))
    sessions = [attendance if session.pk == attendance.pk else session for session in sessions]
    if action == AttendanceEvent.Action.CHECK_IN:
        attendance.check_in_at = new_at
    else:
        attendance.check_out_at = new_at
    _validate_session_sequence(sessions)
    attendance.save(update_fields=(field, "updated_at"))
    _audit_punch(
        attendance=attendance, action=action, operation=AttendancePunchAudit.Operation.UPDATE,
        previous_at=previous_at, new_at=new_at, actor=actor, reason=reason,
    )
    return attendance


@transaction.atomic
def add_attendance_punch(actor, *, employee_id, branch_id, attendance_date, action, punch_time, reason=""):
    employee = _locked_employee(actor, employee_id, attendance_date)
    branch = _validate_branch_scope(actor, branch_id)
    if employee.branch_id != branch.pk:
        raise ValidationError({"branch_id": "New manual punches must use the employee's current branch."})
    new_at = _local_timestamp(attendance_date, punch_time)
    sessions = list(Attendance.objects.select_for_update().filter(
        employee=employee, attendance_date=attendance_date
    ).order_by("check_in_at", "pk"))

    if action == AttendanceEvent.Action.CHECK_IN:
        attendance = Attendance(
            employee=employee, branch=branch, attendance_date=attendance_date,
            check_in_at=new_at, source="MANUAL", created_by=actor,
        )
        _validate_session_sequence([*sessions, attendance])
        attendance.save()
        AttendanceEvent.objects.create(
            attendance=attendance, action=action, method=AttendanceEvent.Method.MANUAL,
            actor=actor, occurred_at=new_at,
        )
        previous_at = None
    else:
        attendance = next((session for session in reversed(sessions) if session.check_out_at is None), None)
        if attendance is None:
            raise ValidationError({"action": "There is no open session to check out."})
        attendance.check_out_at = new_at
        _validate_session_sequence(sessions)
        attendance.save(update_fields=("check_out_at", "updated_at"))
        AttendanceEvent.objects.create(
            attendance=attendance, action=action, method=AttendanceEvent.Method.MANUAL,
            actor=actor, occurred_at=new_at,
        )
        previous_at = None

    _audit_punch(
        attendance=attendance, action=action, operation=AttendancePunchAudit.Operation.ADD,
        previous_at=previous_at, new_at=new_at, actor=actor, reason=reason,
    )
    return attendance


@transaction.atomic
def apply_attendance_adjustments(actor, changes):
    employee_ids = {item["employee_id"] for item in changes}
    employee_queryset = _scoped_employees(actor)
    employees = list(employee_queryset.filter(pk__in=employee_ids))
    employee_map = {employee.pk: employee for employee in employees}
    if employee_ids - employee_map.keys():
        raise ValidationError({"employees": "One or more employees do not exist or are outside your branch access."})
    pre_joining = [
        {"employee_id": item["employee_id"], "attendance_date": item["attendance_date"].isoformat(),
         "message": "This employee had not joined yet."}
        for item in changes
        if employee_map[item["employee_id"]].joining_date
        and item["attendance_date"] < employee_map[item["employee_id"]].joining_date
    ]
    if pre_joining:
        raise ValidationError({"changes": pre_joining})

    locked_employees = list(employee_queryset.select_for_update(of=("self",)).filter(pk__in=employee_ids).order_by("pk"))
    if len(locked_employees) != len(employee_ids):
        raise ValidationError({"employees": "One or more employees are no longer available in your branch access."})
    employee_map = {employee.pk: employee for employee in locked_employees}
    dates = {item["attendance_date"] for item in changes}
    existing = {
        (item.employee_id, item.attendance_date): item
        for item in AttendanceAdjustment.objects.select_for_update().filter(
            employee_id__in=employee_ids, attendance_date__in=dates,
        )
    }
    present_keys = set(Attendance.objects.filter(
        employee_id__in=employee_ids, attendance_date__in=dates,
    ).values_list("employee_id", "attendance_date"))
    week_offs = week_off_pairs(employee_ids, dates)
    from apps.leaves.models import LeaveRequest

    approved_leave_keys = set()
    change_dates_by_employee = defaultdict(set)
    for item in changes:
        change_dates_by_employee[item["employee_id"]].add(item["attendance_date"])
    for leave in LeaveRequest.objects.filter(
        employee_id__in=employee_ids,
        status=LeaveRequest.Status.APPROVED,
        start_date__lte=max(dates),
        end_date__gte=min(dates),
    ):
        approved_leave_keys.update(
            (leave.employee_id, day)
            for day in change_dates_by_employee[leave.employee_id]
            if leave.start_date <= day <= leave.end_date
        )
    changed = 0
    for item in changes:
        key = (item["employee_id"], item["attendance_date"])
        adjustment = existing.get(key)
        old_code = adjustment.code if adjustment else (
            AttendanceAdjustment.Code.FULL_DAY if key in present_keys
            else AttendanceAdjustment.Code.WEEK_OFF if key in week_offs
            else "LV" if key in approved_leave_keys
            else AttendanceAdjustment.Code.ABSENT
        )
        credited_working_seconds = (
            _full_day_credited_working_seconds(
                employee_map[item["employee_id"]],
                item["attendance_date"],
            )
            if item["code"] == AttendanceAdjustment.Code.FULL_DAY
            else None
        )
        if adjustment is not None and old_code == item["code"]:
            if adjustment.credited_working_seconds == credited_working_seconds:
                continue
            adjustment.credited_working_seconds = credited_working_seconds
            adjustment.updated_by = actor
            adjustment.reason = item.get("reason", "")
            adjustment.save(update_fields=(
                "credited_working_seconds", "updated_by", "reason", "updated_at",
            ))
            changed += 1
            continue
        if adjustment:
            adjustment.code = item["code"]
            adjustment.credited_working_seconds = credited_working_seconds
            adjustment.updated_by = actor
            adjustment.reason = item.get("reason", "")
            adjustment.save(update_fields=(
                "code", "credited_working_seconds", "updated_by", "reason", "updated_at",
            ))
        else:
            adjustment = AttendanceAdjustment.objects.create(
                employee=employee_map[item["employee_id"]], attendance_date=item["attendance_date"],
                code=item["code"], credited_working_seconds=credited_working_seconds,
                updated_by=actor, reason=item.get("reason", ""),
            )
            existing[key] = adjustment
        AttendanceAdjustmentAudit.objects.create(
            adjustment=adjustment, employee=employee_map[item["employee_id"]],
            attendance_date=item["attendance_date"], previous_code=old_code,
            new_code=item["code"], actor=actor, reason=item.get("reason", ""),
        )
        changed += 1
    return changed


@transaction.atomic
def remove_attendance_adjustment(actor, *, employee_id, attendance_date):
    employee = _locked_employee(actor, employee_id, attendance_date)
    adjustment = AttendanceAdjustment.objects.select_for_update().filter(
        employee=employee,
        attendance_date=attendance_date,
    ).first()
    if adjustment is None:
        raise NotFound("No manual attendance correction exists for this date.")

    sessions = list(
        Attendance.objects.filter(
            employee=employee,
            attendance_date=attendance_date,
        ).order_by("check_in_at", "pk")
    )
    row = SimpleNamespace(
        employee=employee,
        attendance_date=attendance_date,
        sessions=sessions,
    )
    from apps.leaves.models import LeaveRequest

    approved_leave = LeaveRequest.objects.filter(
        employee=employee,
        status=LeaveRequest.Status.APPROVED,
        start_date__lte=attendance_date,
        end_date__gte=attendance_date,
    ).first()
    original = apply_attendance_classifications(
        [row],
        {},
        week_off_pairs({employee.pk}, [attendance_date]),
        {(employee.pk, attendance_date): approved_leave} if approved_leave else {},
    )[0].classification
    previous_code = adjustment.code
    adjustment.delete()
    AttendanceAdjustmentAudit.objects.create(
        adjustment=None,
        employee=employee,
        attendance_date=attendance_date,
        previous_code=previous_code,
        new_code=original,
        actor=actor,
        reason="Manual attendance correction removed.",
    )
    return {
        "employee_id": employee.pk,
        "attendance_date": attendance_date.isoformat(),
        "restored_code": original,
    }
