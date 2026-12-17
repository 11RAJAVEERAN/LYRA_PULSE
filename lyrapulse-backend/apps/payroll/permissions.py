from rest_framework.permissions import BasePermission

from apps.accounts.models import User


class PayrollPermission(BasePermission):
    permission_code = None

    def has_permission(self, request, view):
        user = request.user
        if not (user and user.is_authenticated and user.is_active and user.has_active_company_access):
            return False
        return bool(user.role == User.Role.SUPERADMIN or (self.permission_code and user.has_perm(self.permission_code)))


class CanViewPayrollGroups(PayrollPermission):
    permission_code = "payroll.view_payrollgroup"


class CanAddPayrollGroups(PayrollPermission):
    permission_code = "payroll.add_payrollgroup"


class CanChangePayrollGroups(PayrollPermission):
    permission_code = "payroll.change_payrollgroup"


class CanAssignPayrollGroups(PayrollPermission):
    permission_code = "payroll.assign_payrollgroup"


class CanProcessPayroll(PayrollPermission):
    permission_code = "payroll.add_payrollrun"


class CanReviewPayroll(PayrollPermission):
    permission_code = "payroll.change_payrollrun"


class CanFinalizePayroll(PayrollPermission):
    permission_code = "payroll.finalize_payroll"


class CanViewPayrollRuns(PayrollPermission):
    permission_code = "payroll.view_payrollrun"
