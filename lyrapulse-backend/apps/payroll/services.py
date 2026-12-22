"""Payroll group assignment and payroll calculation services."""
import calendar
from decimal import Decimal, ROUND_HALF_UP
from datetime import timedelta

from django.db.models import Q
from django.db import transaction
from django.utils import timezone
from rest_framework.exceptions import ValidationError

from apps.employees.models import Employee
from .models import PayrollAudit, PayrollGroup, PayrollGroupAssignment, PayrollRecord, PayrollRun, PayrollSettings


@transaction.atomic
def assign_employee_to_group(*, employee_id, payroll_group, actor):
    employee = Employee.objects.select_for_update().get(pk=employee_id)
    if not employee.is_active or not employee.user.is_active:
        raise ValidationError({"employee": "Inactive employees cannot be assigned to a payroll group."})
    if payroll_group.organization_id is None:
        raise ValidationError({"payroll_group": "Legacy unscoped groups cannot receive new employee assignments."})
    if not payroll_group.organization.is_active:
        raise ValidationError({"payroll_group": "Payroll groups in an inactive organization cannot receive assignments."})
    employee_org_id = employee.branch.organization_id if employee.branch_id else None
    if employee_org_id != payroll_group.organization_id:
        raise ValidationError({"payroll_group": "The employee and payroll group must belong to the same organization."})
    if payroll_group.branch_id and payroll_group.branch_id != employee.branch_id:
        raise ValidationError({"payroll_group": "The employee must belong to the payroll group's branch."})
    is_hourly_employee = employee.salary_type == Employee.SalaryType.HOURLY
    if is_hourly_employee != (payroll_group.payroll_type == PayrollGroup.Type.HOURLY):
        raise ValidationError({"payroll_group": "Hourly employees require an hourly group; monthly employees require a monthly group."})
    if not payroll_group.is_active:
        raise ValidationError({"payroll_group": "Inactive payroll groups cannot receive assignments."})
    if payroll_group.payroll_type == PayrollGroup.Type.HOURLY and (payroll_group.hourly_rate is None or payroll_group.hourly_rate <= 0):
        raise ValidationError({"payroll_group": "Set a positive hourly wage before assigning employees to this group."})

    current = PayrollGroupAssignment.objects.select_for_update().filter(employee=employee, ended_at__isnull=True).first()
    if current and current.payroll_group_id == payroll_group.pk:
        return current, False
    now = timezone.now()
    if current:
        current.ended_at = now
        current.ended_by = actor
        current.save(update_fields=("ended_at", "ended_by"))
    assignment = PayrollGroupAssignment.objects.create(
        organization_id=employee_org_id,
        branch_id=employee.branch_id,
        employee=employee,
        payroll_group=payroll_group,
        assigned_by=actor,
    )
    employee.payroll_group = payroll_group
    employee.save(update_fields=("payroll_group", "updated_at"))
    return assignment, True


@transaction.atomic
def unassign_employee_from_group(*, employee_id, actor):
    employee = Employee.objects.select_for_update().get(pk=employee_id)
    current = PayrollGroupAssignment.objects.select_for_update().filter(employee=employee, ended_at__isnull=True).first()
    if current:
        current.ended_at = timezone.now()
        current.ended_by = actor
        current.save(update_fields=("ended_at", "ended_by"))
    if employee.payroll_group_id is not None:
        employee.payroll_group = None
        employee.save(update_fields=("payroll_group", "updated_at"))
    return current


MONEY = Decimal("0.01")


def money(value, precision=2):
    return Decimal(value or 0).quantize(Decimal("1").scaleb(-precision), rounding=ROUND_HALF_UP)


def payroll_attendance_is_stale(run):
    """Check changes affecting this run without changing its stored payroll records."""
    if not run.calculated_at or run.status in (PayrollRun.Status.DRAFT, PayrollRun.Status.FINALIZED, PayrollRun.Status.CANCELLED):
        return False
    from apps.attendance.models import Attendance, AttendanceAdjustment, AttendanceAdjustmentAudit, AttendancePunchAudit
    from apps.attendance.attendance_adjustment_service import attendance_sessions_by_work_date
    from apps.leaves.models import LeaveRequest
    from apps.shifts.models import ShiftAssignment
    ids = list(run.records.values_list("employee_id", flat=True))
    if not ids:
        return False
    # Older runs could exclude non-working schedule dates displayed as WO.
    for off_days, breakdown in run.records.values_list("off_days", "attendance_breakdown"):
        if sum(day.get("status") == "WO" for day in breakdown.get("days", [])) > off_days:
            return True
    # Runs calculated before manual L became paid need an authorized recalculation.
    if not run.config_snapshot.get("manual_leave_paid_fallback") and AttendanceAdjustment.objects.filter(
        employee_id__in=ids, attendance_date__range=(run.start_date, run.end_date), code="L",
    ).exists():
        for breakdown in run.records.values_list("attendance_breakdown", flat=True):
            if any(day.get("status") == "L" and Decimal(str(day.get("unresolved_units") or 0)) > 0
                   for day in breakdown.get("days", [])):
                return True
    filters = dict(employee_id__in=ids, attendance_date__range=(run.start_date, run.end_date),
                   changed_at__gt=run.calculated_at)
    if AttendanceAdjustmentAudit.objects.filter(**filters).exists() or AttendancePunchAudit.objects.filter(**filters).exists():
        return True
    if LeaveRequest.objects.filter(employee_id__in=ids, start_date__lte=run.end_date,
                                   end_date__gte=run.start_date).filter(
        Q(reviewed_at__gt=run.calculated_at) | Q(withdrawn_at__gt=run.calculated_at)
        | Q(status=LeaveRequest.Status.APPROVED, applied_at__gt=run.calculated_at)
    ).exists():
        return True
    if ShiftAssignment.objects.filter(employee_id__in=ids, effective_from__lte=run.end_date,
                                      updated_at__gt=run.calculated_at).filter(
        Q(effective_to__isnull=True) | Q(effective_to__gte=run.start_date)
    ).exists():
        return True
    # Raw punches can arrive on the following calendar date of an overnight shift.
    changed = Attendance.objects.filter(employee_id__in=ids, updated_at__gt=run.calculated_at,
        attendance_date__range=(run.start_date - timedelta(days=1), run.end_date + timedelta(days=1)))
    if not changed.exists():
        return False
    changed_ids = set(changed.values_list("pk", flat=True))
    sessions = attendance_sessions_by_work_date(ids, run.start_date, run.end_date)
    return any(session.pk in changed_ids for rows in sessions.values() for session in rows)


def _warning(code, description, affected_field, reason, resolution, *, blocking=True, dates=None):
    return {
        "code": code, "description": description, "affected_field": affected_field,
        "reason": reason, "resolution": resolution, "blocking": blocking,
        "dates": list(dict.fromkeys(dates or [])),
    }


def _attendance_breakdown(employee, start, end, leave_type_mappings=None, daily_results=None):
    from apps.attendance.calculation_service import calculate_attendance_range

    from apps.leaves.models import LeaveRequest
    mappings = {str(key).strip().casefold(): str(value).upper() for key, value in (leave_type_mappings or {}).items()}

    effective_start = max(start, employee.joining_date) if employee.joining_date else start
    effective_end = min(end, employee.relieving_date) if employee.relieving_date else end
    if daily_results is None:
        daily_results = calculate_attendance_range([employee], effective_start, effective_end)
    full = half = off = paid_leave = unpaid_leave = paid = unpaid = hours = Decimal("0")
    unresolved = Decimal("0")
    days = []
    warning_map = {}

    def add_warning(code, description, field, reason, resolution, *, blocking=True, day=None):
        key = (code, field, reason, blocking)
        item = warning_map.setdefault(key, _warning(code, description, field, reason, resolution, blocking=blocking))
        if day:
            item["dates"].append(str(day))

    for offset in range(max(0, (effective_end - effective_start).days + 1)):
        day = effective_start + timedelta(days=offset)
        paid_before, unpaid_before = paid, unpaid
        result = daily_results[(employee.pk, day)]
        week_off = result.week_off
        code = result.primary_status
        pending_leave = result.leave_status == LeaveRequest.Status.PENDING
        if result.shift_id is None:
            add_warning("SHIFT_ASSIGNMENT_MISSING", "No effective employee shift assignment exists for this date; weekly off was not inferred.", "Shift / Off Days", "Payroll attendance has no applicable assigned shift.", "Assign the employee's effective shift and weekly offs, then recalculate payroll.", blocking=False, day=day)
        if code == "FD":
            full += 1; paid += 1
        elif code == "HD":
            half += 1
            if result.leave_status == LeaveRequest.Status.APPROVED and result.leave_duration == "HALF_DAY":
                leave_kind = mappings.get(str(result.leave_type or "").strip().casefold())
                if leave_kind == "PAID":
                    paid_leave += Decimal("0.5"); paid += Decimal("1")
                elif leave_kind == "UNPAID":
                    unpaid_leave += Decimal("0.5"); paid += Decimal("0.5"); unpaid += Decimal("0.5")
                else:
                    paid += Decimal("0.5")
                    add_warning("LEAVE_POLICY_UNMAPPED", "Approved half-day leave has no paid/unpaid mapping in Payroll Settings.", "Paid Leaves / Unpaid Days", f"Leave type {result.leave_type!r} is approved but unmapped.", "Map this leave type to PAID or UNPAID in Payroll Settings.", day=day)
            else:
                paid += Decimal("0.5"); unpaid += Decimal("0.5")
        elif code == "WO":
            off += 1; paid += 1
        elif code == "HOLIDAY":
            if week_off:
                off += 1; paid += 1
            else:
                add_warning("HOLIDAY_PAYROLL_POLICY_UNCONFIGURED", "A configured holiday was found; no payroll holiday policy marks it as paid or Off Days.", "Holiday / Paid Days", "Payroll Settings do not specify how this holiday is treated.", "Review the holiday's payroll treatment; it was not counted as Absent or Off Days.", day=day)
        elif code in ("LEAVE", "L") and result.leave_status == LeaveRequest.Status.APPROVED:
            leave_kind = mappings.get(str(result.leave_type or "").strip().casefold())
            leave_units = Decimal("0.5") if result.leave_duration == "HALF_DAY" else Decimal("1")
            if leave_kind == "PAID":
                paid_leave += leave_units; paid += leave_units
            elif leave_kind == "UNPAID":
                unpaid_leave += leave_units; unpaid += leave_units
            elif code == "L" and result.manual_adjustment_code == "L":
                # Explicit manual L is paid when no approved type mapping applies.
                paid_leave += leave_units; paid += leave_units
            else:
                add_warning("LEAVE_POLICY_UNMAPPED", "Approved leave has no paid/unpaid mapping in Payroll Settings.", "Paid Leaves / Unpaid Days", f"Leave type {result.leave_type!r} is approved but unmapped.", "Map this leave type to PAID or UNPAID in Payroll Settings.", day=day)
        elif code == "L" and result.manual_adjustment_code == "L":
            # Manual leave is paid under the explicitly approved payroll rule.
            paid_leave += 1; paid += 1
        elif code == "MISSING_PUNCH":
            add_warning("ATTENDANCE_MISSING_PUNCH", "Attendance has an incomplete check-in/check-out pair; no absence or payable day was assumed.", "Attendance", "A punch session is missing one endpoint.", "Correct the punch or add an audited attendance adjustment.", day=day)
        elif pending_leave:
            add_warning("LEAVE_PENDING_REVIEW", "A leave request is pending; this date is excluded from absence totals until reviewed.", "Attendance / Leave", "Leave has not been approved or rejected.", "Approve or reject the leave request, then recalculate payroll.", day=day)
        elif code == "A":
            # Primary A is an explicit final attendance classification. Generic REVIEW
            # flags such as unavailable late/early-out rules are irrelevant when no
            # unresolved punch or leave is present; count the confirmed absence.
            unpaid += 1
        elif code == "LEAVE_CONFLICT" or result.calculation_status == "REVIEW":
            reasons = ", ".join(result.review_reasons) or code
            add_warning("ATTENDANCE_REVIEW_REQUIRED", "Attendance classification needs review.", "Attendance", f"{code}: {reasons}", "Resolve the attendance review reasons or add an audited adjustment.", day=day)
        else:
            add_warning("ATTENDANCE_UNCLASSIFIED", "Attendance could not be classified, so payroll days were not guessed.", "Attendance", f"Classification returned {code}.", "Configure the applicable attendance policy/schedule or add an audited adjustment.", day=day)
        paid_units, unpaid_units = paid - paid_before, unpaid - unpaid_before
        unresolved_units = Decimal("1") - paid_units - unpaid_units
        unresolved += unresolved_units
        if 0 < unresolved_units < 1:
            add_warning("ATTENDANCE_PARTIAL_DAY_UNRESOLVED", "The remaining portion of this date is unresolved.", "Paid Days / Unpaid Days", "Only part of the date has a confirmed classification.", "Review the remaining portion before finalizing payroll.", day=day)
        hours += Decimal(result.net_work_seconds or 0) / Decimal(3600)
        days.append({"date": str(day), "status": code, "paid_units": str(paid_units),
                     "unpaid_units": str(unpaid_units + unresolved_units), "confirmed_unpaid_units": str(unpaid_units),
                     "unresolved_units": str(unresolved_units), "hours": str((Decimal(result.net_work_seconds or 0) / Decimal(3600)).quantize(Decimal('0.01'))), "missing_punch": result.is_missing_punch, "review_reasons": list(result.review_reasons), "shift_id": result.shift_id, "attendance_policy_id": result.policy_id, "attendance_policy_version_id": result.policy_version_id, "leave_status": result.leave_status, "holiday_id": result.holiday_id})
    # The displayed balance covers every eligible calendar day. Unresolved
    # portions remain separately identified and must be reviewed before finalization.
    confirmed_unpaid = unpaid
    unpaid = Decimal(len(days)) - paid
    if unresolved:
        add_warning("UNPAID_BALANCE_PROVISIONAL", "Unresolved dates are included in the unpaid balance until reviewed.",
                    "Unpaid Days", "Some eligible days have no confirmed paid or unpaid classification.",
                    "Resolve attendance and leave warnings, then recalculate payroll before finalizing.")
    return {"full": full, "half": half, "off": off, "paid_leave": paid_leave, "unpaid_leave": unpaid_leave,
            "paid": paid, "unpaid": unpaid, "confirmed_unpaid": confirmed_unpaid, "unresolved": unresolved, "eligible_days": len(days),
            "calendar_days": max(0, (end - start).days + 1), "hours": hours, "days": days, "warnings": list(warning_map.values())}


@transaction.atomic
def calculate_run(*, run_id, actor):
    run = PayrollRun.objects.select_for_update(of=("self",)).select_related("payroll_group", "organization", "branch").get(pk=run_id)
    if run.status in (PayrollRun.Status.FINALIZED, PayrollRun.Status.CANCELLED):
        raise ValidationError({"status": "Finalized or cancelled payroll cannot be recalculated."})
    calculation_started_at = timezone.now()
    run.status = PayrollRun.Status.PROCESSING
    run.save(update_fields=("status", "updated_at"))
    settings_row, _ = PayrollSettings.objects.get_or_create(organization=run.organization)
    round_money = lambda value: money(value, settings_row.rounding_precision)
    config = {"version": 1, "manual_leave_paid_fallback": True,
              "settings_id": settings_row.pk, "settings_updated_at": settings_row.updated_at.isoformat(),
              "group_updated_at": run.payroll_group.updated_at.isoformat(),
              "payable_days_basis": settings_row.payable_days_basis, "rounding_precision": settings_row.rounding_precision,
              "leave_type_mappings": settings_row.leave_type_mappings,
              "group_type": run.payroll_group.payroll_type, "group_id": run.payroll_group_id,
              "pf_employee_rate": str(run.payroll_group.pf_employee_rate or ""),
              "pf_employer_rate": str(run.payroll_group.pf_employer_rate or ""),
              "esic_employee_rate": str(run.payroll_group.esic_employee_rate or ""),
              "esic_employer_rate": str(run.payroll_group.esic_employer_rate or ""),
              "pf_wage_basis": run.payroll_group.pf_wage_basis, "esic_wage_basis": run.payroll_group.esic_wage_basis}
    assignment_qs = PayrollGroupAssignment.objects.filter(
        payroll_group=run.payroll_group, assigned_at__date__lte=run.end_date,
    ).filter(Q(ended_at__isnull=True) | Q(ended_at__date__gte=run.start_date))
    employee_ids = assignment_qs.values_list("employee_id", flat=True).distinct()
    employees = Employee.objects.filter(
        Q(pk__in=employee_ids) | Q(payroll_group=run.payroll_group),
        branch__organization=run.organization,
    ).filter(Q(is_active=True, user__is_active=True) | Q(relieving_date__gte=run.start_date)).filter(
        Q(joining_date__isnull=True) | Q(joining_date__lte=run.end_date)
    ).filter(Q(relieving_date__isnull=True) | Q(relieving_date__gte=run.start_date)).select_related("user", "branch", "department", "designation").order_by("employee_code")
    if run.branch_id:
        employees = employees.filter(branch_id=run.branch_id)
    from apps.attendance.calculation_service import calculate_attendance_range
    employees = list(employees)
    daily_results = calculate_attendance_range(employees, run.start_date, run.end_date)
    records = []
    for employee in employees:
        warnings = []
        history = list(assignment_qs.filter(employee=employee).order_by("assigned_at"))
        if not history:
            warnings.append(_warning("GROUP_HISTORY_MISSING", "Employee is directly assigned to this payroll group, but assignment history is unavailable.", "Payroll Group", "The legacy employee group link has no dated assignment record.", "Confirm the employee's group assignment history.", blocking=False))
        if len(history) > 1 or any(
            item.assigned_at.date() > run.start_date
            or (item.ended_at and run.start_date <= item.ended_at.date() <= run.end_date)
            for item in history
        ):
            warnings.append(_warning("GROUP_CHANGED_DURING_PERIOD", "Payroll group changed during this payroll period.", "Payroll Group", "More than one group assignment overlaps the period.", "Review the effective assignment dates and payroll group before finalizing."))
        if PayrollRecord.objects.filter(employee=employee, run__organization=run.organization, run__status=PayrollRun.Status.FINALIZED,
                                        run__start_date__lte=run.end_date, run__end_date__gte=run.start_date).exclude(run=run).exists():
            warnings.append(_warning("DUPLICATE_PERIOD_RECORD", "Employee has a finalized payroll record overlapping this period.", "Payroll Period", "Another finalized run covers these dates.", "Resolve the overlapping payroll period before finalization."))
        if employee.salary_type == Employee.SalaryType.HOURLY and run.payroll_group.payroll_type != PayrollGroup.Type.HOURLY:
            warnings.append(_warning("SALARY_GROUP_MISMATCH", "Hourly salary type does not match the selected monthly payroll group.", "Salary Type / Payroll Group", "Employee salary type is HOURLY.", "Assign the employee to a compatible payroll group."))
        if employee.salary_type != Employee.SalaryType.HOURLY and run.payroll_group.payroll_type == PayrollGroup.Type.HOURLY:
            warnings.append(_warning("SALARY_GROUP_MISMATCH", "Monthly salary type does not match the selected hourly payroll group.", "Salary Type / Payroll Group", "Employee salary type is not HOURLY.", "Assign the employee to a compatible payroll group."))
        att = _attendance_breakdown(employee, run.start_date, run.end_date, settings_row.leave_type_mappings, daily_results=daily_results)
        warnings.extend(att["warnings"])
        basis_days = Decimal("30") if settings_row.payable_days_basis == PayrollSettings.PayableDaysBasis.FIXED_30 else Decimal(calendar.monthrange(run.year, run.month)[1])
        daily = round_money(employee.monthly_salary / basis_days) if employee.monthly_salary is not None and employee.salary_type != Employee.SalaryType.HOURLY else None
        if employee.salary_type == Employee.SalaryType.HOURLY:
            hourly_rate = run.payroll_group.hourly_rate
            if hourly_rate is None:
                warnings.append(_warning("HOURLY_RATE_MISSING", "Hourly payroll rate is not configured.", "Hourly Rate", "The selected payroll group has no hourly rate.", "Set the hourly rate in the payroll group configuration."))
                earned = Decimal("0")
            else:
                earned = round_money(att["hours"] * hourly_rate)
            daily = None
        elif employee.monthly_salary is None:
            warnings.append(_warning("SALARY_NOT_CONFIGURED", "Monthly salary is not configured; wages are zero until salary setup is complete.", "Monthly Salary", "The employee has no monthly salary value.", "Add the employee's approved salary structure before calculating pay.", blocking=False))
            earned = Decimal("0")
        else:
            earned = round_money(daily * att["paid"])
        # Statutory wage bases and legal eligibility must be explicit before applying a rate.
        epf = erf = eesi = ersi = Decimal("0")
        group = run.payroll_group
        if group.payroll_type == PayrollGroup.Type.MONTHLY_COMPLIANCE:
            if group.pf_applicable or group.esic_applicable:
                warnings.append(_warning("STATUTORY_ELIGIBILITY_REVIEW", "Legal eligibility and wage-ceiling rules require review.", "Statutory Compliance", "The configured statutory rates do not include complete eligibility/ceiling policy.", "Have payroll compliance review statutory eligibility before finalization.", blocking=False))
            if group.pf_applicable:
                if not group.pf_wage_basis or not group.pf_employee_rate or not group.pf_employer_rate:
                    warnings.append(_warning("PF_CONFIGURATION_INCOMPLETE", "PF configuration is incomplete.", "PF", "Wage basis or employee/employer rate is missing.", "Complete the PF wage basis and both contribution rates."))
                elif group.pf_wage_basis == "BASIC_SALARY":
                    warnings.append(_warning("PF_BASIC_SALARY_UNAVAILABLE", "PF uses Basic Salary, but Basic Salary is not available in the employee salary structure.", "PF", "Only monthly salary is stored for this calculation.", "Configure an approved basic salary component before calculating PF."))
                elif not employee.uan_number:
                    warnings.append(_warning("PF_UAN_MISSING", "PF is enabled, but the employee UAN is missing.", "UAN / PF", "No UAN is configured for this employee.", "Verify and add the employee's UAN or review statutory eligibility."))
                else:
                    epf = round_money(employee.monthly_salary * group.pf_employee_rate / 100)
                    erf = round_money(employee.monthly_salary * group.pf_employer_rate / 100)
            if group.esic_applicable:
                if not group.esic_wage_basis or not group.esic_employee_rate or not group.esic_employer_rate:
                    warnings.append(_warning("ESIC_CONFIGURATION_INCOMPLETE", "ESIC configuration is incomplete.", "ESIC", "Wage basis or employee/employer rate is missing.", "Complete the ESIC wage basis and both contribution rates."))
                elif group.esic_wage_basis == "BASIC_SALARY":
                    warnings.append(_warning("ESIC_BASIC_SALARY_UNAVAILABLE", "ESIC uses Basic Salary, but Basic Salary is not available in the employee salary structure.", "ESIC", "Only monthly salary is stored for this calculation.", "Configure an approved basic salary component before calculating ESIC."))
                elif not employee.esic_number:
                    warnings.append(_warning("ESIC_ID_MISSING", "ESIC is enabled, but the employee ESIC identifier is missing.", "ESIC ID", "No ESIC identifier is configured for this employee.", "Verify and add the employee's ESIC identifier or review statutory eligibility."))
                else:
                    eesi = round_money(employee.monthly_salary * group.esic_employee_rate / 100)
                    ersi = round_money(employee.monthly_salary * group.esic_employer_rate / 100)
        elif group.payroll_type == PayrollGroup.Type.MONTHLY_NO_COMPLIANCE and (employee.uan_number or employee.esic_number):
            warnings.append(_warning("STATUTORY_IDENTIFIER_REVIEW", "Employee has statutory identifiers while assigned to a no-compliance payroll group.", "Payroll Group / Statutory Compliance", "UAN or ESIC ID is present but the group excludes compliance calculations.", "Confirm the employee's correct payroll group.", blocking=False))
        if employee.salary_type == Employee.SalaryType.HOURLY and group.overtime_enabled:
            warnings.append(_warning("OVERTIME_RULE_UNAVAILABLE", "Overtime is enabled, but no approved overtime calculation source is configured.", "Overtime", "No approved hours/rule source is connected to payroll.", "Configure an approved overtime source and rule before processing overtime."))
        employee_compliance = epf + eesi
        existing = PayrollRecord.objects.filter(run=run, employee=employee).first()
        approved = list(existing.adjustments.filter(status="APPROVED")) if existing else []
        adj = {kind: sum((item.amount for item in approved if item.kind == kind), Decimal("0")) for kind in ("EARNING", "DEDUCTION", "LOAN_ADVANCE", "ARREARS", "ROUND_OFF")}
        overtime_adjustment = sum((item.amount for item in approved if item.kind == "EARNING" and item.component_name.strip().casefold() == "overtime"), Decimal("0"))
        extras_adjustment = sum((item.amount for item in approved if item.kind == "EARNING" and item.component_name.strip().casefold() == "extras"), Decimal("0"))
        other_earning_adjustment = adj["EARNING"] - overtime_adjustment - extras_adjustment
        tds_adjustment = sum((item.amount for item in approved if item.kind == "DEDUCTION" and item.component_name.strip().casefold() == "tds"), Decimal("0"))
        penalty_adjustment = sum((item.amount for item in approved if item.kind == "DEDUCTION" and item.component_name.strip().casefold() in {"penalty", "penalties"}), Decimal("0"))
        other_deduction_adjustment = adj["DEDUCTION"] - tds_adjustment - penalty_adjustment
        gross = earned + adj["EARNING"]
        deductions = employee_compliance + adj["DEDUCTION"]
        finalized_amount = gross - deductions
        loan = adj["LOAN_ADVANCE"]
        arrears = adj["ARREARS"]
        round_off = adj["ROUND_OFF"]
        to_pay = finalized_amount - loan + arrears + round_off
        candidate = PayrollRecord(
            run=run, employee=employee, employee_code=employee.employee_code,
            employee_name=employee.display_name or employee.user.full_name,
            department=employee.department.name if employee.department_id else "",
            designation=employee.designation.name if employee.designation_id else "",
            attendance_breakdown={"days": att["days"], "eligible_days": att.get("eligible_days", len(att["days"])),
                "calendar_days": (run.end_date - run.start_date).days + 1,
                "unresolved_days": str(att.get("unresolved", 0)), "confirmed_unpaid_days": str(att.get("confirmed_unpaid", att["unpaid"])), "payable_days_basis": str(basis_days),
                "payroll_group_assignments": [{"group_id": item.payroll_group_id, "assigned_at": item.assigned_at.isoformat(), "ended_at": item.ended_at.isoformat() if item.ended_at else None} for item in history]},
            earnings_breakdown={"monthly_salary": str(employee.monthly_salary or ""), "hourly_rate": str(group.hourly_rate or ""), "formula": "hourly_rate × recorded eligible hours" if employee.salary_type == Employee.SalaryType.HOURLY else "daily_wage × paid_days", "approved_adjustments": {k: str(v) for k, v in adj.items()}, "unclassified_earnings_are_other_earnings": True},
            deductions_breakdown={"employee_pf": str(epf), "employee_esic": str(eesi), "total_employee_compliance": str(employee_compliance), "tds": str(tds_adjustment), "penalties": str(penalty_adjustment), "other_deductions": str(other_deduction_adjustment), "formula": "Gross earnings - employee deductions; employer contributions excluded from take-home"},
            warnings=warnings, full_days=att["full"], half_days=att["half"], off_days=att["off"],
            paid_leave=att["paid_leave"], unpaid_leave=att["unpaid_leave"], paid_days=att["paid"], unpaid_days=att["unpaid"],
            eligible_hours=att["hours"].quantize(Decimal("0.01")), daily_wage=daily,
            gross_wages=money(employee.monthly_salary) if employee.salary_type != Employee.SalaryType.HOURLY and employee.monthly_salary is not None else gross,
            earned_wages=earned, other_earnings=other_earning_adjustment, overtime=overtime_adjustment, extras=extras_adjustment, gross_earnings=gross, employee_pf=epf, employee_esic=eesi,
            employer_pf=erf, employer_esic=ersi, total_employee_compliance=employee_compliance,
            total_employer_compliance=erf + ersi, total_deductions=deductions, loan_advance=loan, arrears=arrears, round_off=round_off, to_pay=to_pay,
        )
        if existing:
            candidate.pk = existing.pk
            candidate.created_at = existing.created_at
        records.append(candidate)
    for record in records:
        record.save()
    run.total_employees = len(records)
    run.total_gross_earnings = sum((r.gross_earnings for r in records), Decimal("0"))
    run.total_deductions = sum((r.total_deductions for r in records), Decimal("0"))
    run.total_to_pay = sum((r.to_pay for r in records), Decimal("0"))
    run.revision += 1
    run.config_snapshot = config
    run.status = PayrollRun.Status.CALCULATED
    run.calculated_by = actor
    run.calculated_at = calculation_started_at
    run.save()
    PayrollAudit.objects.create(run=run, actor=actor, action="CALCULATED", details={"revision": run.revision, "employee_count": len(records)})
    return run


@transaction.atomic
def finalize_run(*, run_id, actor):
    run = PayrollRun.objects.select_for_update(of=("self",)).get(pk=run_id)
    if run.status != PayrollRun.Status.UNDER_REVIEW:
        raise ValidationError({"status": "Payroll must be under review before finalization."})
    records = list(run.records.all())
    if not records:
        raise ValidationError({"records": "An empty payroll run cannot be finalized."})
    employee_ids = [record.employee_id for record in records]
    list(Employee.objects.select_for_update().filter(pk__in=employee_ids).order_by("pk"))
    if payroll_attendance_is_stale(run):
        raise ValidationError({"attendance": "Attendance changed after calculation. Recalculate payroll before finalization."})
    if PayrollRecord.objects.filter(employee_id__in=employee_ids, run__organization=run.organization,
                                    run__status=PayrollRun.Status.FINALIZED, run__start_date__lte=run.end_date,
                                    run__end_date__gte=run.start_date).exclude(run=run).exists():
        raise ValidationError({"period": "An employee already has finalized payroll for overlapping dates."})
    blockers = []
    for record in records:
        if any((warning.get("blocking", False) if isinstance(warning, dict) else str(warning).startswith("BLOCKING:")) for warning in record.warnings):
            blockers.append(f"{record.employee_code}: resolve blocking attendance, salary, compliance or configuration errors.")
        if not record.reviewed:
            blockers.append(f"{record.employee_code}: record has not been reviewed.")
        if record.adjustments.filter(status="PENDING").exists():
            blockers.append(f"{record.employee_code}: approve or reject pending adjustments.")
        if record.adjustments.filter(status="APPROVED", reviewed_at__gt=run.calculated_at).exists():
            blockers.append(f"{record.employee_code}: recalculate after approving adjustments.")
    if blockers:
        raise ValidationError({"validation_errors": blockers})
    for record in records:
        record.finalized_snapshot = {field: str(getattr(record, field)) for field in (
            "full_days", "half_days", "off_days", "paid_leave", "unpaid_leave", "paid_days", "unpaid_days",
            "daily_wage", "gross_wages", "earned_wages", "gross_earnings", "employee_pf", "employee_esic",
            "employer_pf", "employer_esic", "total_deductions", "to_pay")}
        record.save(update_fields=("finalized_snapshot",))
    run.status = PayrollRun.Status.FINALIZED
    run.finalized_by = actor
    run.finalized_at = timezone.now()
    run.save(update_fields=("status", "finalized_by", "finalized_at", "updated_at"))
    PayrollAudit.objects.create(run=run, actor=actor, action="FINALIZED", details={"revision": run.revision})
    return run
