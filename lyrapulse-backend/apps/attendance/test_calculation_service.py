import datetime as dt
from types import SimpleNamespace

from django.test import TestCase
from django.utils import timezone

from apps.accounts.models import User
from apps.branches.models import Branch
from apps.employees.models import Employee
from apps.organizations.models import Organization
from apps.shifts.models import Shift, ShiftAssignment, ShiftDaySchedule, ShiftScheduleRevision

from .calculation_service import calculate_attendance_day
from .models import AttendancePolicy, AttendancePolicyBreak, AttendancePolicyVersion


class CentralAttendanceCalculationTests(TestCase):
    def setUp(self):
        self.day = timezone.localdate()
        self.user = User.objects.create_user("9400000001", role=User.Role.SUPERADMIN, is_staff=True, is_superuser=True)
        self.organization = Organization.objects.create(name="Calculation Org", code="CALC-ORG")
        self.branch = Branch.objects.create(organization=self.organization, name="Calculation Branch", code="CALC-BR")
        employee_user = User.objects.create_user("9400000002", role=User.Role.EMPLOYEE)
        self.employee = Employee.objects.create(employee_code="CALC-EMP", user=employee_user, branch=self.branch)
        self.shift = Shift.objects.create(branch=self.branch, name="Day")
        ShiftAssignment.objects.create(employee=self.employee, shift=self.shift, effective_from=self.day)
        revision = ShiftScheduleRevision.objects.create(shift=self.shift, effective_from=self.day, created_by=self.user)
        ShiftDaySchedule.objects.create(
            revision=revision, weekday=self.day.strftime("%A").upper(), is_working=True,
            start_time=dt.time(9), end_time=dt.time(18),
        )
        policy = AttendancePolicy.objects.create(
            organization=self.organization, name="Calculation Rules", scope=AttendancePolicy.Scope.SHIFT,
            shift=self.shift, created_by=self.user, status=AttendancePolicy.Status.PUBLISHED,
        )
        self.version = AttendancePolicyVersion.objects.create(
            policy=policy, version=1, effective_from=self.day, created_by=self.user,
            status=AttendancePolicyVersion.Status.DRAFT, automatic_classification_enabled=True,
            full_day_threshold_type="PERCENTAGE", full_day_threshold_value=90,
            half_day_threshold_type="PERCENTAGE", half_day_threshold_value=50,
            grace_period_enabled=True, grace_period_minutes=10,
        )
        AttendancePolicyBreak.objects.create(
            version=self.version, shift=self.shift, name="Tea", break_type="PAID",
            start_time=dt.time(10, 30), end_time=dt.time(10, 45),
        )
        AttendancePolicyBreak.objects.create(
            version=self.version, shift=self.shift, name="Lunch", break_type="UNPAID",
            start_time=dt.time(13), end_time=dt.time(13, 45),
        )
        self.version.status = AttendancePolicyVersion.Status.PUBLISHED
        self.version.published_by = self.user
        self.version.published_at = timezone.now()
        self.version.save()

    def punch(self, hour, minute=0):
        return timezone.make_aware(dt.datetime.combine(self.day, dt.time(hour, minute)))

    def test_threshold_grace_and_scheduled_breaks_use_one_result_without_double_deduction(self):
        sessions = [
            SimpleNamespace(pk=1, branch_id=self.branch.pk, check_in_at=self.punch(9, 11), check_out_at=self.punch(13)),
            SimpleNamespace(pk=2, branch_id=self.branch.pk, check_in_at=self.punch(13, 45), check_out_at=self.punch(18)),
        ]
        result = calculate_attendance_day(self.employee, self.day, sessions)

        self.assertEqual(result.policy_version_id, self.version.pk)
        self.assertEqual(result.scheduled_gross_minutes, 540)
        self.assertEqual(result.scheduled_paid_break_minutes, 15)
        self.assertEqual(result.scheduled_unpaid_break_minutes, 45)
        self.assertEqual(result.scheduled_net_work_minutes, 495)
        self.assertEqual(result.actual_work_minutes, 484)
        self.assertEqual(result.net_work_minutes, 484)
        self.assertEqual(result.primary_status, "FD")
        self.assertTrue(result.is_late)
        self.assertEqual(result.late_minutes, 11)
        self.assertIsNone(result.actual_paid_break_minutes)
        self.assertIsNone(result.actual_unpaid_break_minutes)

    def test_exact_grace_boundary_is_not_late_and_manual_adjustment_wins(self):
        sessions = [SimpleNamespace(pk=1, branch_id=self.branch.pk, check_in_at=self.punch(9, 10), check_out_at=self.punch(18))]
        result = calculate_attendance_day(self.employee, self.day, sessions, adjustment="HD")

        self.assertFalse(result.is_late)
        self.assertEqual(result.late_minutes, 10)
        self.assertEqual(result.primary_status, "HD")
