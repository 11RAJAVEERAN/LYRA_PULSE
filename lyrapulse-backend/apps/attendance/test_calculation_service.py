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

    def punch(self, hour, minute=0, second=0, microsecond=0):
        return timezone.make_aware(dt.datetime.combine(self.day, dt.time(hour, minute, second, microsecond)))

    def configure_short_shift(self):
        schedule = self.shift.schedule_for(self.day).days.get(weekday=self.day.strftime("%A").upper())
        schedule.start_time = dt.time(12, 25)
        schedule.end_time = dt.time(12, 45)
        schedule.save(update_fields=("start_time", "end_time"))
        # These fixtures belong to the 09:00–18:00 setup and do not apply to this shift.
        AttendancePolicyBreak.objects.filter(version=self.version).delete()

    def test_short_shift_full_coverage_with_configured_policy_is_full_day_and_on_time(self):
        self.configure_short_shift()
        sessions = [SimpleNamespace(
            pk=1, branch_id=self.branch.pk,
            check_in_at=self.punch(12, 24, 53, 382032),
            check_out_at=self.punch(13, 1, 48, 742862),
        )]

        result = calculate_attendance_day(self.employee, self.day, sessions)

        self.assertEqual(result.scheduled_gross_minutes, 20)
        self.assertEqual(result.scheduled_unpaid_break_minutes, 0)
        self.assertEqual(result.scheduled_net_work_minutes, 20)
        self.assertEqual(result.actual_work_minutes, 36)
        self.assertFalse(result.is_late)
        self.assertEqual(result.late_minutes, 0)
        self.assertEqual(result.primary_status, "FD")
        self.assertEqual(result.calculation_status, "CALCULATED")

    def test_short_shift_with_missing_out_is_explicitly_missing_punch(self):
        self.configure_short_shift()
        sessions = [SimpleNamespace(
            pk=1, branch_id=self.branch.pk,
            check_in_at=self.punch(12, 24), check_out_at=None,
        )]

        result = calculate_attendance_day(self.employee, self.day, sessions)

        self.assertTrue(result.is_missing_punch)
        self.assertEqual(result.primary_status, "MISSING_PUNCH")
        self.assertEqual(result.as_dict()["primary_status_display"], "Missing Punch")
        self.assertIn("MISSING_PUNCH", result.review_reasons)

    def test_checkout_without_checkin_is_a_missing_punch(self):
        session = SimpleNamespace(
            pk=1, branch_id=self.branch.pk, check_in_at=None, check_out_at=self.punch(12, 45),
        )

        result = calculate_attendance_day(self.employee, self.day, [session])

        self.assertTrue(result.is_missing_punch)
        self.assertEqual(result.primary_status, "MISSING_PUNCH")
        self.assertEqual(result.actual_work_seconds, 0)
        self.assertEqual(result.completed_session_count, 0)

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

    def test_break_is_confirmed_only_by_a_later_check_in(self):
        sessions = [
            SimpleNamespace(pk=1, branch_id=self.branch.pk, check_in_at=self.punch(9), check_out_at=self.punch(11, 30)),
            SimpleNamespace(pk=2, branch_id=self.branch.pk, check_in_at=self.punch(12), check_out_at=self.punch(18)),
        ]
        result = calculate_attendance_day(self.employee, self.day, sessions)

        self.assertEqual(result.session_count, 2)
        self.assertEqual(result.completed_session_count, 2)
        self.assertEqual(result.incomplete_session_count, 0)
        self.assertEqual(result.confirmed_break_seconds, 30 * 60)
        self.assertFalse(result.is_missing_punch)

    def test_final_checkout_does_not_create_an_open_break_or_missing_punch(self):
        session = SimpleNamespace(
            pk=1, branch_id=self.branch.pk, check_in_at=self.punch(9), check_out_at=self.punch(18),
        )
        result = calculate_attendance_day(self.employee, self.day, [session])

        self.assertEqual(result.confirmed_break_seconds, 0)
        self.assertFalse(result.is_missing_punch)
        self.assertEqual(result.incomplete_session_count, 0)

    def test_below_half_day_outcome_uses_the_configured_action_without_review_fallback(self):
        sessions = [SimpleNamespace(
            pk=1, branch_id=self.branch.pk, check_in_at=self.punch(9), check_out_at=self.punch(10),
        )]
        AttendancePolicyVersion.objects.filter(pk=self.version.pk).update(below_half_day_status="ABSENT")
        self.version.refresh_from_db()
        absent = calculate_attendance_day(self.employee, self.day, sessions)
        self.assertEqual(absent.primary_status, "A")

        AttendancePolicyVersion.objects.filter(pk=self.version.pk).update(below_half_day_status="REVIEW")
        self.version.refresh_from_db()
        below_half = calculate_attendance_day(self.employee, self.day, sessions)
        self.assertEqual(below_half.primary_status, "BELOW_HALF_DAY")
        self.assertEqual(below_half.as_dict()["primary_status_display"], "Below Half-Day")

    def test_auto_classification_disabled_is_reported_as_a_configuration_state(self):
        AttendancePolicyVersion.objects.filter(pk=self.version.pk).update(automatic_classification_enabled=False)
        self.version.refresh_from_db()
        full_shift = [SimpleNamespace(
            pk=1, branch_id=self.branch.pk, check_in_at=self.punch(9), check_out_at=self.punch(18),
        )]

        result = calculate_attendance_day(self.employee, self.day, full_shift)

        self.assertEqual(result.primary_status, "AUTO_CLASSIFICATION_DISABLED")

    def test_missing_thresholds_are_reported_as_policy_configuration_error(self):
        AttendancePolicyVersion.objects.filter(pk=self.version.pk).update(
            full_day_threshold_type=None, full_day_threshold_value=None,
            half_day_threshold_type=None, half_day_threshold_value=None,
        )
        session = SimpleNamespace(
            pk=1, branch_id=self.branch.pk, check_in_at=self.punch(9), check_out_at=self.punch(18),
        )

        result = calculate_attendance_day(self.employee, self.day, [session])

        self.assertEqual(result.primary_status, "POLICY_CONFIGURATION_ERROR")

    def test_holiday_and_approved_leave_without_punches_get_actual_status(self):
        from apps.attendance.models import Holiday

        Holiday.objects.create(
            organization=self.organization, holiday_date=self.day, name="Classification Holiday",
            created_by=self.user,
        )
        result = calculate_attendance_day(self.employee, self.day, [])
        self.assertEqual(result.primary_status, "HOLIDAY")
