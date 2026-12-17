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


def _attendance_breakdown(employee, start, end, leave_type_mappings=None):
    from apps.attendance.calculation_service import calculate_attendance_day
    from apps.attendance.models import Attendance, AttendanceAdjustment
    from apps.shifts.models import ShiftAssignment

    full = half = off = paid_leave = unpaid_leave = paid = unpaid = hours = Decimal("0")
    days = []
    warnings = []
    for offset in range((end - start).days + 1):
        day = start + timedelta(days=offset)
        shift_assignment = ShiftAssignment.objects.filter(
            employee=employee, effective_from__lte=day,
        ).filter(Q(effective_to__isnull=True) | Q(effective_to__gte=day)).filter(
            shift__branch_id=employee.branch_id,
        ).order_by("-effective_from", "-id").first()
        week_off = bool(shift_assignment and shift_assignment.week_offs.filter(weekday=day.strftime("%A").upper()).exists())
        sessions = list(Attendance.objects.filter(employee=employee, attendance_date=day).order_by("check_in_at"))
        adjustment = AttendanceAdjustment.objects.filter(employee=employee, attendance_date=day).values_list("code", flat=True).first()
        result = calculate_attendance_day(employee, day, sessions, branch_id=employee.branch_id, adjustment=adjustment, week_off=week_off)
        code = result.primary_status
        if code == "FD":
            full += 1; paid += 1
        elif code == "HD":
            half += 1; paid += Decimal("0.5"); unpaid += Decimal("0.5")
        elif code == "WO" or code == "HOLIDAY":
            off += 1
        elif code == "LEAVE":
            mappings = {str(key).strip().casefold(): str(value).upper() for key, value in (leave_type_mappings or {}).items()}
            leave_kind = mappings.get(str(result.leave_type or "").strip().casefold())
            leave_units = Decimal("0.5") if result.leave_duration == "HALF_DAY" else Decimal("1")
            if leave_kind == "PAID":
                paid_leave += leave_units; paid += leave_units
            elif leave_kind == "UNPAID":
                unpaid_leave += leave_units; unpaid += leave_units
            else:
                warnings.append(f"BLOCKING: Approved leave type on {day} has no paid/unpaid policy mapping.")
        elif code == "MISSING_PUNCH":
            warnings.append(f"BLOCKING: Missing punch on {day}; not counted as a full day.")
        elif code == "LEAVE_CONFLICT" or result.calculation_status == "REVIEW":
            warnings.append(f"BLOCKING: Attendance on {day} needs review ({code}).")
        elif code == "A":
            unpaid += 1
        else:
            warnings.append(f"BLOCKING: Attendance on {day} could not be classified ({code}).")
        hours += Decimal(result.net_work_seconds or 0) / Decimal(3600)
        days.append({"date": str(day), "status": code, "hours": str((Decimal(result.net_work_seconds or 0) / Decimal(3600)).quantize(Decimal('0.01'))), "missing_punch": result.is_missing_punch, "review_reasons": list(result.review_reasons), "shift_id": result.shift_id, "attendance_policy_id": result.policy_id, "attendance_policy_version_id": result.policy_version_id, "leave_status": result.leave_status, "holiday_id": result.holiday_id})
    return {"full": full, "half": half, "off": off, "paid_leave": paid_leave, "unpaid_leave": unpaid_leave,
            "paid": paid, "unpaid": unpaid, "hours": hours, "days": days, "warnings": warnings}


@transaction.atomic
def calculate_run(*, run_id, actor):
    run = PayrollRun.objects.select_for_update(of=("self",)).select_related("payroll_group", "organization", "branch").get(pk=run_id)
    if run.status in (PayrollRun.Status.FINALIZED, PayrollRun.Status.CANCELLED):
        raise ValidationError({"status": "Finalized or cancelled payroll cannot be recalculated."})
    run.status = PayrollRun.Status.PROCESSING
    run.save(update_fields=("status", "updated_at"))
    settings_row, _ = PayrollSettings.objects.get_or_create(organization=run.organization)
    round_money = lambda value: money(value, settings_row.rounding_precision)
    config = {"version": 1, "settings_id": settings_row.pk, "settings_updated_at": settings_row.updated_at.isoformat(),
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
        pk__in=employee_ids, is_active=True, user__is_active=True,
        branch__organization=run.organization,
    ).select_related("user", "branch", "department", "designation").order_by("employee_code")
    if run.branch_id:
        employees = employees.filter(branch_id=run.branch_id)
    records = []
    for employee in employees:
        warnings = []
        history = list(assignment_qs.filter(employee=employee).order_by("assigned_at"))
        if len(history) > 1 or any(
            item.assigned_at.date() > run.start_date
            or (item.ended_at and run.start_date <= item.ended_at.date() <= run.end_date)
            for item in history
        ):
            warnings.append("BLOCKING: Payroll group changed during the period; effective-date salary proration requires review.")
        if PayrollRecord.objects.filter(employee=employee, run__organization=run.organization, run__year=run.year, run__month=run.month).exclude(run=run).exists():
            warnings.append("BLOCKING: Employee already has a payroll record for this period in another run.")
        if employee.joining_date and employee.joining_date > run.start_date:
            warnings.append("BLOCKING: Employee joined during the payroll period; joining-date proration is not configured.")
        if employee.salary_type == Employee.SalaryType.HOURLY and run.payroll_group.payroll_type != PayrollGroup.Type.HOURLY:
            warnings.append("BLOCKING: Hourly salary type does not match the payroll group.")
        if employee.salary_type != Employee.SalaryType.HOURLY and run.payroll_group.payroll_type == PayrollGroup.Type.HOURLY:
            warnings.append("BLOCKING: Monthly salary type does not match the payroll group.")
        att = _attendance_breakdown(employee, run.start_date, run.end_date, settings_row.leave_type_mappings)
        warnings.extend(att["warnings"])
        basis_days = Decimal("30") if settings_row.payable_days_basis == PayrollSettings.PayableDaysBasis.FIXED_30 else Decimal(calendar.monthrange(run.year, run.month)[1])
        daily = round_money(employee.monthly_salary / basis_days) if employee.monthly_salary is not None and employee.salary_type != Employee.SalaryType.HOURLY else None
        if employee.salary_type == Employee.SalaryType.HOURLY:
            hourly_rate = run.payroll_group.hourly_rate
            if hourly_rate is None:
                warnings.append("BLOCKING: Hourly rate is missing.")
                earned = Decimal("0")
            else:
                earned = round_money(att["hours"] * hourly_rate)
            daily = None
        elif employee.monthly_salary is None:
            warnings.append("BLOCKING: Monthly salary is missing.")
            earned = Decimal("0")
        else:
            earned = round_money(daily * att["paid"])
        # Statutory wage bases and legal eligibility must be explicit before applying a rate.
        epf = erf = eesi = ersi = Decimal("0")
        group = run.payroll_group
        if group.payroll_type == PayrollGroup.Type.MONTHLY_COMPLIANCE:
            if group.pf_applicable or group.esic_applicable:
                warnings.append("Statutory legal eligibility and wage-ceiling rules are not configured; authorized compliance review is required.")
            if group.pf_applicable:
                if not group.pf_wage_basis or not group.pf_employee_rate or not group.pf_employer_rate:
                    warnings.append("BLOCKING: PF configuration is incomplete (wage basis and both rates are required).")
                elif group.pf_wage_basis == "BASIC_SALARY":
                    warnings.append("BLOCKING: Basic salary is not stored in the employee salary structure; PF cannot be calculated.")
                elif not employee.uan_number:
                    warnings.append("BLOCKING: PF is enabled but the employee UAN is missing.")
                else:
                    epf = round_money(employee.monthly_salary * group.pf_employee_rate / 100)
                    erf = round_money(employee.monthly_salary * group.pf_employer_rate / 100)
            if group.esic_applicable:
                if not group.esic_wage_basis or not group.esic_employee_rate or not group.esic_employer_rate:
                    warnings.append("BLOCKING: ESIC configuration is incomplete (wage basis and both rates are required).")
                elif group.esic_wage_basis == "BASIC_SALARY":
                    warnings.append("BLOCKING: Basic salary is not stored in the employee salary structure; ESIC cannot be calculated.")
                elif not employee.esic_number:
                    warnings.append("BLOCKING: ESIC is enabled but the employee ESIC identifier is missing.")
                else:
                    eesi = round_money(employee.monthly_salary * group.esic_employee_rate / 100)
                    ersi = round_money(employee.monthly_salary * group.esic_employer_rate / 100)
        elif group.payroll_type == PayrollGroup.Type.MONTHLY_NO_COMPLIANCE and (employee.uan_number or employee.esic_number):
            warnings.append("Employee has statutory identifiers in a no-compliance group; authorized legal review is required.")
        if employee.salary_type == Employee.SalaryType.HOURLY and group.overtime_enabled:
            warnings.append("BLOCKING: Overtime is enabled but no approved overtime calculation source/rule is available.")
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
            attendance_breakdown={"days": att["days"], "payable_days_basis": str(basis_days),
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
    run.calculated_at = timezone.now()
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
    blockers = []
    for record in records:
        if any(str(warning).startswith("BLOCKING:") for warning in record.warnings):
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
