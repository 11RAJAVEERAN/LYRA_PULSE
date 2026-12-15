"""Payroll group management and employee assignment services."""
from django.db import transaction
from django.utils import timezone
from rest_framework.exceptions import ValidationError

from apps.employees.models import Employee
from .models import PayrollGroup, PayrollGroupAssignment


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
