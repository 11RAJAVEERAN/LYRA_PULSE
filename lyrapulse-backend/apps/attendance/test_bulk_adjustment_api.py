import datetime as dt
from io import BytesIO

from django.utils import timezone
from openpyxl import load_workbook

from apps.leaves.models import LeaveRequest
from apps.shifts.models import (
    AssignmentWeekOff,
    Shift,
    ShiftAssignment,
    ShiftDaySchedule,
    ShiftScheduleRevision,
)

from .models import (
    Attendance,
    AttendanceAdjustment,
    AttendanceAdjustmentAudit,
    AttendancePolicy,
    AttendancePolicyBreak,
    AttendancePolicyVersion,
)
from .test_admin_api import AdminAttendanceTestCase


GRID = "/api/v1/attendance/admin/bulk-adjustments/"
SAVE = f"{GRID}save/"
EXPORT = f"{GRID}export/"


class BulkAttendanceAdjustmentApiTests(AdminAttendanceTestCase):
    def assign_shift(
        self,
        employee,
        *,
        attendance_date=None,
        start_time=dt.time(9),
        end_time=dt.time(17),
        break_start_time=None,
        break_end_time=None,
    ):
        attendance_date = attendance_date or self.today
        shift = Shift.objects.create(
            branch=employee.branch,
            name=f"{employee.employee_code} test shift",
        )
        revision = ShiftScheduleRevision.objects.create(
            shift=shift,
            effective_from=attendance_date,
            created_by=self.superadmin,
        )
        ShiftDaySchedule.objects.create(
            revision=revision,
            weekday=attendance_date.strftime("%A").upper(),
            is_working=True,
            start_time=start_time,
            end_time=end_time,
            break_start_time=break_start_time,
            break_end_time=break_end_time,
        )
        return ShiftAssignment.objects.create(
            employee=employee,
            shift=shift,
            effective_from=attendance_date,
        )

    def test_grid_is_scoped_and_maps_existing_attendance(self):
        response = self.get(GRID, self.admin_a, start_date=self.yesterday, end_date=self.today, page=1, page_size=50)
        self.assertEqual(response.status_code, 200, response.content)
        data = response.json()["data"]
        self.assertEqual(data["count"], 3)
        self.assertEqual([item["date"] for item in data["dates"]], [self.yesterday.isoformat(), self.today.isoformat()])
        rows = {item["employee_code"]: item for item in data["results"]}
        self.assertEqual(rows["EMP001"]["cells"][1]["code"], "FD")
        self.assertEqual(rows["EMP003"]["cells"][1]["code"], "A")
        self.assertNotIn("EMP004", rows)

    def test_grid_uses_effective_assignment_week_off(self):
        shift = Shift.objects.create(branch=self.branch_a, name="Test shift")
        assignment = ShiftAssignment.objects.create(employee=self.karthik, shift=shift, effective_from=self.today)
        AssignmentWeekOff.objects.create(assignment=assignment, weekday=self.today.strftime("%A").upper())
        response = self.get(GRID, self.admin_a, start_date=self.today, end_date=self.today)
        rows = {item["employee_code"]: item for item in response.json()["data"]["results"]}
        self.assertEqual(rows["EMP003"]["cells"][0]["code"], "WO")

    def test_bulk_save_persists_changes_and_audit_without_mutating_punches(self):
        before = self.arun_att.check_in_at
        response = self.api(self.admin_all).post(SAVE, {"changes": [
            {"employee_id": self.arun.pk, "attendance_date": self.today.isoformat(), "code": "HD", "reason": "Approved correction"},
            {"employee_id": self.karthik.pk, "attendance_date": self.today.isoformat(), "code": "WO"},
        ]}, format="json")
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(response.json()["data"]["saved"], 2)
        adjustment = AttendanceAdjustment.objects.get(employee=self.arun, attendance_date=self.today)
        self.assertEqual(adjustment.code, "HD")
        audit = AttendanceAdjustmentAudit.objects.get(adjustment=adjustment)
        self.assertEqual(audit.previous_code, "FD")
        self.assertEqual(audit.new_code, "HD")
        self.assertEqual(audit.actor, self.admin_all)
        self.arun_att.refresh_from_db()
        self.assertEqual(self.arun_att.check_in_at, before)

    def test_full_day_regularization_can_be_removed_without_deleting_punches(self):
        self.assign_shift(
            self.arun,
            start_time=dt.time(9),
            end_time=dt.time(17),
            break_start_time=dt.time(12),
            break_end_time=dt.time(12, 30),
        )
        check_in = self.arun_att.check_in_at
        attendance_count = Attendance.objects.filter(
            employee=self.arun,
            attendance_date=self.today,
        ).count()
        save = self.api(self.admin_all).post(SAVE, {"changes": [
            {
                "employee_id": self.arun.pk,
                "attendance_date": self.today.isoformat(),
                "code": "FD",
            },
        ]}, format="json")
        self.assertEqual(save.status_code, 200, save.content)
        self.assertEqual(save.json()["data"]["saved"], 1)

        adjustment = AttendanceAdjustment.objects.get(
            employee=self.arun,
            attendance_date=self.today,
        )
        self.assertEqual(adjustment.code, "FD")
        adjustment_url = (
            f"/api/v1/attendance/admin/{self.arun.pk}/"
            f"adjustments/{self.today.isoformat()}/"
        )
        removed = self.api(self.admin_all).delete(adjustment_url)
        self.assertEqual(removed.status_code, 200, removed.content)
        self.assertEqual(
            removed.json()["data"]["attendance_date"],
            self.today.isoformat(),
        )
        self.assertFalse(AttendanceAdjustment.objects.filter(
            employee=self.arun,
            attendance_date=self.today,
        ).exists())

        audits = AttendanceAdjustmentAudit.objects.filter(
            employee=self.arun,
            attendance_date=self.today,
        ).order_by("changed_at", "pk")
        self.assertEqual(audits.count(), 2)
        self.assertIsNone(audits.last().adjustment_id)
        self.arun_att.refresh_from_db()
        self.assertEqual(self.arun_att.check_in_at, check_in)
        self.assertEqual(Attendance.objects.filter(
            employee=self.arun,
            attendance_date=self.today,
        ).count(), attendance_count)

    def test_full_day_adjustment_without_valid_shift_is_rejected(self):
        response = self.api(self.admin_all).post(SAVE, {"changes": [
            {
                "employee_id": self.karthik.pk,
                "attendance_date": self.today.isoformat(),
                "code": "FD",
            },
        ]}, format="json")
        self.assertEqual(response.status_code, 400, response.content)
        self.assertIn(
            "valid working shift",
            str(response.json()["errors"]),
        )
        self.assertFalse(AttendanceAdjustment.objects.filter(
            employee=self.karthik,
            attendance_date=self.today,
        ).exists())

    def test_full_day_credit_uses_effective_shift_duration_in_get_responses(self):
        self.assign_shift(
            self.karthik,
            start_time=dt.time(9, 15),
            end_time=dt.time(17, 45),
            break_start_time=dt.time(12, 30),
            break_end_time=dt.time(13, 15),
        )
        expected_seconds = 7 * 60 * 60 + 45 * 60
        repeated_save = self.api(self.admin_all).post(SAVE, {"changes": [
            {
                "employee_id": self.karthik.pk,
                "attendance_date": self.today.isoformat(),
                "code": "FD",
            },
        ]}, format="json")
        self.assertEqual(repeated_save.status_code, 200, repeated_save.content)
        adjustment = AttendanceAdjustment.objects.get(
            employee=self.karthik,
            attendance_date=self.today,
        )
        self.assertEqual(adjustment.credited_working_seconds, expected_seconds)

        adjustment.credited_working_seconds = None
        adjustment.save(update_fields=("credited_working_seconds", "updated_at"))
        repeated_save = self.api(self.admin_all).post(SAVE, {"changes": [
            {
                "employee_id": self.karthik.pk,
                "attendance_date": self.today.isoformat(),
                "code": "FD",
            },
        ]}, format="json")
        self.assertEqual(repeated_save.status_code, 200, repeated_save.content)
        adjustment.refresh_from_db()
        self.assertEqual(adjustment.credited_working_seconds, expected_seconds)

        log = self.get(
            "/api/v1/attendance/admin/log/",
            self.admin_all,
            employee_id=self.karthik.pk,
            start_date=self.today.isoformat(),
            end_date=self.today.isoformat(),
            selected_date=self.today.isoformat(),
        )
        self.assertEqual(log.status_code, 200, log.content)
        day = log.json()["data"]["dates"][0]
        self.assertEqual(day["credited_working_seconds"], expected_seconds)
        self.assertEqual(day["classification"], "FD")
        self.assertEqual(day["calculation"]["primary_status"], "FD")
        self.assertEqual(day["calculation"]["scheduled_start"][:16], f"{self.today.isoformat()}T09:15")
        self.assertEqual(day["calculation"]["scheduled_end"][:16], f"{self.today.isoformat()}T17:45")
        self.assertEqual(
            day["calculation"]["scheduled_net_work_minutes"] * 60,
            expected_seconds,
        )
        details = self.get(
            f"/api/v1/attendance/admin/{self.karthik.pk}/",
            self.admin_all,
            date=self.today.isoformat(),
        )
        self.assertEqual(details.status_code, 200, details.content)
        self.assertEqual(details.json()["data"]["status"], "PRESENT")
        self.assertEqual(
            details.json()["data"]["credited_working_seconds"],
            expected_seconds,
        )

    def test_full_day_adjustment_with_open_punch_uses_shift_credit(self):
        self.assign_shift(
            self.divya,
            start_time=dt.time(9),
            end_time=dt.time(17),
            break_start_time=dt.time(12, 30),
            break_end_time=dt.time(13, 15),
        )
        expected_seconds = 7 * 60 * 60 + 15 * 60
        response = self.api(self.admin_all).post(SAVE, {"changes": [
            {
                "employee_id": self.divya.pk,
                "attendance_date": self.today.isoformat(),
                "code": "FD",
            },
        ]}, format="json")
        self.assertEqual(response.status_code, 200, response.content)

        adjustment = AttendanceAdjustment.objects.get(
            employee=self.divya,
            attendance_date=self.today,
        )
        self.assertEqual(adjustment.credited_working_seconds, expected_seconds)
        self.divya_att.refresh_from_db()
        self.assertIsNone(self.divya_att.check_out_at)

        details = self.get(
            f"/api/v1/attendance/admin/{self.divya.pk}/",
            self.admin_all,
            date=self.today.isoformat(),
        )
        self.assertEqual(details.status_code, 200, details.content)
        self.assertEqual(
            details.json()["data"]["credited_working_seconds"],
            expected_seconds,
        )
        self.assertIsNone(details.json()["data"]["check_out"])
        log = self.get(
            "/api/v1/attendance/admin/log/",
            self.admin_all,
            employee_id=self.divya.pk,
            start_date=self.today.isoformat(),
            end_date=self.today.isoformat(),
            selected_date=self.today.isoformat(),
        )
        self.assertEqual(log.status_code, 200, log.content)
        day = log.json()["data"]["dates"][0]
        self.assertEqual(day["classification"], "FD")
        self.assertEqual(day["calculation"]["primary_status"], "FD")
        self.assertTrue(day["calculation"]["is_missing_punch"])
        self.assertEqual(day["credited_working_seconds"], expected_seconds)

    def test_full_day_adjustment_credit_uses_effective_policy_shift_duration(self):
        self.arun_att.check_out_at = timezone.make_aware(
            dt.datetime.combine(self.today, dt.time(10, 12)),
        )
        self.arun_att.save(update_fields=("check_out_at", "updated_at"))
        shift = Shift.objects.create(branch=self.branch_a, name="Policy credit shift")
        ShiftAssignment.objects.create(
            employee=self.arun,
            shift=shift,
            effective_from=self.today,
        )
        revision = ShiftScheduleRevision.objects.create(
            shift=shift,
            effective_from=self.today,
            created_by=self.superadmin,
        )
        ShiftDaySchedule.objects.create(
            revision=revision,
            weekday=self.today.strftime("%A").upper(),
            is_working=True,
            start_time=dt.time(9),
            end_time=dt.time(17),
        )
        policy = AttendancePolicy.objects.create(
            organization=self.org,
            name="Policy credit",
            scope=AttendancePolicy.Scope.SHIFT,
            shift=shift,
            created_by=self.superadmin,
            status=AttendancePolicy.Status.PUBLISHED,
        )
        version = AttendancePolicyVersion.objects.create(
            policy=policy,
            version=1,
            effective_from=self.today,
            created_by=self.superadmin,
        )
        AttendancePolicyBreak.objects.create(
            version=version,
            shift=shift,
            name="Unpaid break",
            break_type=AttendancePolicyBreak.BreakType.UNPAID,
            start_time=dt.time(12),
            end_time=dt.time(12, 30),
        )
        version.status = AttendancePolicyVersion.Status.PUBLISHED
        version.published_by = self.superadmin
        version.published_at = timezone.now()
        version.save()

        response = self.api(self.admin_all).post(SAVE, {"changes": [
            {
                "employee_id": self.arun.pk,
                "attendance_date": self.today.isoformat(),
                "code": "FD",
            },
        ]}, format="json")
        self.assertEqual(response.status_code, 200, response.content)

        adjustment = AttendanceAdjustment.objects.get(
            employee=self.arun,
            attendance_date=self.today,
        )
        self.assertEqual(adjustment.credited_working_seconds, 7 * 60 * 60 + 30 * 60)

        log = self.get(
            "/api/v1/attendance/admin/log/",
            self.admin_all,
            employee_id=self.arun.pk,
            start_date=self.today.isoformat(),
            end_date=self.today.isoformat(),
            selected_date=self.today.isoformat(),
        )
        self.assertEqual(log.status_code, 200, log.content)
        day = log.json()["data"]["dates"][0]
        self.assertEqual(day["working_seconds"], 60 * 60)
        self.assertEqual(day["credited_working_seconds"], 7 * 60 * 60 + 30 * 60)
        self.assertEqual(day["classification"], "FD")

        details = self.get(
            f"/api/v1/attendance/admin/{self.arun.pk}/",
            self.admin_all,
            date=self.today.isoformat(),
        )
        self.assertEqual(details.status_code, 200, details.content)
        self.assertEqual(
            details.json()["data"]["credited_working_seconds"],
            7 * 60 * 60 + 30 * 60,
        )

    def test_absent_adjustment_overrides_punches_and_delete_restores_present(self):
        save = self.api(self.admin_all).post(SAVE, {"changes": [
            {
                "employee_id": self.arun.pk,
                "attendance_date": self.today.isoformat(),
                "code": "A",
            },
        ]}, format="json")
        self.assertEqual(save.status_code, 200, save.content)

        log_url = "/api/v1/attendance/admin/log/"
        params = {
            "employee_id": self.arun.pk,
            "start_date": self.today.isoformat(),
            "end_date": self.today.isoformat(),
            "selected_date": self.today.isoformat(),
        }
        corrected = self.get(log_url, self.admin_all, **params)
        self.assertEqual(corrected.status_code, 200, corrected.content)
        corrected_day = corrected.json()["data"]["dates"][0]
        self.assertEqual(corrected_day["classification"], "A")
        self.assertTrue(corrected_day["adjusted"])
        self.assertEqual(len(corrected_day["sessions"]), 1)

        adjustment_url = (
            f"/api/v1/attendance/admin/{self.arun.pk}/"
            f"adjustments/{self.today.isoformat()}/"
        )
        removed = self.api(self.admin_all).delete(adjustment_url)
        self.assertEqual(removed.status_code, 200, removed.content)
        self.assertEqual(removed.json()["data"]["restored_code"], "FD")
        restored = self.get(log_url, self.admin_all, **params)
        self.assertEqual(restored.status_code, 200, restored.content)
        self.assertEqual(restored.json()["data"]["dates"][0]["classification"], "FD")
        self.assertFalse(restored.json()["data"]["dates"][0]["adjusted"])

    def test_deleting_leave_correction_restores_approved_leave(self):
        self.assign_shift(
            self.arun,
            attendance_date=self.yesterday,
            start_time=dt.time(9),
            end_time=dt.time(17),
            break_start_time=dt.time(12),
            break_end_time=dt.time(12, 30),
        )
        leave = LeaveRequest.objects.create(
            employee=self.arun,
            branch=self.branch_a,
            leave_type="Annual",
            start_date=self.yesterday,
            end_date=self.yesterday,
            duration="FULL_DAY",
            total_days="1.0",
            reason="Approved leave correction test",
            status=LeaveRequest.Status.APPROVED,
        )
        save = self.api(self.admin_all).post(SAVE, {"changes": [
            {
                "employee_id": self.arun.pk,
                "attendance_date": self.yesterday.isoformat(),
                "code": "FD",
            },
        ]}, format="json")
        self.assertEqual(save.status_code, 200, save.content)
        audit = AttendanceAdjustmentAudit.objects.get(
            employee=self.arun,
            attendance_date=self.yesterday,
        )
        self.assertEqual(audit.previous_code, "LV")
        self.assertEqual(leave.status, LeaveRequest.Status.APPROVED)

        adjustment_url = (
            f"/api/v1/attendance/admin/{self.arun.pk}/"
            f"adjustments/{self.yesterday.isoformat()}/"
        )
        removed = self.api(self.admin_all).delete(adjustment_url)
        self.assertEqual(removed.status_code, 200, removed.content)
        self.assertEqual(removed.json()["data"]["restored_code"], "LV")
        leave.refresh_from_db()
        self.assertEqual(leave.status, LeaveRequest.Status.APPROVED)
        log = self.get(
            "/api/v1/attendance/admin/log/",
            self.admin_all,
            employee_id=self.arun.pk,
            start_date=self.yesterday.isoformat(),
            end_date=self.yesterday.isoformat(),
            selected_date=self.yesterday.isoformat(),
        )
        self.assertEqual(log.status_code, 200, log.content)
        self.assertEqual(log.json()["data"]["dates"][0]["classification"], "LV")

    def test_removing_full_day_regularization_restores_absence(self):
        self.assign_shift(
            self.arun,
            attendance_date=self.yesterday,
            start_time=dt.time(9),
            end_time=dt.time(17),
            break_start_time=dt.time(12),
            break_end_time=dt.time(12, 30),
        )
        self.assertFalse(Attendance.objects.filter(
            employee=self.arun,
            attendance_date=self.yesterday,
        ).exists())
        attendance_log_url = "/api/v1/attendance/admin/log/"
        before = self.get(
            attendance_log_url,
            self.admin_all,
            employee_id=self.arun.pk,
            start_date=self.yesterday.isoformat(),
            end_date=self.yesterday.isoformat(),
            selected_date=self.yesterday.isoformat(),
        )
        self.assertEqual(before.status_code, 200, before.content)
        self.assertEqual(
            before.json()["data"]["dates"][0]["classification"],
            "A",
        )

        save = self.api(self.admin_all).post(SAVE, {"changes": [
            {
                "employee_id": self.arun.pk,
                "attendance_date": self.yesterday.isoformat(),
                "code": "FD",
            },
        ]}, format="json")
        self.assertEqual(save.status_code, 200, save.content)
        self.assertEqual(
            AttendanceAdjustmentAudit.objects.get(
                employee=self.arun,
                attendance_date=self.yesterday,
            ).previous_code,
            "A",
        )

        adjustment_url = (
            f"/api/v1/attendance/admin/{self.arun.pk}/"
            f"adjustments/{self.yesterday.isoformat()}/"
        )
        removed = self.api(self.admin_all).delete(adjustment_url)
        self.assertEqual(removed.status_code, 200, removed.content)
        self.assertEqual(removed.json()["data"]["restored_code"], "A")
        self.assertFalse(AttendanceAdjustment.objects.filter(
            employee=self.arun,
            attendance_date=self.yesterday,
        ).exists())
        self.assertFalse(Attendance.objects.filter(
            employee=self.arun,
            attendance_date=self.yesterday,
        ).exists())

        log = self.get(
            attendance_log_url,
            self.admin_all,
            employee_id=self.arun.pk,
            start_date=self.yesterday.isoformat(),
            end_date=self.yesterday.isoformat(),
            selected_date=self.yesterday.isoformat(),
        )
        self.assertEqual(log.status_code, 200, log.content)
        restored_day = log.json()["data"]["dates"][0]
        self.assertEqual(restored_day["classification"], "A")
        self.assertEqual(restored_day["classification_display"], "Absent")
        self.assertFalse(restored_day["adjusted"])
        self.assertEqual(restored_day["sessions"], [])
        details = self.get(
            f"/api/v1/attendance/admin/{self.arun.pk}/",
            self.admin_all,
            date=self.yesterday.isoformat(),
        )
        self.assertEqual(details.status_code, 200, details.content)
        self.assertEqual(details.json()["data"]["status"], "ABSENT")
        self.assertIsNone(details.json()["data"]["credited_working_seconds"])

    def test_batch_is_atomic_and_rejects_out_of_scope_employee(self):
        response = self.api(self.admin_a).post(SAVE, {"changes": [
            {"employee_id": self.arun.pk, "attendance_date": self.today.isoformat(), "code": "HD"},
            {"employee_id": self.meena.pk, "attendance_date": self.today.isoformat(), "code": "WO"},
        ]}, format="json")
        self.assertEqual(response.status_code, 400)
        self.assertFalse(AttendanceAdjustment.objects.exists())
        self.assertFalse(AttendanceAdjustmentAudit.objects.exists())

    def test_rejects_duplicate_and_invalid_status(self):
        duplicate = {"employee_id": self.arun.pk, "attendance_date": self.today.isoformat(), "code": "HD"}
        response = self.api(self.admin_all).post(SAVE, {"changes": [duplicate, duplicate]}, format="json")
        self.assertEqual(response.status_code, 400)
        invalid = self.api(self.admin_all).post(SAVE, {"changes": [{**duplicate, "code": "LATE"}]}, format="json")
        self.assertEqual(invalid.status_code, 400)

    def test_grid_rejects_future_dates_and_requires_view_permission(self):
        future = timezone.localdate() + dt.timedelta(days=1)
        response = self.get(GRID, self.admin_all, start_date=future, end_date=future)
        self.assertEqual(response.status_code, 400)
        self.assertEqual(self.api(self.arun.user).get(GRID, {"start_date": self.today, "end_date": self.today}).status_code, 403)

    def test_export_returns_xlsx_for_scoped_filtered_population(self):
        response = self.get(EXPORT, self.admin_a, start_date=self.today, end_date=self.today)
        self.assertEqual(response.status_code, 200)
        self.assertIn("spreadsheetml.sheet", response["Content-Type"])
        workbook = load_workbook(BytesIO(response.content), read_only=True)
        sheet = workbook["Attendance Adjustments"]
        rows = list(sheet.values)
        self.assertEqual(rows[0][0:4], ("Employee ID", "Employee Name", "Department", "Designation"))
        self.assertEqual(len(rows), 4)  # three in-scope employees and one heading
        self.assertEqual(rows[1][4], "FD")
