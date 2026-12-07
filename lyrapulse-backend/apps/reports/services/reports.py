"""Read-only report builders that reuse the project's attendance and shift rules."""
import datetime as dt
from collections import defaultdict
from dataclasses import dataclass

from django.db.models import Q
from django.utils import timezone

from apps.accounts.scope import scope_queryset
from apps.attendance import admin_services as attendance_services
from apps.attendance.admin_serializers import employee_name
from apps.attendance.bulk_adjustment_api import _week_off_pairs
from apps.attendance.models import Attendance, AttendanceAdjustment
from apps.employees.models import Employee
from apps.shifts.models import ShiftAssignment


REPORT_TITLES = {
    "attendance-master": "Attendance Master",
    "daily-punch": "Daily Punch Report",
    "shift-wise": "Shift Wise Report",
    "working-hours": "Working Hours Report",
    "muster": "Muster Report",
    "branch-wise-punch": "Branch Wise Punch Report",
    "leave-taken": "Leave Taken Report",
}


@dataclass(frozen=True)
class ReportFilters:
    start: dt.date
    end: dt.date
    branch: int | None = None
    search: str = ""
    page: int = 1
    page_size: int = 10
    ordering: str = "employee_name"
    employees: tuple = ()
    roles: tuple = ()
    shifts: tuple = ()
    date_from: dt.date | None = None
    date_to: dt.date | None = None


def report_dates(filters):
    return [filters.start + dt.timedelta(days=i) for i in range((filters.end - filters.start).days + 1)]


def _employee_queryset(user, filters):
    query = scope_queryset(
        Employee.objects.select_related("user", "branch", "department", "designation"),
        user, "branch",
    )
    if filters.branch:
        query = query.filter(branch_id=filters.branch)
    if filters.search:
        for term in filters.search.strip().split():
            query = query.filter(
                Q(employee_code__icontains=term) | Q(display_name__icontains=term)
                | Q(user__first_name__icontains=term) | Q(user__last_name__icontains=term)
            )
    historical = (
        Q(attendance_records__attendance_date__range=(filters.start, filters.end))
        | Q(attendance_adjustments__attendance_date__range=(filters.start, filters.end))
        | (Q(shift_assignments__effective_from__lte=filters.end)
           & (Q(shift_assignments__effective_to__isnull=True) | Q(shift_assignments__effective_to__gte=filters.start)))
    )
    eligible = Q(is_active=True, user__is_active=True) & (
        Q(joining_date__isnull=True) | Q(joining_date__lte=filters.end)
    )
    query = query.filter(eligible | historical).distinct()
    order = filters.ordering
    descending = order.startswith("-")
    key = order.lstrip("-")
    fields = {
        "employee_name": ("user__first_name", "user__last_name", "employee_code"),
        "employee_code": ("employee_code", "pk"),
        "designation": ("designation__name", "user__first_name", "employee_code"),
        "attendance_date": ("employee_code",),
    }
    if key in fields:
        sort_fields = fields[key]
        query = query.order_by(*[f"{'-' if descending else ''}{field}" for field in sort_fields])
    else:
        query = query.order_by("employee_code", "pk")
    return query


def _page(items, filters, paginate=True):
    total = len(items)
    total_pages = max(1, (total + filters.page_size - 1) // filters.page_size)
    if paginate:
        offset = (filters.page - 1) * filters.page_size
        items = items[offset:offset + filters.page_size]
    return items, {"count": total, "page": filters.page, "page_size": filters.page_size, "total_pages": total_pages}


def _employees(user, filters, paginate=True):
    queryset = _employee_queryset(user, filters)
    total = queryset.count()
    if paginate:
        offset = (filters.page - 1) * filters.page_size
        employees = list(queryset[offset:offset + filters.page_size])
    else:
        employees = list(queryset)
    total_pages = max(1, (total + filters.page_size - 1) // filters.page_size)
    return employees, {"count": total, "page": filters.page, "page_size": filters.page_size, "total_pages": total_pages}


def _employee_payload(employee):
    return {
        "id": employee.pk,
        "employee_code": employee.employee_code,
        "name": employee_name(employee),
        "role": employee.designation.name if employee.designation_id else "",
        "department": employee.department.name if employee.department_id else "",
        "branch": employee.branch.name if employee.branch_id else "",
        "branch_id": employee.branch_id,
    }


def _attendance_map(employee_ids, filters):
    grouped = defaultdict(list)
    rows = (Attendance.objects.filter(
        employee_id__in=employee_ids, attendance_date__range=(filters.start - dt.timedelta(days=1), filters.end + dt.timedelta(days=1))
    ).prefetch_related("actions").order_by("attendance_date", "check_in_at", "pk"))
    assignments = defaultdict(list)
    for assignment in ShiftAssignment.objects.filter(
        employee_id__in=employee_ids, effective_from__lte=filters.end,
    ).filter(Q(effective_to__isnull=True) | Q(effective_to__gte=filters.start - dt.timedelta(days=1))).select_related("shift").order_by("employee_id", "-effective_from", "-pk"):
        assignments[assignment.employee_id].append(assignment)
    for row in rows:
        work_date = row.attendance_date
        if row.check_in_at:
            previous_day = work_date - dt.timedelta(days=1)
            local_in = timezone.localtime(row.check_in_at)
            if local_in.date() == work_date:
                for assignment in assignments.get(row.employee_id, ()):
                    if assignment.shift.branch_id != row.branch_id or assignment.effective_from > previous_day or (assignment.effective_to and assignment.effective_to < previous_day):
                        continue
                    revision = assignment.shift.schedule_for(previous_day)
                    schedule = revision.days.filter(weekday=previous_day.strftime("%A").upper()).first() if revision else None
                    if schedule and schedule.is_working and schedule.ends_next_day and local_in.time() <= schedule.end_time:
                        work_date = previous_day
                    break
        grouped[(row.employee_id, work_date)].append(row)
    return grouped


def _central_calculations(employees, dates, attendance):
    """Calculate each employee/date once; all report shapes read the same result map."""
    from apps.attendance.calculation_service import calculate_attendance_day
    employee_ids = [employee.pk for employee in employees]
    adjustments = AttendanceAdjustment.objects.filter(
        employee_id__in=employee_ids, attendance_date__in=dates,
    ).values_list("employee_id", "attendance_date", "code") if employee_ids else []
    adjusted = {(employee_id, day): code for employee_id, day, code in adjustments}
    week_offs = _week_off_pairs(employee_ids, dates)
    result = {}
    for employee in employees:
        for day in dates:
            sessions = attendance.get((employee.pk, day), [])
            branch_id = sessions[0].branch_id if sessions else employee.branch_id
            key = (employee.pk, day)
            result[key] = calculate_attendance_day(
                employee, day, sessions, branch_id=branch_id,
                adjustment=adjusted.get(key), week_off=key in week_offs,
            )
    return result


def _first_last_punches(sessions):
    return attendance_services.attendance_first_last_punches(sessions)


def _total_working_seconds(sessions):
    return attendance_services.total_working_seconds(sessions)


def _format_duration(seconds):
    return attendance_services.format_duration(seconds)


def _break_seconds(sessions):
    return attendance_services.total_break_seconds(sessions)


def _punch_times(sessions):
    first, last = _first_last_punches(sessions)
    return (
        timezone.localtime(first).strftime("%I:%M %p") if first else "-",
        timezone.localtime(last).strftime("%I:%M %p") if last else "-",
    )


def _master_row(row):
    attendance = row.attendance
    first, last = _first_last_punches(row.sessions)
    classification = getattr(row, "classification", None)
    employee = row.employee
    calculation = getattr(row, "calculation", None)
    recorded_seconds = _total_working_seconds(row.sessions)
    seconds = calculation.actual_work_seconds if calculation and recorded_seconds is not None else recorded_seconds
    if calculation and calculation.incomplete_session_count and not calculation.completed_session_count:
        seconds = None
    return {
        "employee": {"id": employee.pk, "employee_code": employee.employee_code,
                     "name": employee_name(employee)},
        "branch": {"id": employee.branch_id, "name": employee.branch.name} if employee.branch_id else None,
        "department": {"id": employee.department_id, "name": employee.department.name} if employee.department_id else None,
        "designation": {"id": employee.designation_id, "name": employee.designation.name} if employee.designation_id else None,
        "attendance_date": row.attendance_date.isoformat(), "day": row.attendance_date.strftime("%A"),
        "status": calculation.primary_status if calculation else row.status,
        "classification": calculation.primary_status if calculation else classification,
        "classification_display": calculation.as_dict()["primary_status_display"] if calculation else classification,
        "calculation": calculation.as_dict() if calculation else None,
        "state": attendance.state.value if attendance else Attendance.State.NOT_CHECKED_IN.value,
        "has_check_in": attendance is not None, "has_check_out": bool(attendance and attendance.check_out_at),
        "check_in_at": timezone.localtime(attendance.check_in_at).isoformat() if attendance else None,
        "check_out_at": timezone.localtime(attendance.check_out_at).isoformat() if attendance and attendance.check_out_at else None,
        "working_seconds": seconds, "working_hours_display": _format_duration(seconds),
        "first_punch_at": timezone.localtime(first).isoformat() if first else None,
        "last_punch_at": timezone.localtime(last).isoformat() if last else None,
        "total_break_seconds": calculation.confirmed_break_seconds if calculation else _break_seconds(row.sessions),
        "break_hours_display": _format_duration(calculation.confirmed_break_seconds if calculation else _break_seconds(row.sessions)) if (calculation.confirmed_break_seconds if calculation else _break_seconds(row.sessions)) else "-",
    }


def _attach_master_classifications(rows):
    """Attach shift-aware payroll classifications using attendance sources.

    Keep this adapter inside Reports so it also works with attendance service versions
    that do not expose the newer `attendance_master_classifications` helper.
    """
    if not rows:
        return
    # Attach a post-midnight punch to the prior shift work date when an explicit
    # overnight schedule says the work session belongs there. Punch records remain unchanged.
    from types import SimpleNamespace
    mapped = _attendance_map(
        {row.employee.pk for row in rows},
        SimpleNamespace(start=min(row.attendance_date for row in rows), end=max(row.attendance_date for row in rows)),
    )
    for row in rows:
        row.sessions = mapped.get((row.employee.pk, row.attendance_date), [])
        row.attendance = row.sessions[-1] if row.sessions else None
    employee_ids = {row.employee.pk for row in rows}
    dates = {row.attendance_date for row in rows}
    adjustments = AttendanceAdjustment.objects.filter(
        employee_id__in=employee_ids, attendance_date__in=dates
    ).values_list("employee_id", "attendance_date", "code")
    adjusted = {(employee_id, day): code for employee_id, day, code in adjustments}
    week_offs = _week_off_pairs(employee_ids, dates)
    from apps.attendance.calculation_service import calculate_attendance_day
    for row in rows:
        row.calculation = calculate_attendance_day(
            row.employee, row.attendance_date, row.sessions,
            branch_id=(row.attendance.branch_id if row.attendance else row.employee.branch_id),
            adjustment=adjusted.get((row.employee.pk, row.attendance_date)),
            week_off=(row.employee.pk, row.attendance_date) in week_offs,
        )


def _report_rows(report, user, filters, paginate=True):
    dates = report_dates(filters)

    if report == "attendance-master":
        service_filters = attendance_services.AttendanceFilters(
            branch=filters.branch, search=filters.search,
            ordering=filters.ordering if filters.ordering in attendance_services.ORDERING_CHOICES else "-attendance_date",
        )
        rows = attendance_services.AttendanceRowSequence(
            user, attendance_services.days_in_range(filters.start, filters.end,
                newest_first=service_filters.ordering != "attendance_date"), service_filters,
        )
        count = len(rows)
        if paginate:
            offset = (filters.page - 1) * filters.page_size
            page_rows = rows[offset:offset + filters.page_size]
        else:
            page_rows = rows[:count]
        _attach_master_classifications(page_rows)
        result_rows = [_master_row(row) for row in page_rows]
        total_pages = max(1, (count + filters.page_size - 1) // filters.page_size)
        return {"results": result_rows, "count": count, "page": filters.page,
                "page_size": filters.page_size, "total_pages": total_pages, "dates": dates}

    if report == "leave-taken":
        from apps.leaves.models import LeaveRequest
        leaves = scope_queryset(
            LeaveRequest.objects.select_related("employee__user", "employee__designation", "employee__department", "branch"),
            user, "branch",
        ).filter(
            status=LeaveRequest.Status.APPROVED,
            start_date__lte=filters.end, end_date__gte=filters.start,
        )
        if filters.branch:
            leaves = leaves.filter(branch_id=filters.branch)
        if filters.employees:
            leaves = leaves.filter(employee_id__in=filters.employees)
        if filters.roles:
            leaves = leaves.filter(employee__designation_id__in=filters.roles)
        if filters.search:
            for term in filters.search.strip().split():
                leaves = leaves.filter(
                    Q(employee__employee_code__icontains=term)
                    | Q(employee__display_name__icontains=term)
                    | Q(employee__user__first_name__icontains=term)
                    | Q(employee__user__last_name__icontains=term)
                )
        order = filters.ordering
        descending = order.startswith("-")
        key = order.lstrip("-")
        order_field = {
            "employee_name": "employee__user__first_name",
            "employee_code": "employee__employee_code",
            "attendance_date": "start_date",
        }.get(key, "start_date")
        leaves = leaves.order_by(f"{'-' if descending else ''}{order_field}", "pk")
        count = leaves.count()
        if paginate:
            offset = (filters.page - 1) * filters.page_size
            leaves = leaves[offset:offset + filters.page_size]
        leave_rows = list(leaves)
        leave_employees = list({item.employee_id: item.employee for item in leave_rows}.values())
        leave_attendance = _attendance_map([item.pk for item in leave_employees], filters) if leave_employees else {}
        leave_calculations = _central_calculations(leave_employees, dates, leave_attendance)
        output = []
        for leave in leave_rows:
            overlap_start = max(leave.start_date, filters.start)
            overlap_end = min(leave.end_date, filters.end)
            days = leave.total_days if leave.duration == "HALF_DAY" else (overlap_end - overlap_start).days + 1
            output.append({
                "id": leave.pk, "employee_id": leave.employee_id,
                "employee_code": leave.employee.employee_code, "name": employee_name(leave.employee),
                "role": leave.employee.designation.name if leave.employee.designation_id else "",
                "department": leave.employee.department.name if leave.employee.department_id else "",
                "branch": leave.branch.name, "leave_type": leave.leave_type,
                "start_date": leave.start_date.isoformat(), "end_date": leave.end_date.isoformat(),
                "days": days, "status": leave.get_status_display(),
                "attendance_calculations": [
                    leave_calculations[(leave.employee_id, day)].as_dict()
                    for day in dates if leave.start_date <= day <= leave.end_date
                ],
            })
        total_pages = max(1, (count + filters.page_size - 1) // filters.page_size)
        return {"results": output, "count": count, "page": filters.page, "page_size": filters.page_size,
                "total_pages": total_pages, "dates": dates, "source_available": True,
                "attendance_calculation_available": True, "leave_classification_integration_available": True}

    employees, meta = _employees(user, filters, paginate=paginate)
    employee_ids = [employee.pk for employee in employees]
    payloads = {employee.pk: _employee_payload(employee) for employee in employees}
    attendance = _attendance_map(employee_ids, filters) if employee_ids else {}
    calculations = _central_calculations(employees, dates, attendance)

    if report in ("daily-punch", "branch-wise-punch", "working-hours"):
        output = []
        for employee in employees:
            daily_values = []
            day_calculations = []
            total_seconds = 0
            total_break_seconds = 0
            completed_sessions = 0
            for day in dates:
                sessions = attendance.get((employee.pk, day), [])
                calculation = calculations[(employee.pk, day)]
                day_calculations.append(calculation.as_dict())
                total_break_seconds += calculation.confirmed_break_seconds
                if report == "daily-punch":
                    daily_values.append(_punch_times(sessions)[0])
                else:
                    seconds = calculation.actual_work_seconds if calculation.completed_session_count else None
                    total_seconds += seconds or 0
                    completed_sessions += calculation.completed_session_count
                    daily_values.append(_format_duration(seconds) or "-")
            output.append({**payloads[employee.pk], "values": daily_values,
                           "calculations": day_calculations,
                           "total_working_seconds": (total_seconds if completed_sessions else None) if report == "working-hours" else None,
                           "total_working_display": (_format_duration(total_seconds) if completed_sessions else "-") if report == "working-hours" else None,
                           "total_break_display": _format_duration(total_break_seconds) if report == "working-hours" and total_break_seconds > 0 else "-" if report == "working-hours" else None})
        return {"results": output, **meta, "dates": dates, "source_available": True}

    if report == "shift-wise":
        employees, _ = _employees(user, filters, paginate=False)
        employee_ids = [employee.pk for employee in employees]
        payloads = {employee.pk: _employee_payload(employee) for employee in employees}
        attendance = _attendance_map(employee_ids, filters) if employee_ids else {}
        calculations = _central_calculations(employees, dates, attendance)
        assignments = list(ShiftAssignment.objects.filter(
            employee_id__in=employee_ids, effective_from__lte=filters.end,
        ).filter(Q(effective_to__isnull=True) | Q(effective_to__gte=filters.start))
         .select_related("shift").prefetch_related("week_offs", "shift__schedule_revisions__days")
         .order_by("employee_id", "-effective_from", "-pk"))
        assignments_by_employee = defaultdict(list)
        revisions = defaultdict(list)
        for assignment in assignments:
            assignments_by_employee[assignment.employee_id].append(assignment)
            for revision in assignment.shift.schedule_revisions.all():
                if revision not in revisions[assignment.shift_id]:
                    revisions[assignment.shift_id].append(revision)
        output = []
        for employee in employees:
            for day in dates:
                assignment = next((item for item in assignments_by_employee[employee.pk]
                                   if item.effective_from <= day and (item.effective_to is None or item.effective_to >= day)), None)
                if assignment is None:
                    continue
                revision = max((item for item in revisions[assignment.shift_id] if item.effective_from <= day),
                               key=lambda item: item.effective_from, default=None)
                weekday = day.strftime("%A").upper()
                schedule = next((item for item in revision.days.all() if item.weekday == weekday), None) if revision else None
                sessions = attendance.get((employee.pk, day), [])
                calculation = calculations[(employee.pk, day)]
                first, last = _punch_times(sessions)
                working_seconds = calculation.actual_work_seconds if calculation.completed_session_count else None
                break_seconds = calculation.confirmed_break_seconds
                output.append({**payloads[employee.pk], "date": day.isoformat(), "day": day.strftime("%A"),
                    "employee_id": employee.pk, "role_id": employee.designation_id,
                    "shift_id": assignment.shift_id,
                    "shift": assignment.shift.name, "from": schedule.start_time.strftime("%I:%M %p") if schedule and schedule.start_time else "-",
                    "to": schedule.end_time.strftime("%I:%M %p") if schedule and schedule.end_time else "-",
                    "ends_next_day": bool(schedule and schedule.ends_next_day),
                    "break_from": schedule.break_start_time.strftime("%I:%M %p") if schedule and schedule.break_start_time else "-",
                    "break_to": schedule.break_end_time.strftime("%I:%M %p") if schedule and schedule.break_end_time else "-",
                    "first_punch": first, "last_punch": last,
                    "total_working_display": _format_duration(working_seconds),
                    "primary_status": calculation.primary_status,
                    "primary_status_display": calculation.as_dict()["primary_status_display"],
                    "calculation": calculation.as_dict(),
                    "total_break_display": _format_duration(break_seconds) if break_seconds > 0 else "-",
                    "is_working_day": schedule.is_working if schedule else None})
        filter_options = {
            "employees": sorted({(row["employee_id"], row["name"], row["employee_code"]) for row in output}, key=lambda item: item[1].lower()),
            "roles": sorted({(row["role_id"] or 0, row["role"] or "Unassigned") for row in output}, key=lambda item: (item[1] or "").lower()),
            "dates": sorted({row["date"] for row in output}),
            "shifts": sorted({(row["shift_id"], row["shift"]) for row in output}, key=lambda item: item[1].lower()),
        }
        output = [row for row in output
                  if (not filters.employees or row["employee_id"] in filters.employees)
                  and (not filters.roles or (row["role_id"] or 0) in filters.roles)
                  and (not filters.shifts or row["shift_id"] in filters.shifts)
                  and (not filters.date_from or row["date"] >= filters.date_from.isoformat())
                  and (not filters.date_to or row["date"] <= filters.date_to.isoformat())]
        descending = filters.ordering.startswith("-")
        order_key = filters.ordering.lstrip("-")
        sort_keys = {
            "employee_name": lambda row: (row["name"].casefold(), row["date"]),
            "employee_code": lambda row: (row["employee_code"].casefold(), row["date"]),
            "designation": lambda row: ((row["role"] or "").casefold(), row["name"].casefold(), row["date"]),
            "attendance_date": lambda row: (row["date"], row["name"].casefold()),
            "shift": lambda row: (row["shift"].casefold(), row["name"].casefold(), row["date"]),
        }
        if order_key in sort_keys:
            if order_key == "designation":
                assigned = [row for row in output if row["role"]]
                unassigned = [row for row in output if not row["role"]]
                assigned.sort(key=sort_keys[order_key], reverse=descending)
                output = assigned + unassigned
            else:
                output.sort(key=sort_keys[order_key], reverse=descending)
        output, meta = _page(output, filters, paginate)
        return {"results": output, **meta, "dates": dates, "filter_options": filter_options, "source_available": True}

    if report == "muster":
        dates = report_dates(filters)
        adjustments = AttendanceAdjustment.objects.filter(
            employee_id__in=employee_ids, attendance_date__range=(filters.start, filters.end)
        ).values_list("employee_id", "attendance_date", "code") if employee_ids else []
        adjusted = {(employee_id, day): code for employee_id, day, code in adjustments}
        week_offs = _week_off_pairs(employee_ids, dates)
        output = []
        for employee in employees:
            statuses, full, half, absent, week_off, exception_days, leave = [], 0, 0, 0, 0, 0, 0
            for day in dates:
                key = (employee.pk, day)
                calculation = calculations[key]
                code = calculation.primary_status
                statuses.append(code)
                full += code == "FD"
                half += code == "HD"
                absent += code == "A"
                week_off += code == "WO"
                exception_days += code in {
                    "MISSING_PUNCH", "BELOW_HALF_DAY", "POLICY_CONFIGURATION_ERROR",
                    "AUTO_CLASSIFICATION_DISABLED", "MINIMUM_WORK_NOT_MET", "SCHEDULE_UNAVAILABLE",
                    "ATTENDANCE_CONFLICT", "LEAVE_CONFLICT",
                }
                leave += calculation.leave_status == "APPROVED"
            holiday_days = sum(bool(calculations[(employee.pk, day)].holiday_id) for day in dates)
            output.append({**payloads[employee.pk], "full_days": full, "half_days": half,
                "absent_days": absent, "week_off_days": week_off,
                "exception_days": exception_days, "review_days": exception_days, "leave_days": leave,
                "holiday_days": holiday_days, "values": statuses,
                "calculations": [calculations[(employee.pk, day)].as_dict() for day in dates]})
        return {"results": output, **meta, "dates": dates, "source_available": True,
                "leave_holiday_source_available": True}

    raise ValueError(f"Unsupported report: {report}")


def build_report(report, user, query, paginate=True):
    filters = ReportFilters(
        start=query["start_date"], end=query["end_date"], branch=query.get("branch"),
        search=query.get("search", "").strip(), page=query.get("page", 1),
        page_size=query.get("page_size", 10), ordering=query.get("ordering", "employee_name"),
        employees=tuple(query.get("employees", ())), roles=tuple(query.get("roles", ())),
        shifts=tuple(query.get("shifts", ())), date_from=query.get("date_from"), date_to=query.get("date_to"),
    )
    data = _report_rows(report, user, filters, paginate=paginate)
    data["start_date"] = filters.start
    data["end_date"] = filters.end
    data["branch"] = filters.branch
    return data


