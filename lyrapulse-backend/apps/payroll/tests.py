from datetime import date
from decimal import Decimal
from unittest.mock import patch
from django.test import TestCase, override_settings
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.accounts.services.role_permissions import ensure_role_group
from apps.branches.models import Branch
from apps.employees.models import Employee
from apps.organizations.models import Organization
from .models import PayrollAdjustment, PayrollGroup, PayrollGroupAssignment, PayrollRun
from .services import calculate_run, finalize_run


@override_settings(ROOT_URLCONF="config.urls")
class PayrollGroupAPITests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.org = Organization.objects.create(name="Payroll Org", code="PAYORG")
        self.other_org = Organization.objects.create(name="Other Payroll Org", code="PAYOTHER")
        self.branch = Branch.objects.create(organization=self.org, name="Main", code="PAYMAIN")
        self.other_branch = Branch.objects.create(organization=self.org, name="Second", code="PAYSECOND")
        self.foreign_branch = Branch.objects.create(organization=self.other_org, name="Foreign", code="PAYFOREIGN")
        self.platform_admin = User.objects.create_user("9000000001", role=User.Role.SUPERADMIN, is_superuser=True, is_staff=True)
        self.company_admin = User.objects.create_user("9000000002", role=User.Role.SUPERADMIN, organization=self.org)
        self.hr = User.objects.create_user("9000000003", role=User.Role.HR, organization=self.org)
        self.hr.allowed_branches.add(self.branch, self.other_branch)
        self.hr.groups.add(ensure_role_group(User.Role.HR))
        self.manager = User.objects.create_user("9000000004", role=User.Role.MANAGER, organization=self.org)
        self.manager.allowed_branches.add(self.branch)
        self.manager.groups.add(ensure_role_group(User.Role.MANAGER))

    def group(self, *, org=None, branch=None, **values):
        return PayrollGroup.objects.create(
            organization=org or self.org,
            branch=branch,
            name=values.pop("name", "Monthly Group"),
            code=values.pop("code", "MONTHLY"),
            payroll_type=values.pop("payroll_type", PayrollGroup.Type.MONTHLY_NO_COMPLIANCE),
            salary_frequency=values.pop("salary_frequency", PayrollGroup.SalaryFrequency.MONTHLY),
            **values,
        )

    def employee(self, *, code="EMP1", branch=None, salary_type=Employee.SalaryType.MONTHLY):
        user = User.objects.create_user(f"911111{code[-4:]}", role=User.Role.EMPLOYEE, organization=self.org)
        return Employee.objects.create(employee_code=code, user=user, branch=branch or self.branch, salary_type=salary_type)

    def post_group(self, **overrides):
        payload = {
            "organization": self.org.pk,
            "branch": self.branch.pk,
            "name": "Monthly Group",
            "code": "MONTHLY",
            "payroll_type": PayrollGroup.Type.MONTHLY_NO_COMPLIANCE,
            "attendance_based_salary": True,
        }
        payload.update(overrides)
        return self.client.post("/api/v1/payroll/groups/", payload, format="json")

    def test_create_three_types_and_duplicate_protection(self):
        self.client.force_authenticate(self.company_admin)
        monthly = self.post_group()
        self.assertEqual(monthly.status_code, 201, monthly.data)
        self.assertEqual(monthly.data["data"]["salary_frequency"], "MONTHLY")
        self.assertEqual(self.post_group().status_code, 400)
        compliance = self.post_group(name="Compliance", code="COMPLY", payroll_type=PayrollGroup.Type.MONTHLY_COMPLIANCE, pf_applicable=True, pf_employee_rate="12", pf_employer_rate="12")
        self.assertEqual(compliance.status_code, 201, compliance.data)
        hourly = self.post_group(name="Hourly", code="HOURLY", payroll_type=PayrollGroup.Type.HOURLY, hourly_rate="250")
        self.assertEqual(hourly.status_code, 201, hourly.data)
        self.assertEqual(hourly.data["data"]["salary_frequency"], "HOURLY")
        self.assertFalse(hourly.data["data"]["pf_applicable"])
        self.assertEqual(PayrollGroup.objects.count(), 3)

    def test_group_scope_filters_other_organizations_and_branch_access(self):
        own = self.group(name="Own", code="OWN", branch=self.branch)
        self.group(org=self.other_org, branch=self.foreign_branch, name="Foreign", code="FOREIGN")
        self.client.force_authenticate(self.company_admin)
        response = self.client.get("/api/v1/payroll/groups/", {"page_size": 100})
        self.assertEqual(response.status_code, 200)
        self.assertEqual([row["id"] for row in response.data["data"]["results"]], [own.pk])
        self.assertEqual(self.client.get(f"/api/v1/payroll/groups/{own.pk + 1}/").status_code, 404)

    def test_hr_can_manage_but_manager_is_read_only(self):
        self.client.force_authenticate(self.hr)
        created = self.post_group()
        self.assertEqual(created.status_code, 201, created.data)
        self.client.force_authenticate(self.manager)
        self.assertEqual(self.client.get("/api/v1/payroll/groups/").status_code, 200)
        self.assertEqual(self.post_group(name="Denied", code="DENIED").status_code, 403)

    def test_activation_deactivation_and_group_employee_list(self):
        group = self.group()
        employee = self.employee()
        employee.payroll_group = group
        employee.save(update_fields=("payroll_group",))
        self.client.force_authenticate(self.company_admin)
        listing = self.client.get(f"/api/v1/payroll/groups/{group.pk}/employees/")
        self.assertEqual(listing.status_code, 200)
        self.assertEqual(listing.data["data"]["count"], 1)
        result = self.client.patch(f"/api/v1/payroll/groups/{group.pk}/status/", {"is_active": False}, format="json")
        self.assertEqual(result.status_code, 200, result.data)
        self.assertFalse(result.data["data"]["is_active"])

    def test_assignment_changes_keep_history_and_validate_org_and_type(self):
        monthly = self.group(name="Monthly", code="MONTHLY")
        replacement = self.group(name="Replacement", code="REPLACEMENT")
        hourly = self.group(name="Hourly", code="HOURLY", payroll_type=PayrollGroup.Type.HOURLY, salary_frequency=PayrollGroup.SalaryFrequency.HOURLY, hourly_rate="200")
        foreign = self.group(org=self.other_org, branch=self.foreign_branch, name="Foreign", code="FOREIGN")
        employee = self.employee()
        self.client.force_authenticate(self.company_admin)
        first = self.client.post("/api/v1/payroll/assignments/", {"employee_id": employee.pk, "payroll_group_id": monthly.pk}, format="json")
        self.assertEqual(first.status_code, 201, first.data)
        same = self.client.post("/api/v1/payroll/assignments/", {"employee_id": employee.pk, "payroll_group_id": monthly.pk}, format="json")
        self.assertEqual(same.status_code, 200)
        self.assertEqual(PayrollGroupAssignment.objects.filter(employee=employee).count(), 1)
        moved = self.client.post("/api/v1/payroll/assignments/", {"employee_id": employee.pk, "payroll_group_id": replacement.pk}, format="json")
        self.assertEqual(moved.status_code, 201, moved.data)
        employee.refresh_from_db()
        self.assertEqual(employee.payroll_group, replacement)
        history = self.client.get(f"/api/v1/payroll/employees/{employee.pk}/assignments/")
        self.assertEqual(history.data["data"]["count"], 2)
        self.assertIsNotNone(PayrollGroupAssignment.objects.get(employee=employee, payroll_group=monthly).ended_at)
        self.client.force_authenticate(self.platform_admin)
        self.assertEqual(self.client.post("/api/v1/payroll/assignments/", {"employee_id": employee.pk, "payroll_group_id": foreign.pk}, format="json").status_code, 400)
        self.assertEqual(self.client.post("/api/v1/payroll/assignments/", {"employee_id": employee.pk, "payroll_group_id": hourly.pk}, format="json").status_code, 400)

    @patch("apps.payroll.services._attendance_breakdown")
    def test_monthly_payroll_uses_decimal_proration_and_excludes_employer_pf(self, attendance):
        attendance.return_value = {"full": Decimal("26"), "half": Decimal("1"), "off": Decimal("0"),
            "paid_leave": Decimal("0"), "unpaid_leave": Decimal("0"), "paid": Decimal("26.5"),
            "unpaid": Decimal("0.5"), "hours": Decimal("212"), "days": [], "warnings": []}
        group = self.group(name="Compliant", code="COMPLIANT", payroll_type=PayrollGroup.Type.MONTHLY_COMPLIANCE,
            pf_applicable=True, pf_employee_rate=Decimal("12"), pf_employer_rate=Decimal("12"), pf_wage_basis="MONTHLY_SALARY")
        employee = self.employee(code="EMP-CALC")
        employee.monthly_salary = Decimal("30000.00"); employee.uan_number = "123456789012"
        employee.payroll_group = group; employee.save()
        PayrollGroupAssignment.objects.create(organization=self.org, branch=self.branch, employee=employee, payroll_group=group)
        now = date.today()
        run = PayrollRun.objects.create(organization=self.org, branch=self.branch, payroll_group=group,
            month=now.month, year=now.year, start_date=now.replace(day=1), end_date=now,
            created_by=self.platform_admin)
        calculated = calculate_run(run_id=run.pk, actor=self.platform_admin)
        record = calculated.records.get(employee=employee)
        self.assertEqual(record.daily_wage, Decimal("1000.00"))
        self.assertEqual(record.earned_wages, Decimal("26500.00"))
        self.assertEqual(record.employee_pf, Decimal("3600.00"))
        self.assertEqual(record.employer_pf, Decimal("3600.00"))
        self.assertEqual(record.to_pay, Decimal("22900.00"))
        self.assertNotEqual(record.to_pay, record.earned_wages - record.employee_pf - record.employer_pf)

    @patch("apps.payroll.services._attendance_breakdown")
    def test_approved_adjustment_is_included_after_recalculation(self, attendance):
        attendance.return_value = {"full": Decimal("30"), "half": Decimal("0"), "off": Decimal("0"),
            "paid_leave": Decimal("0"), "unpaid_leave": Decimal("0"), "paid": Decimal("30"),
            "unpaid": Decimal("0"), "hours": Decimal("240"), "days": [], "warnings": []}
        group = self.group()
        employee = self.employee(code="EMP-ADJ")
        employee.monthly_salary = Decimal("30000.00"); employee.payroll_group = group; employee.save()
        PayrollGroupAssignment.objects.create(organization=self.org, branch=self.branch, employee=employee, payroll_group=group)
        now = date.today()
        run = PayrollRun.objects.create(organization=self.org, branch=self.branch, payroll_group=group,
            month=now.month, year=now.year, start_date=now.replace(day=1), end_date=now,
            created_by=self.platform_admin)
        calculate_run(run_id=run.pk, actor=self.platform_admin)
        record = run.records.get(employee=employee)
        PayrollAdjustment.objects.create(record=record, kind=PayrollAdjustment.Kind.LOAN_ADVANCE,
            amount=Decimal("1000.00"), reason="Approved recovery", status=PayrollAdjustment.Status.APPROVED,
            created_by=self.platform_admin)
        calculate_run(run_id=run.pk, actor=self.platform_admin)
        record.refresh_from_db()
        self.assertEqual(record.loan_advance, Decimal("1000.00"))
        self.assertEqual(record.to_pay, Decimal("29000.00"))
        for name, amount in (("Incentive", "500.00"), ("Overtime", "300.00"), ("Extras", "200.00")):
            PayrollAdjustment.objects.create(record=record, kind=PayrollAdjustment.Kind.EARNING,
                component_name=name, amount=Decimal(amount), reason="Approved payroll adjustment",
                status=PayrollAdjustment.Status.APPROVED, created_by=self.platform_admin)
        calculate_run(run_id=run.pk, actor=self.platform_admin)
        record.refresh_from_db()
        self.assertEqual(record.gross_earnings, Decimal("31000.00"))
        self.assertEqual(record.other_earnings, Decimal("500.00"))
        self.assertEqual(record.overtime, Decimal("300.00"))
        self.assertEqual(record.extras, Decimal("200.00"))
        self.assertEqual(record.to_pay, Decimal("30000.00"))

    def test_assignment_rejects_employee_outside_branch_group(self):
        restricted = self.group(name="Branch Only", code="BRANCH", branch=self.other_branch)
        employee = self.employee()
        self.client.force_authenticate(self.company_admin)
        response = self.client.post("/api/v1/payroll/assignments/", {"employee_id": employee.pk, "payroll_group_id": restricted.pk}, format="json")
        self.assertEqual(response.status_code, 400)
        self.assertFalse(PayrollGroupAssignment.objects.filter(employee=employee).exists())

    def test_employee_history_is_hidden_outside_user_scope(self):
        employee = self.employee()
        self.client.force_authenticate(self.company_admin)
        outside = Employee.objects.create(employee_code="OUTSIDE", user=User.objects.create_user("9222222222", role=User.Role.EMPLOYEE), branch=self.foreign_branch)
        self.assertEqual(self.client.get(f"/api/v1/payroll/employees/{outside.pk}/assignments/").status_code, 404)
        self.assertEqual(self.client.get(f"/api/v1/payroll/employees/{employee.pk}/assignments/").status_code, 200)

    def test_run_creation_prevents_duplicate_period_and_manager_cannot_finalize(self):
        group = self.group(branch=self.branch)
        self.client.force_authenticate(self.company_admin)
        period = {"payroll_group_id": group.pk, "month": date.today().month, "year": date.today().year}
        first = self.client.post("/api/v1/payroll/runs/", period, format="json")
        self.assertEqual(first.status_code, 201, first.data)
        duplicate = self.client.post("/api/v1/payroll/runs/", period, format="json")
        self.assertEqual(duplicate.status_code, 400)
        self.client.force_authenticate(self.manager)
        denied = self.client.post(f"/api/v1/payroll/runs/{first.data['data']['id']}/finalize/", {}, format="json")
        self.assertEqual(denied.status_code, 403)
