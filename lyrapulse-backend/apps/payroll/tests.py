from django.test import TestCase, override_settings
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.accounts.services.role_permissions import ensure_role_group
from apps.branches.models import Branch
from apps.employees.models import Employee
from apps.organizations.models import Organization
from .models import PayrollGroup, PayrollGroupAssignment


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
