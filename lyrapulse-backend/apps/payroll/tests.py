from datetime import date, datetime, time
from decimal import Decimal
from types import SimpleNamespace
from unittest.mock import patch
from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.accounts.services.role_permissions import ensure_role_group
from apps.branches.models import Branch
from apps.attendance.models import Attendance, AttendanceAdjustment
from apps.attendance.models import AttendancePolicy, AttendancePolicyVersion
from apps.leaves.models import LeaveRequest
from apps.employees.models import Employee
from apps.organizations.models import Organization
from apps.shifts.models import AssignmentWeekOff, Shift, ShiftAssignment, ShiftDaySchedule, ShiftScheduleRevision, Weekday
from .models import PayrollAdjustment, PayrollGroup, PayrollGroupAssignment, PayrollRun
from .services import _attendance_breakdown, calculate_run, finalize_run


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

    @patch("apps.attendance.calculation_service.calculate_attendance_day")
    def test_attendance_totals_are_unique_and_pending_leave_is_not_absence(self, calculate_day):
        employee = self.employee(code="EMP-ATT")
        shift = Shift.objects.create(branch=self.branch, name="Payroll Attendance Test")
        assignment = ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 1, 1))
        AssignmentWeekOff.objects.create(assignment=assignment, weekday=Weekday.SATURDAY)
        statuses = [
            ("FD", None, None, None),
            ("HD", None, None, None),
            ("WO", None, None, None),
            ("HOLIDAY", None, None, None),
            ("A", None, None, None),
            ("MISSING_PUNCH", None, None, None),
            ("A", "PENDING", None, None),
            ("LEAVE", "APPROVED", "LOP", "FULL_DAY"),
            ("HD", "APPROVED", "CASUAL", "HALF_DAY"),
            ("MISSING_PUNCH", None, None, None),
        ]
        calculate_day.side_effect = [SimpleNamespace(
            primary_status=status, leave_status=leave_status, leave_type=leave_type,
            leave_duration=duration, calculation_status="REVIEW" if status == "MISSING_PUNCH" else "CALCULATED",
            net_work_seconds=0, is_missing_punch=status == "MISSING_PUNCH", review_reasons=(),
            shift_id=shift.pk, policy_id=None, policy_version_id=None, holiday_id=None, week_off=status == "WO",
        ) for status, leave_status, leave_type, duration in statuses]
        from .services import _attendance_breakdown
        start = date(2026, 1, 1)
        result = _attendance_breakdown(employee, start, date(2026, 1, 10), {"LOP": "UNPAID", "CASUAL": "PAID"})
        self.assertEqual(result["full"], Decimal("1"))
        self.assertEqual(result["half"], Decimal("2"))
        self.assertEqual(result["off"], Decimal("1"))
        self.assertEqual(result["paid_leave"], Decimal("0.5"))
        self.assertEqual(result["unpaid_leave"], Decimal("1"))
        self.assertEqual(result["paid"], Decimal("3.5"))
        self.assertEqual(result["unpaid"], Decimal("6.5"))
        self.assertEqual(result["confirmed_unpaid"], Decimal("2.5"))
        punch_warnings = [w for w in result["warnings"] if w["code"] == "ATTENDANCE_MISSING_PUNCH"]
        self.assertEqual(len(punch_warnings), 1)
        self.assertEqual(punch_warnings[0]["dates"], ["2026-01-06", "2026-01-10"])
        self.assertTrue(any(w["code"] == "LEAVE_PENDING_REVIEW" and w["dates"] == ["2026-01-07"] for w in result["warnings"]))
        self.assertTrue(any(w["code"] == "HOLIDAY_PAYROLL_POLICY_UNCONFIGURED" and w["dates"] == ["2026-01-04"] for w in result["warnings"]))

    @patch("apps.attendance.calculation_service.calculate_attendance_day")
    def test_confirmed_absent_with_generic_review_flags_counts_unpaid(self, calculate_day):
        employee = self.employee(code="EMP-ABSENT")
        shift = Shift.objects.create(branch=self.branch, name="Absent Classification Test")
        ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 1, 1))
        calculate_day.return_value = SimpleNamespace(
            primary_status="A", leave_status=None, leave_type=None, leave_duration=None,
            calculation_status="REVIEW", net_work_seconds=0, is_missing_punch=False,
            review_reasons=("LATE_RULE_UNAVAILABLE",), shift_id=None, policy_id=None,
            policy_version_id=None, holiday_id=None, week_off=False,
        )
        result = _attendance_breakdown(employee, date(2026, 1, 1), date(2026, 1, 3))
        self.assertEqual(result["off"], Decimal("0"))
        self.assertEqual(result["unpaid"], Decimal("3"))

    @patch("apps.attendance.calculation_service.calculate_attendance_day")
    def test_missing_shift_does_not_infer_weekly_off_or_absence(self, calculate_day):
        employee = self.employee(code="EMP-NOSHIFT")
        calculate_day.return_value = SimpleNamespace(
            primary_status="SCHEDULE_UNAVAILABLE", leave_status=None, leave_type=None, leave_duration=None,
            calculation_status="REVIEW", net_work_seconds=0, is_missing_punch=False,
            review_reasons=("SCHEDULE_UNAVAILABLE",), shift_id=None, policy_id=None,
            policy_version_id=None, holiday_id=None, week_off=False,
        )
        result = _attendance_breakdown(employee, date(2026, 1, 1), date(2026, 1, 3))
        self.assertEqual(result["off"], Decimal("0"))
        self.assertEqual(result["unpaid"], Decimal("3"))
        self.assertEqual(result["confirmed_unpaid"], Decimal("0"))
        shift_warnings = [warning for warning in result["warnings"] if warning["code"] == "SHIFT_ASSIGNMENT_MISSING"]
        self.assertEqual(len(shift_warnings), 1)
        self.assertEqual(shift_warnings[0]["dates"], ["2026-01-01", "2026-01-02", "2026-01-03"])

    def test_attendo_reference_three_full_days_and_twenty_seven_absences(self):
        employee = self.employee(code="EMP-SURYA")
        shift = Shift.objects.create(branch=self.branch, name="Surya Payroll Reference")
        ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 11, 1))
        revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=date(2026, 11, 1))
        ShiftDaySchedule.objects.bulk_create([
            ShiftDaySchedule(revision=revision, weekday=weekday, is_working=True, start_time=time(9), end_time=time(18))
            for weekday in Weekday.values
        ])
        for day in range(1, 4):
            Attendance.objects.create(
                employee=employee, branch=self.branch, attendance_date=date(2026, 11, day),
                check_in_at=timezone.make_aware(datetime(2026, 11, day, 9)),
                check_out_at=timezone.make_aware(datetime(2026, 11, day, 18)),
            )
        result = _attendance_breakdown(employee, date(2026, 11, 1), date(2026, 11, 30))
        self.assertEqual(result["full"], Decimal("3"))
        self.assertEqual(result["half"], Decimal("0"))
        self.assertEqual(result["off"], Decimal("0"))
        self.assertEqual(result["paid_leave"], Decimal("0"))
        self.assertEqual(result["paid"], Decimal("3"))
        self.assertEqual(result["unpaid"], Decimal("27"))

    @patch("apps.attendance.calculation_service.calculate_attendance_day")
    def test_attendo_weekoff_paid_leave_and_lop_totals(self, calculate_day):
        shift = Shift.objects.create(branch=self.branch, name="Payroll Categories")
        cases = (
            ("WO", "EMP-WO", {day: "WO" for day in (7, 14, 21, 28)}, (4, 0, 7, 23)),
            ("PAID", "EMP-PAID", {4: "LEAVE", 5: "LEAVE"}, (0, 2, 5, 25)),
            ("UNPAID", "EMP-LOP", {4: "LEAVE", 5: "LEAVE"}, (0, 0, 3, 27)),
        )
        for kind, code, special_days, expected in cases:
            with self.subTest(kind=kind):
                employee = self.employee(code=code)
                assignment = ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 11, 1))
                if kind == "WO":
                    AssignmentWeekOff.objects.create(assignment=assignment, weekday=Weekday.SATURDAY)
                def classify(_employee, day, _sessions, **kwargs):
                    status = special_days.get(day.day, "FD" if day.day <= 3 else "A")
                    return SimpleNamespace(
                        primary_status=status, leave_status="APPROVED" if status == "LEAVE" else None,
                        leave_type=kind if status == "LEAVE" else None, leave_duration="FULL_DAY" if status == "LEAVE" else None,
                        calculation_status="CALCULATED", net_work_seconds=0, is_missing_punch=False,
                        review_reasons=(), shift_id=shift.pk, policy_id=None, policy_version_id=None, holiday_id=None,
                        week_off=kwargs["week_off"],
                    )
                calculate_day.side_effect = classify
                result = _attendance_breakdown(employee, date(2026, 11, 1), date(2026, 11, 30), {"PAID": "PAID", "UNPAID": "UNPAID"})
                self.assertEqual((result["off"], result["paid_leave"], result["paid"], result["unpaid"]), tuple(map(Decimal, expected)))

    @patch("apps.attendance.calculation_service.calculate_attendance_day")
    def test_attendance_period_starts_on_joining_date(self, calculate_day):
        employee = self.employee(code="EMP-JOIN")
        employee.joining_date = date(2026, 1, 3)
        employee.save(update_fields=("joining_date",))
        calculate_day.return_value = SimpleNamespace(
            primary_status="FD", leave_status=None, leave_type=None, leave_duration=None,
            calculation_status="CALCULATED", net_work_seconds=0, is_missing_punch=False,
            review_reasons=(), shift_id=None, policy_id=None, policy_version_id=None, holiday_id=None, week_off=False,
        )
        result = _attendance_breakdown(employee, date(2026, 1, 1), date(2026, 1, 4))
        self.assertEqual(calculate_day.call_count, 2)
        self.assertEqual([day["date"] for day in result["days"]], ["2026-01-03", "2026-01-04"])
        self.assertEqual(result["paid"], Decimal("2"))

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
        self.assertEqual(record.gross_wages, Decimal("30000.00"))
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

    def test_attendo_exact_reference_all_group_types(self):
        policy = AttendancePolicy.objects.create(
            organization=self.org, name="Reference rules", scope=AttendancePolicy.Scope.ORGANIZATION,
            status=AttendancePolicy.Status.PUBLISHED, created_by=self.company_admin,
        )
        AttendancePolicyVersion.objects.create(
            policy=policy, version=1, effective_from=date(2026, 12, 1), created_by=self.company_admin,
            status=AttendancePolicyVersion.Status.PUBLISHED, automatic_classification_enabled=True,
            full_day_threshold_type="FIXED_HOURS", full_day_threshold_value=8,
            half_day_threshold_type="FIXED_HOURS", half_day_threshold_value=4,
        )
        shift = Shift.objects.create(branch=self.branch, name="Saturday off")
        next_shift = Shift.objects.create(branch=self.branch, name="No weekly off")
        for item in (shift, next_shift):
            revision = ShiftScheduleRevision.objects.create(shift=item, effective_from=date(2026, 12, 1))
            ShiftDaySchedule.objects.bulk_create([
                ShiftDaySchedule(revision=revision, weekday=weekday, is_working=True,
                                 start_time=time(9), end_time=time(18)) for weekday in Weekday.values
            ])
        for index, kind in enumerate((PayrollGroup.Type.MONTHLY_COMPLIANCE,
                                      PayrollGroup.Type.MONTHLY_NO_COMPLIANCE, PayrollGroup.Type.HOURLY)):
            with self.subTest(kind=kind):
                group = self.group(name=f"Reference {index}", code=f"REF{index}", payroll_type=kind,
                    salary_frequency=PayrollGroup.SalaryFrequency.HOURLY if kind == PayrollGroup.Type.HOURLY else PayrollGroup.SalaryFrequency.MONTHLY,
                    hourly_rate=Decimal("200") if kind == PayrollGroup.Type.HOURLY else None)
                employee = self.employee(code=f"REF00{index}", salary_type=Employee.SalaryType.HOURLY if kind == PayrollGroup.Type.HOURLY else Employee.SalaryType.MONTHLY)
                employee.payroll_group = group
                employee.monthly_salary = Decimal("30000")
                employee.save()
                assignment = ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 12, 1))
                AssignmentWeekOff.objects.create(assignment=assignment, weekday=Weekday.SATURDAY)
                ShiftAssignment.objects.create(employee=employee, shift=next_shift, effective_from=date(2026, 12, 6))
                for day in range(1, 5):
                    Attendance.objects.create(employee=employee, branch=self.branch, attendance_date=date(2026, 12, day),
                        check_in_at=timezone.make_aware(datetime(2026, 12, day, 9)),
                        check_out_at=timezone.make_aware(datetime(2026, 12, day, 18 if day <= 2 else 13)))
                run = PayrollRun.objects.create(organization=self.org, branch=self.branch, payroll_group=group,
                    month=12, year=2026, start_date=date(2026, 12, 1), end_date=date(2026, 12, 20), created_by=self.company_admin)
                calculate_run(run_id=run.pk, actor=self.company_admin)
                record = run.records.get(employee=employee)
                self.assertEqual((record.full_days, record.half_days, record.off_days, record.paid_leave,
                                  record.paid_days, record.unpaid_days), tuple(map(Decimal, (2, 2, 1, 0, 4, 16))))
                self.assertEqual(record.attendance_breakdown["calendar_days"], 20)
                self.assertEqual(Decimal(record.attendance_breakdown["unresolved_days"]), 0)
                from apps.attendance.bulk_adjustment_api import _payload_for_employees
                from apps.attendance.attendance_adjustment_service import attendance_sessions_by_work_date
                from apps.reports.services.reports import _central_calculations, _attach_master_classifications
                start, end = date(2026, 12, 1), date(2026, 12, 20)
                days, grid = _payload_for_employees([employee], start, end)
                sessions = attendance_sessions_by_work_date([employee.pk], start, end)
                report = _central_calculations([employee], days, sessions)
                master = [SimpleNamespace(employee=employee, attendance_date=day) for day in days]
                _attach_master_classifications(master)
                payroll_status = [day["status"] for day in record.attendance_breakdown["days"]]
                self.assertEqual([report[(employee.pk, day)].primary_status for day in days], payroll_status)
                self.assertEqual([row.calculation.primary_status for row in master], payroll_status)
                self.assertEqual([cell["code"] for cell in grid[0]["cells"]],
                                 [report[(employee.pk, day)].bulk_display_code for day in days])
                shorter = _attendance_breakdown(employee, date(2026, 12, 1), date(2026, 12, 4))
                self.assertEqual((shorter["full"], shorter["half"], shorter["off"], shorter["paid"], shorter["unpaid"]),
                                 tuple(map(Decimal, (2, 2, 0, 3, 1))))
                if kind != PayrollGroup.Type.HOURLY:
                    self.assertEqual(record.gross_wages, Decimal("30000"))

    def test_exact_date_range_api(self):
        group = self.group(branch=self.branch)
        self.client.force_authenticate(self.company_admin)
        payload = {"payroll_group_id": group.pk, "start_date": "2026-12-01", "end_date": "2026-12-20"}
        first = self.client.post("/api/v1/payroll/runs/", payload, format="json")
        self.assertEqual(first.status_code, 201, first.data)
        self.assertEqual(first.data["data"]["end_date"], "2026-12-20")
        self.assertEqual(self.client.post("/api/v1/payroll/runs/", payload, format="json").status_code, 400)
        second = self.client.post("/api/v1/payroll/runs/", {**payload, "end_date": "2026-12-30"}, format="json")
        self.assertEqual(second.status_code, 201, second.data)
        listing = self.client.get("/api/v1/payroll/runs/", payload)
        self.assertEqual(listing.data["data"]["count"], 1)
        self.assertEqual(self.client.post("/api/v1/payroll/runs/", {**payload, "end_date": "2026-11-30"}, format="json").status_code, 400)

    def test_weekly_off_dates_and_effective_shift_changes(self):
        employee = self.employee(code="EMP-WEEK")
        shift = Shift.objects.create(branch=self.branch, name="Week test")
        revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=date(2026, 12, 1))
        ShiftDaySchedule.objects.bulk_create([
            ShiftDaySchedule(revision=revision, weekday=day, is_working=True, start_time=time(9), end_time=time(18))
            for day in Weekday.values
        ])
        assignment = ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 12, 1))
        for weekdays, expected in (((), 0), ((Weekday.SUNDAY,), 2), ((Weekday.SATURDAY,), 2),
                                   ((Weekday.SATURDAY, Weekday.SUNDAY), 4)):
            with self.subTest(weekdays=weekdays):
                assignment.week_offs.all().delete()
                for weekday in weekdays:
                    AssignmentWeekOff.objects.create(assignment=assignment, weekday=weekday)
                result = _attendance_breakdown(employee, date(2026, 12, 1), date(2026, 12, 13))
                self.assertEqual(result["off"], expected)
                self.assertEqual(result["paid"], expected)
                self.assertEqual(result["unpaid"], 13 - expected)
        assignment.week_offs.all().delete()
        AssignmentWeekOff.objects.create(assignment=assignment, weekday=Weekday.SUNDAY)
        later = ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 12, 7))
        AssignmentWeekOff.objects.create(assignment=later, weekday=Weekday.SATURDAY)
        result = _attendance_breakdown(employee, date(2026, 12, 5), date(2026, 12, 13))
        self.assertEqual([day["date"] for day in result["days"] if day["status"] == "WO"], ["2026-12-06", "2026-12-12"])
        short = _attendance_breakdown(employee, date(2026, 12, 7), date(2026, 12, 10))
        self.assertEqual(short["off"], 0)
        self.assertEqual(short["unpaid"], 4)

    def test_leave_punch_and_employment_boundaries(self):
        employee = self.employee(code="EMP-LEAV")
        shift = Shift.objects.create(branch=self.branch, name="Leave test")
        revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=date(2026, 12, 1))
        ShiftDaySchedule.objects.bulk_create([
            ShiftDaySchedule(revision=revision, weekday=day, is_working=True, start_time=time(9), end_time=time(18))
            for day in Weekday.values
        ])
        ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 12, 1))
        for day, kind, status in ((1, "CASUAL", "APPROVED"), (2, "LOP", "APPROVED"),
                                  (3, "CASUAL", "PENDING"), (4, "CASUAL", "REJECTED"),
                                  (5, "CASUAL", "WITHDRAWN")):
            LeaveRequest.objects.create(employee=employee, branch=self.branch, leave_type=kind, status=status,
                start_date=date(2026, 12, day), end_date=date(2026, 12, day), duration="FULL_DAY", reason="Test")
        Attendance.objects.create(employee=employee, branch=self.branch, attendance_date=date(2026, 12, 6),
            check_in_at=timezone.make_aware(datetime(2026, 12, 6, 9)))
        result = _attendance_breakdown(employee, date(2026, 12, 1), date(2026, 12, 6), {"CASUAL": "PAID", "LOP": "UNPAID"})
        self.assertEqual((result["paid_leave"], result["unpaid_leave"], result["paid"], result["unpaid"], result["unresolved"]),
                         tuple(map(Decimal, (1, 1, 1, 5, 2))))
        self.assertTrue({"LEAVE_PENDING_REVIEW", "ATTENDANCE_MISSING_PUNCH"}.issubset({w["code"] for w in result["warnings"]}))
        employee.joining_date = date(2026, 12, 4)
        employee.relieving_date = date(2026, 12, 5)
        employee.is_active = False
        employee.save()
        result = _attendance_breakdown(employee, date(2026, 12, 1), date(2026, 12, 10))
        self.assertEqual([day["date"] for day in result["days"]], ["2026-12-04", "2026-12-05"])
        self.assertEqual(result["unpaid"], 2)

    def test_branch_scoped_payroll_and_inactive_leaver(self):
        group = self.group()
        first = self.employee(code="BR001")
        second = self.employee(code="BR002", branch=self.other_branch)
        for employee in (first, second):
            employee.payroll_group = group
            employee.save()
            shift = Shift.objects.create(branch=employee.branch, name="Branch shift")
            revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=date(2026, 12, 1))
            ShiftDaySchedule.objects.bulk_create([
                ShiftDaySchedule(revision=revision, weekday=day, is_working=True, start_time=time(9), end_time=time(18))
                for day in Weekday.values
            ])
            ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 12, 1))
        first.relieving_date = date(2026, 12, 3)
        first.is_active = False
        first.save()
        run = PayrollRun.objects.create(organization=self.org, branch=self.branch, payroll_group=group,
            month=12, year=2026, start_date=date(2026, 12, 1), end_date=date(2026, 12, 10), created_by=self.company_admin)
        calculate_run(run_id=run.pk, actor=self.company_admin)
        self.assertEqual(list(run.records.values_list("employee_id", flat=True)), [first.pk])
        self.assertEqual(run.records.get().unpaid_days, 3)

    def test_restricted_branch_user_cannot_create_or_view_all_branch_run(self):
        group = self.group()
        all_run = PayrollRun.objects.create(organization=self.org, payroll_group=group,
            month=12, year=2026, start_date=date(2026, 12, 1), end_date=date(2026, 12, 20), created_by=self.company_admin)
        self.hr.allowed_branches.remove(self.other_branch)
        self.client.force_authenticate(self.hr)
        self.assertEqual(self.client.get(f"/api/v1/payroll/runs/{all_run.pk}/").status_code, 404)
        payload = {"payroll_group_id": group.pk, "start_date": "2026-12-01", "end_date": "2026-12-10"}
        self.assertEqual(self.client.post("/api/v1/payroll/runs/", payload, format="json").status_code, 400)
        response = self.client.post("/api/v1/payroll/runs/", {**payload, "branch_id": self.branch.pk}, format="json")
        self.assertEqual(response.status_code, 201, response.data)

    def test_valid_attendance_on_week_off_is_counted_once(self):
        employee = self.employee(code="EMP-ONOFF")
        shift = Shift.objects.create(branch=self.branch, name="Off test")
        assignment = ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 12, 1))
        AssignmentWeekOff.objects.create(assignment=assignment, weekday=Weekday.SATURDAY)
        AttendanceAdjustment.objects.create(employee=employee, attendance_date=date(2026, 12, 5),
            code="FD", updated_by=self.company_admin, reason="Approved attendance correction")
        result = _attendance_breakdown(employee, date(2026, 12, 5), date(2026, 12, 5))
        self.assertEqual((result["full"], result["off"], result["paid"], result["unpaid"]), (1, 0, 1, 0))

    def test_nonworking_schedule_week_off_matches_muster_and_old_run_is_stale(self):
        from .services import payroll_attendance_is_stale
        group = self.group()
        employee = self.employee(code="NONWORK1")
        employee.payroll_group = group
        employee.save(update_fields=("payroll_group",))
        shift = Shift.objects.create(branch=self.branch, name="Nonworking payroll")
        revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=date(2026, 12, 1))
        ShiftDaySchedule.objects.create(revision=revision, weekday=Weekday.TUESDAY, is_working=False)
        ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 12, 1))
        result = _attendance_breakdown(employee, date(2026, 12, 1), date(2026, 12, 1))
        self.assertEqual((result["days"][0]["status"], result["off"], result["paid"], result["unpaid"]), ("WO", 1, 1, 0))
        run = PayrollRun.objects.create(organization=self.org, branch=self.branch, payroll_group=group,
            month=12, year=2026, start_date=date(2026, 12, 1), end_date=date(2026, 12, 1), created_by=self.company_admin)
        calculate_run(run_id=run.pk, actor=self.company_admin)
        run.refresh_from_db()
        record = run.records.get(employee=employee)
        self.assertEqual(record.off_days, 1)
        record.off_days = 0
        record.save(update_fields=("off_days",))
        self.assertTrue(payroll_attendance_is_stale(run))

    def test_thirty_day_balance_with_nine_paid_days(self):
        group = self.group()
        employee = self.employee(code="ANGEL")
        employee.payroll_group = group
        employee.save()
        shift = Shift.objects.create(branch=self.branch, name="Balance test")
        revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=date(2026, 11, 1))
        ShiftDaySchedule.objects.bulk_create([
            ShiftDaySchedule(revision=revision, weekday=day, is_working=True, start_time=time(9), end_time=time(18))
            for day in Weekday.values
        ])
        assignment = ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 11, 1))
        AssignmentWeekOff.objects.create(assignment=assignment, weekday=Weekday.SATURDAY)
        for day in (1, 2, 3, 4, 5, 6, 8, 9, 10, 11):
            Attendance.objects.create(employee=employee, branch=self.branch, attendance_date=date(2026, 11, day),
                check_in_at=timezone.make_aware(datetime(2026, 11, day, 9)),
                check_out_at=timezone.make_aware(datetime(2026, 11, day, 18)) if day <= 5 else None)
        run = PayrollRun.objects.create(organization=self.org, branch=self.branch, payroll_group=group,
            month=11, year=2026, start_date=date(2026, 11, 1), end_date=date(2026, 11, 30), created_by=self.company_admin)
        calculate_run(run_id=run.pk, actor=self.company_admin)
        record = run.records.get(employee=employee)
        self.assertEqual((record.paid_days, record.unpaid_days), (9, 21))
        self.assertEqual(Decimal(record.attendance_breakdown["unresolved_days"]), 5)
        self.assertEqual(Decimal(record.attendance_breakdown["confirmed_unpaid_days"]), 16)
        self.assertTrue(any(w["code"] == "UNPAID_BALANCE_PROVISIONAL" and w["blocking"] for w in record.warnings))

    def test_overnight_work_date_uses_existing_report_mapping(self):
        employee = self.employee(code="NIGHT1")
        shift = Shift.objects.create(branch=self.branch, name="Night")
        ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 12, 1))
        revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=date(2026, 12, 1))
        ShiftDaySchedule.objects.create(revision=revision, weekday=Weekday.TUESDAY, is_working=True,
                                        start_time=time(22), end_time=time(6), ends_next_day=True)
        Attendance.objects.create(employee=employee, branch=self.branch, attendance_date=date(2026, 12, 2),
            check_in_at=timezone.make_aware(datetime(2026, 12, 2, 2)),
            check_out_at=timezone.make_aware(datetime(2026, 12, 2, 6)))
        result = _attendance_breakdown(employee, date(2026, 12, 1), date(2026, 12, 1))
        self.assertEqual(result["days"][0]["status"], "FD")
        self.assertEqual(result["paid"], 1)
        self.assertEqual(result["hours"], 4)

    def test_overlapping_leave_is_counted_once_using_existing_classification(self):
        employee = self.employee(code="LEAVE1")
        shift = Shift.objects.create(branch=self.branch, name="Leave overlap")
        ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 12, 1))
        for kind, status in (("Annual", "APPROVED"), ("Casual", "APPROVED")):
            LeaveRequest.objects.create(employee=employee, branch=self.branch, leave_type=kind, status=status,
                start_date=date(2026, 12, 1), end_date=date(2026, 12, 1), duration="FULL_DAY", reason="Test")
        result = _attendance_breakdown(employee, date(2026, 12, 1), date(2026, 12, 1),
                                       {"Annual": "PAID", "Casual": "PAID"})
        self.assertEqual((result["paid_leave"], result["paid"], result["unpaid"]), (1, 1, 0))
        LeaveRequest.objects.create(employee=employee, branch=self.branch, leave_type="Annual", status="PENDING",
            start_date=date(2026, 12, 1), end_date=date(2026, 12, 1), duration="FULL_DAY", reason="Pending overlap")
        result = _attendance_breakdown(employee, date(2026, 12, 1), date(2026, 12, 1),
                                       {"Annual": "PAID", "Casual": "PAID"})
        self.assertEqual(result["paid_leave"], 1)
        self.assertEqual(result["unresolved"], 0)
        self.assertFalse(any(w["code"] == "LEAVE_PENDING_REVIEW" for w in result["warnings"]))

    def test_manual_week_off_and_leave_follow_payroll_rules(self):
        employee = self.employee(code="MANUAL1")
        start = date(2026, 12, 1)
        end = date(2026, 12, 2)
        for day, code in ((start, "WO"), (end, "L")):
            AttendanceAdjustment.objects.create(employee=employee, attendance_date=day, code=code, updated_by=self.platform_admin)
        result = _attendance_breakdown(employee, start, end, {"Annual": "PAID"})
        self.assertEqual((result["off"], result["paid_leave"], result["paid"], result["unresolved"]), (1, 1, 2, 0))
        self.assertFalse(any(w["code"] == "MANUAL_LEAVE_TYPE_REQUIRED" for w in result["warnings"]))
        LeaveRequest.objects.create(employee=employee, branch=self.branch, leave_type="Annual", status="APPROVED",
            start_date=end, end_date=end, duration="FULL_DAY", reason="Approved")
        paid = _attendance_breakdown(employee, start, end, {"Annual": "PAID"})
        unpaid = _attendance_breakdown(employee, start, end, {"Annual": "UNPAID"})
        self.assertEqual((paid["off"], paid["paid_leave"], paid["paid"], paid["unpaid"]), (1, 1, 2, 0))
        self.assertEqual((unpaid["off"], unpaid["unpaid_leave"], unpaid["paid"], unpaid["unpaid"]), (1, 1, 1, 1))

    def test_old_manual_leave_payroll_requires_recalculation(self):
        from .services import payroll_attendance_is_stale
        group = self.group(branch=self.branch)
        employee = self.employee(code="OLDL1")
        employee.payroll_group = group
        employee.save(update_fields=("payroll_group",))
        AttendanceAdjustment.objects.create(employee=employee, attendance_date=date(2026, 12, 1),
                                            code="L", updated_by=self.platform_admin)
        run = PayrollRun.objects.create(organization=self.org, branch=self.branch, payroll_group=group,
            month=12, year=2026, start_date=date(2026, 12, 1), end_date=date(2026, 12, 1), created_by=self.platform_admin)
        calculate_run(run_id=run.pk, actor=self.platform_admin)
        run.refresh_from_db()
        record = run.records.get(employee=employee)
        self.assertEqual(record.paid_leave, 1)
        snapshot = record.attendance_breakdown
        snapshot["days"][0]["unresolved_units"] = "1"
        record.attendance_breakdown = snapshot
        record.save(update_fields=("attendance_breakdown",))
        config = run.config_snapshot
        config.pop("manual_leave_paid_fallback")
        run.config_snapshot = config
        run.save(update_fields=("config_snapshot",))
        self.assertTrue(payroll_attendance_is_stale(run))
        calculate_run(run_id=run.pk, actor=self.platform_admin)
        run.refresh_from_db()
        self.assertFalse(payroll_attendance_is_stale(run))

    def test_attendance_change_requires_recalculation_and_preserves_finalized_run(self):
        from rest_framework.exceptions import ValidationError
        from apps.attendance.attendance_adjustment_service import apply_attendance_adjustments
        from .services import payroll_attendance_is_stale

        group = self.group(branch=self.branch)
        employee = self.employee(code="STALE1")
        employee.payroll_group = group
        employee.monthly_salary = Decimal("30000")
        employee.save()
        shift = Shift.objects.create(branch=self.branch, name="Stale shift")
        ShiftAssignment.objects.create(employee=employee, shift=shift, effective_from=date(2026, 12, 1))
        run = PayrollRun.objects.create(organization=self.org, branch=self.branch, payroll_group=group,
            month=12, year=2026, start_date=date(2026, 12, 1), end_date=date(2026, 12, 3), created_by=self.platform_admin)
        calculate_run(run_id=run.pk, actor=self.platform_admin)
        run.refresh_from_db()
        self.assertFalse(payroll_attendance_is_stale(run))
        leave = LeaveRequest.objects.create(employee=employee, branch=self.branch, leave_type="Annual",
            status=LeaveRequest.Status.PENDING, start_date=date(2026, 12, 2), end_date=date(2026, 12, 2),
            duration="FULL_DAY", reason="Test")
        leave.status = LeaveRequest.Status.APPROVED
        leave.reviewed_at = timezone.now()
        leave.save(update_fields=("status", "reviewed_at"))
        self.assertTrue(payroll_attendance_is_stale(run))
        calculate_run(run_id=run.pk, actor=self.platform_admin)
        run.refresh_from_db()
        self.assertFalse(payroll_attendance_is_stale(run))
        next_shift = Shift.objects.create(branch=self.branch, name="Replacement shift")
        ShiftAssignment.objects.create(employee=employee, shift=next_shift, effective_from=date(2026, 12, 3))
        self.assertTrue(payroll_attendance_is_stale(run))
        calculate_run(run_id=run.pk, actor=self.platform_admin)
        run.refresh_from_db()
        self.assertFalse(payroll_attendance_is_stale(run))
        apply_attendance_adjustments(self.platform_admin, [
            {"employee_id": employee.pk, "attendance_date": date(2026, 12, 1), "code": "FD"}
        ])
        self.assertTrue(payroll_attendance_is_stale(run))
        run.status = PayrollRun.Status.UNDER_REVIEW
        run.save(update_fields=("status",))
        with self.assertRaises(ValidationError):
            finalize_run(run_id=run.pk, actor=self.platform_admin)
        calculate_run(run_id=run.pk, actor=self.platform_admin)
        run.refresh_from_db()
        self.assertFalse(payroll_attendance_is_stale(run))
        record = run.records.get(employee=employee)
        self.assertEqual(record.full_days, 1)
        record.warnings = []
        record.reviewed = True
        record.save(update_fields=("warnings", "reviewed"))
        run.status = PayrollRun.Status.UNDER_REVIEW
        run.save(update_fields=("status",))
        finalize_run(run_id=run.pk, actor=self.platform_admin)
        apply_attendance_adjustments(self.platform_admin, [
            {"employee_id": employee.pk, "attendance_date": date(2026, 12, 1), "code": "HD"}
        ])
        record.refresh_from_db()
        self.assertEqual(record.full_days, 1)
        with self.assertRaises(ValidationError):
            calculate_run(run_id=run.pk, actor=self.platform_admin)
