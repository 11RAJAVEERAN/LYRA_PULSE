"""Shared, on-demand attendance calculation. Scheduled breaks never fabricate break punches."""
from dataclasses import asdict, dataclass
from datetime import datetime, timedelta, timezone as dt_timezone
from decimal import Decimal, ROUND_FLOOR

from django.utils import timezone

from apps.shifts.models import ShiftAssignment
from .admin_services import attendance_first_last_punches
from .models import AttendanceAdjustment
from .policy_services import resolve_policy_for_date

ATTENDANCE_STATUS_LABELS = {
    "FD": "FD",
    "HD": "HD",
    "A": "Absent",
    "WO": "Weekly Off",
    "HOLIDAY": "Holiday",
    "LEAVE": "Leave",
    "MISSING_PUNCH": "Missing Punch",
    "BELOW_HALF_DAY": "Below Half-Day",
    "AUTO_CLASSIFICATION_DISABLED": "Automatic Classification Disabled",
    "POLICY_CONFIGURATION_ERROR": "Attendance Rule Configuration Error",
    "MINIMUM_WORK_NOT_MET": "Minimum Work Time Not Met",
    "SCHEDULE_UNAVAILABLE": "Shift Schedule Unavailable",
    "ATTENDANCE_CONFLICT": "Attendance Conflict",
    "LEAVE_CONFLICT": "Leave and Attendance Conflict",
}


def attendance_status_display(code):
    return ATTENDANCE_STATUS_LABELS.get(code, code or "-")


@dataclass(frozen=True)
class AttendanceCalculation:
    employee_id: int
    work_date: str
    shift_id: int | None
    policy_id: int | None
    policy_version_id: int | None
    scheduled_start: str | None
    scheduled_end: str | None
    scheduled_gross_minutes: int | None
    scheduled_paid_break_minutes: int | None
    scheduled_unpaid_break_minutes: int | None
    scheduled_net_work_minutes: int | None
    actual_work_minutes: int
    actual_work_seconds: int
    session_count: int
    completed_session_count: int
    incomplete_session_count: int
    confirmed_break_seconds: int
    actual_paid_break_minutes: int | None
    actual_unpaid_break_minutes: int | None
    net_work_minutes: int
    net_work_seconds: int
    primary_status: str
    is_late: bool | None
    late_minutes: int | None
    late_duration_display: str | None
    is_early_out: bool | None
    early_out_minutes: int | None
    is_missing_punch: bool
    calculation_status: str
    review_reasons: tuple
    calculated_at: str
    week_off: bool
    leave_status: str | None
    leave_type: str | None
    leave_duration: str | None
    leave_conflict: bool
    holiday_id: int | None
    holiday_name: str | None
    holiday_kind: str | None
    holiday_worked: bool
    holiday_overtime_eligible: bool
    comp_off_eligible: bool

    def as_dict(self):
        data = asdict(self)
        data["review_reasons"] = list(self.review_reasons)
        data["primary_status_display"] = attendance_status_display(self.primary_status)
        return data


def _minutes(seconds):
    return int((Decimal(max(0, seconds or 0)) / Decimal(60)).to_integral_value(rounding=ROUND_FLOOR))


def _aware(day, value):
    if not value:
        return None
    return timezone.make_aware(datetime.combine(day, value), timezone.get_current_timezone())


def _duration_seconds(start, end):
    if timezone.is_aware(start) and timezone.is_aware(end):
        start, end = start.astimezone(dt_timezone.utc), end.astimezone(dt_timezone.utc)
    return int((end - start).total_seconds())


def _actual_work_seconds(sessions):
    intervals = []
    for session in sessions:
        if session.check_in_at and session.check_out_at and session.check_out_at >= session.check_in_at:
            start = session.check_in_at.astimezone(dt_timezone.utc)
            end = session.check_out_at.astimezone(dt_timezone.utc)
            intervals.append((start, end))
    intervals.sort()
    seconds, overlap, boundary = 0, False, None
    for start, end in intervals:
        if boundary is not None and start < boundary[1]:
            overlap = True
            boundary = (boundary[0], max(boundary[1], end))
        else:
            if boundary is not None:
                seconds += int((boundary[1] - boundary[0]).total_seconds())
            boundary = (start, end)
    if boundary is not None:
        seconds += int((boundary[1] - boundary[0]).total_seconds())
    return seconds, overlap


def _confirmed_break_seconds(sessions):
    """Count gaps only when a later check-in confirms the preceding check-out."""
    ordered = sorted(
        (session for session in sessions if session.check_in_at),
        key=lambda session: (session.check_in_at, session.pk or 0),
    )
    total = 0
    for previous, following in zip(ordered, ordered[1:]):
        if previous.check_out_at and following.check_in_at >= previous.check_out_at:
            total += _duration_seconds(previous.check_out_at, following.check_in_at)
    return total


def _actual_break_seconds_in_work(sessions, actual_breaks, break_type):
    """Subtract an actual unpaid break only where it overlaps recorded work intervals."""
    work = [
        (session.check_in_at.astimezone(dt_timezone.utc), session.check_out_at.astimezone(dt_timezone.utc))
        for session in sessions
        if session.check_in_at and session.check_out_at and session.check_out_at >= session.check_in_at
    ]
    breaks = sorted(
        (start.astimezone(dt_timezone.utc), end.astimezone(dt_timezone.utc))
        for start, end, kind in (actual_breaks or [])
        if kind == break_type and end > start
    )
    return sum(
        max(0, int((min(work_end, break_end) - max(work_start, break_start)).total_seconds()))
        for work_start, work_end in work
        for break_start, break_end in breaks
    )


def _threshold_seconds(policy_version, prefix, scheduled_seconds):
    kind = getattr(policy_version, f"{prefix}_threshold_type")
    value = getattr(policy_version, f"{prefix}_threshold_value")
    if kind is None or value is None or scheduled_seconds is None:
        return None
    if kind == "FIXED_HOURS":
        return int(Decimal(value) * 3600)
    return int((Decimal(scheduled_seconds) * Decimal(value) / 100).to_integral_value(rounding=ROUND_FLOOR))


def calculate_attendance_day(employee, work_date, sessions, *, branch_id=None, adjustment=None, week_off=False, actual_breaks=None):
    """Calculate once per employee/date and pass this result to all attendance report views.

    Actual work is the sum of completed punch sessions. Session gaps are already excluded;
    scheduled breaks are only used to form the scheduled net denominator and are never
    deducted from actual work. Actual break fields remain unavailable until real events exist.
    Manual audited adjustment codes override automatic primary status, while flags/durations
    continue to be calculated from punch evidence.
    """
    sessions = list(sessions or [])
    branch_id = branch_id or next((s.branch_id for s in sessions if getattr(s, "branch_id", None)), None) or employee.branch_id
    assignment = (ShiftAssignment.objects.filter(employee=employee, effective_from__lte=work_date)
                  .filter(__import__("django.db.models", fromlist=["Q"]).Q(effective_to__isnull=True) | __import__("django.db.models", fromlist=["Q"]).Q(effective_to__gte=work_date))
                  .filter(shift__branch_id=branch_id).select_related("shift").order_by("-effective_from", "-pk").first()) if branch_id else None
    shift = assignment.shift if assignment else None
    schedule = shift.schedule_for(work_date).days.filter(weekday=work_date.strftime("%A").upper()).first() if shift and shift.schedule_for(work_date) else None
    resolved = resolve_policy_for_date(employee, work_date, branch_id=branch_id, shift_id=shift.pk if shift else None)
    version = resolved["version"] if resolved else None
    start = _aware(work_date, schedule.start_time) if schedule and schedule.is_working else None
    end = _aware(work_date + timedelta(days=1 if schedule and schedule.ends_next_day else 0), schedule.end_time) if schedule and schedule.is_working else None
    gross = _duration_seconds(start, end) if start and end else None
    breaks = list(version.breaks.filter(is_active=True).filter(__import__("django.db.models", fromlist=["Q"]).Q(shift=shift) | __import__("django.db.models", fromlist=["Q"]).Q(shift__isnull=True))) if version else []
    # Shift-specific definitions replace policy-wide definitions for that shift.
    if shift and any(item.shift_id == shift.pk for item in breaks):
        breaks = [item for item in breaks if item.shift_id == shift.pk]
    paid = sum(_duration_seconds(_aware(work_date, b.start_time), _aware(work_date, b.end_time)) for b in breaks if b.break_type == "PAID")
    unpaid = sum(_duration_seconds(_aware(work_date, b.start_time), _aware(work_date, b.end_time)) for b in breaks if b.break_type == "UNPAID")
    # Legacy single break participates only if no versioned break definitions exist.
    if not breaks and schedule and schedule.break_start_time and schedule.break_end_time:
        break_start_day = work_date + timedelta(days=1 if schedule.ends_next_day and schedule.break_start_time <= schedule.start_time else 0)
        break_end_day = work_date + timedelta(days=1 if schedule.ends_next_day and schedule.break_end_time <= schedule.start_time else 0)
        unpaid = _duration_seconds(_aware(break_start_day, schedule.break_start_time), _aware(break_end_day, schedule.break_end_time))
    scheduled_net = max(0, gross - unpaid) if gross is not None else None
    actual_seconds, overlapping_sessions = _actual_work_seconds(sessions)
    actual_unpaid_overlap_seconds = _actual_break_seconds_in_work(sessions, actual_breaks, "UNPAID") if actual_breaks is not None else 0
    net_actual_seconds = max(0, actual_seconds - actual_unpaid_overlap_seconds)
    first, last = attendance_first_last_punches(sessions)
    late_minutes = None
    is_late = None
    reasons = []
    if not schedule or not start:
        reasons.append("SCHEDULE_UNAVAILABLE")
    elif first and version and version.grace_period_enabled and version.grace_period_minutes is not None:
        late_seconds = max(0, _duration_seconds(start, first))
        late_minutes = _minutes(late_seconds)
        is_late = late_seconds > version.grace_period_minutes * 60
    elif first and version and not version.grace_period_enabled:
        late_seconds = max(0, _duration_seconds(start, first)) if start else 0
        late_minutes, is_late = _minutes(late_seconds), late_seconds > 0
    else:
        reasons.append("LATE_RULE_UNAVAILABLE")
    late_display = None
    if late_minutes is not None:
        if version and version.late_duration_display == "HOURS_MINUTES":
            hours, minutes = divmod(late_minutes, 60)
            late_display = f"{hours}h {minutes}m"
        else:
            late_display = f"{late_minutes} min"
    early_out_minutes = None
    is_early_out = None
    if end and last:
        early_seconds = max(0, _duration_seconds(last, end))
        early_out_minutes = _minutes(early_seconds)
        is_early_out = early_seconds > 0
    elif not end:
        reasons.append("EARLY_OUT_UNAVAILABLE")
    missing = any(
        getattr(s, "check_in_at", None) is None or getattr(s, "check_out_at", None) is None
        for s in sessions
    )
    if missing:
        reasons.append("MISSING_PUNCH")
    if overlapping_sessions:
        reasons.append("OVERLAPPING_PUNCH_SESSIONS")
    if adjustment is None:
        adjustment = AttendanceAdjustment.objects.filter(employee=employee, attendance_date=work_date).values_list("code", flat=True).first()

    from apps.leaves.models import LeaveRequest
    leave = LeaveRequest.objects.filter(
        employee=employee, start_date__lte=work_date, end_date__gte=work_date,
    ).order_by("-applied_at", "-pk").first()
    approved_leave = leave if leave and leave.status == LeaveRequest.Status.APPROVED else None
    from .models import Holiday
    holiday = Holiday.objects.filter(organization_id=employee.branch.organization_id, holiday_date=work_date).filter(
        __import__("django.db.models", fromlist=["Q"]).Q(branch__isnull=True)
        | __import__("django.db.models", fromlist=["Q"]).Q(branch_id=branch_id)
    ).order_by("-branch_id").first()
    leave_conflict = False

    def legacy_classification():
        """Use the established fallback where no automatic policy thresholds apply."""
        from types import SimpleNamespace
        from .attendance_adjustment_service import apply_attendance_classifications

        legacy_row = SimpleNamespace(employee=employee, attendance_date=work_date, sessions=sessions)
        key = (employee.pk, work_date)
        apply_attendance_classifications(
            [legacy_row], {key: adjustment} if adjustment else {}, {key} if week_off else set(),
        )
        return adjustment or legacy_row.classification

    if missing:
        status = "MISSING_PUNCH"
    elif overlapping_sessions:
        status = "ATTENDANCE_CONFLICT"
    elif adjustment:
        status = adjustment
    elif holiday and not sessions:
        status = "HOLIDAY"
    elif (week_off or (schedule is not None and not schedule.is_working)) and not holiday:
        status = "WO"
    elif not sessions and schedule is None:
        status = "SCHEDULE_UNAVAILABLE"
    elif not sessions:
        status = "A"
    elif schedule is None:
        status = "SCHEDULE_UNAVAILABLE"
        reasons.append("SCHEDULE_UNAVAILABLE")
    elif version is None:
        status = legacy_classification()
    elif not schedule.is_working:
        status = "WO"
    elif not version.automatic_classification_enabled:
        status = "AUTO_CLASSIFICATION_DISABLED"
        reasons.append("AUTO_CLASSIFICATION_DISABLED")
    else:
        full = _threshold_seconds(version, "full_day", scheduled_net)
        half = _threshold_seconds(version, "half_day", scheduled_net)
        if full is None or half is None:
            status = "POLICY_CONFIGURATION_ERROR"
            reasons.append("CLASSIFICATION_THRESHOLDS_UNCONFIGURED")
        elif half > full:
            status = "POLICY_CONFIGURATION_ERROR"
            reasons.append("INVALID_THRESHOLD_ORDER")
        elif version.minimum_working_minutes and net_actual_seconds < version.minimum_working_minutes * 60:
            status = "MINIMUM_WORK_NOT_MET"
            reasons.append("MINIMUM_WORKING_DURATION_NOT_MET")
        elif net_actual_seconds >= full:
            status = "FD"
        elif net_actual_seconds >= half:
            status = "HD"
        else:
            status = "A" if version.below_half_day_status == "ABSENT" else "BELOW_HALF_DAY"

    if approved_leave:
        if not sessions and not adjustment:
            status = "LEAVE"
        elif sessions:
            leave_conflict = True
            reasons.append("APPROVED_LEAVE_WITH_PUNCHES")
            if not adjustment and approved_leave.duration == "HALF_DAY" and status == "HD":
                leave_conflict = False
                reasons.pop()
            elif not adjustment and not missing:
                status = "LEAVE_CONFLICT"

    actual_paid = actual_unpaid = None
    if actual_breaks is not None:
        # Reserved for real, classified break intervals when that source is implemented.
        actual_paid = sum(_minutes(_duration_seconds(b[0], b[1])) for b in actual_breaks if b[2] == "PAID")
        actual_unpaid = sum(_minutes(_duration_seconds(b[0], b[1])) for b in actual_breaks if b[2] == "UNPAID")
    return AttendanceCalculation(
        employee.pk, work_date.isoformat(), shift.pk if shift else None,
        resolved["policy"].pk if resolved else None, version.pk if version else None,
        timezone.localtime(start).isoformat() if start else None, timezone.localtime(end).isoformat() if end else None,
        _minutes(gross) if gross is not None else None, _minutes(paid) if gross is not None else None,
        _minutes(unpaid) if gross is not None else None, _minutes(scheduled_net) if scheduled_net is not None else None,
        _minutes(actual_seconds), actual_seconds,
        len(sessions), sum(1 for s in sessions if s.check_in_at and s.check_out_at and s.check_out_at >= s.check_in_at),
        sum(1 for s in sessions if s.check_out_at is None), _confirmed_break_seconds(sessions),
        actual_paid, actual_unpaid,
        _minutes(net_actual_seconds), net_actual_seconds, status,
        is_late, late_minutes, late_display, is_early_out, early_out_minutes, missing,
        "REVIEW" if reasons else "CALCULATED", tuple(dict.fromkeys(reasons)), timezone.now().isoformat(),
        bool(week_off), leave.status if leave else None, leave.leave_type if leave else None,
        leave.duration if leave else None, leave_conflict,
        holiday.pk if holiday else None, holiday.name if holiday else None, holiday.kind if holiday else None,
        bool(holiday and sessions), bool(holiday and holiday.overtime_eligible), bool(holiday and holiday.comp_off_eligible),
    )
