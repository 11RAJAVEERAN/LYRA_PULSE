import datetime as dt

from django.utils import timezone

from apps.attendance.models import Attendance, AttendanceEvent, AttendancePunchAudit
from apps.shifts.models import Shift, ShiftAssignment, ShiftDaySchedule, ShiftScheduleRevision

from .test_admin_api import AdminAttendanceTestCase, at


LOG = "/api/v1/attendance/admin/log/"
PUNCHES = f"{LOG}punches/"
DAY_DETAIL = "/api/v1/attendance/day/"


class AttendanceLogApiTests(AdminAttendanceTestCase):
    def test_employee_day_detail_returns_own_sessions_totals_and_effective_shift(self):
        Attendance.objects.create(
            employee=self.arun, branch=self.branch_a, attendance_date=self.today,
            check_in_at=at(self.today, 18, 30), check_out_at=at(self.today, 20, 0), source="MANUAL",
            created_by=self.admin_a,
        )
        shift = Shift.objects.create(branch=self.branch_a, name="Day shift")
        ShiftAssignment.objects.create(employee=self.arun, shift=shift, effective_from=self.today)
        revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=self.today)
        ShiftDaySchedule.objects.create(
            revision=revision, weekday=self.today.strftime("%A").upper(), is_working=True,
            start_time="08:00", end_time="18:00",
        )
        response = self.api(self.arun.user).get(f"{DAY_DETAIL}{self.today.isoformat()}/")
        self.assertEqual(response.status_code, 200, response.content)
        data = response.json()["data"]
        self.assertEqual(data["classification"], "FD")
        self.assertEqual(data["working_seconds"], (8 * 3600 + 56 * 60) + 90 * 60)
        self.assertEqual(data["break_seconds"], 22 * 60)
        self.assertEqual(data["shift"], {"name": "Day shift", "start_time": "08:00:00", "end_time": "18:00:00"})
        self.assertEqual(len(data["sessions"]), 2)

    def test_day_detail_is_employee_only_and_rejects_future_dates(self):
        denied = self.api(self.admin_a).get(f"{DAY_DETAIL}{self.today.isoformat()}/")
        self.assertEqual(denied.status_code, 403, denied.content)
        tomorrow = self.today + dt.timedelta(days=1)
        invalid = self.api(self.arun.user).get(f"{DAY_DETAIL}{tomorrow.isoformat()}/")
        self.assertEqual(invalid.status_code, 400, invalid.content)

    def test_log_returns_scoped_history_sessions_classification_and_insights(self):
        query = {
            "employee_id": self.arun.pk,
            "branch_id": self.branch_a.pk,
            "start_date": self.today.isoformat(),
            "end_date": self.today.isoformat(),
            "selected_date": self.today.isoformat(),
        }
        response = self.api(self.admin_a).get(LOG, query)
        self.assertEqual(response.status_code, 200, response.content)
        data = response.json()["data"]
        self.assertEqual(data["employee"]["id"], self.arun.pk)
        self.assertTrue(data["can_edit"])
        day = data["dates"][0]
        self.assertEqual(day["classification"], "FD")
        self.assertEqual(day["working_seconds"], 8 * 3600 + 56 * 60)
        self.assertEqual(day["break_seconds"], 0)
        self.assertEqual(day["sessions"][0]["id"], self.arun_att.pk)
        self.assertEqual(day["calculation"]["primary_status"], "FD")
        self.assertEqual(
            day["calculation"]["actual_work_seconds"],
            day["working_seconds"],
        )
        self.assertIn("scheduled_net_work_minutes", day["calculation"])
        self.assertIn("is_late", day["calculation"])
        self.assertIn("is_missing_punch", day["calculation"])

    def test_log_calculation_uses_effective_shift_duration_for_partial_attendance(self):
        shift = Shift.objects.create(branch=self.branch_a, name="Nine-hour shift")
        ShiftAssignment.objects.create(
            employee=self.karthik,
            shift=shift,
            effective_from=self.today,
        )
        revision = ShiftScheduleRevision.objects.create(
            shift=shift,
            effective_from=self.today,
        )
        ShiftDaySchedule.objects.create(
            revision=revision,
            weekday=self.today.strftime("%A").upper(),
            is_working=True,
            start_time="09:00",
            end_time="18:00",
        )
        self.attendance(self.karthik, self.today, (10, 0), (17, 0))

        response = self.api(self.admin_a).get(LOG, {
            "employee_id": self.karthik.pk,
            "branch_id": self.branch_a.pk,
            "start_date": self.today.isoformat(),
            "end_date": self.today.isoformat(),
            "selected_date": self.today.isoformat(),
        })

        self.assertEqual(response.status_code, 200, response.content)
        calculation = response.json()["data"]["dates"][0]["calculation"]
        self.assertEqual(calculation["shift_id"], shift.pk)
        self.assertEqual(calculation["scheduled_net_work_minutes"], 9 * 60)
        self.assertEqual(calculation["actual_work_seconds"], 7 * 60 * 60)
        self.assertEqual(calculation["primary_status"], "A")

    def test_out_of_scope_employee_is_not_disclosed(self):
        response = self.api(self.admin_a).get(LOG, {
            "employee_id": self.meena.pk,
            "branch_id": self.branch_b.pk,
            "start_date": self.today.isoformat(),
            "end_date": self.today.isoformat(),
            "selected_date": self.today.isoformat(),
        })
        self.assertEqual(response.status_code, 404, response.content)

    def test_break_time_uses_the_real_gap_between_completed_sessions(self):
        second = Attendance.objects.create(
            employee=self.arun, branch=self.branch_a, attendance_date=self.today,
            check_in_at=at(self.today, 18, 30), check_out_at=at(self.today, 20, 0), source="MANUAL",
            created_by=self.admin_a,
        )
        response = self.api(self.admin_a).get(LOG, {
            "employee_id": self.arun.pk, "branch_id": self.branch_a.pk,
            "start_date": self.today.isoformat(), "end_date": self.today.isoformat(),
            "selected_date": self.today.isoformat(),
        })
        self.assertEqual(response.status_code, 200, response.content)
        day = response.json()["data"]["dates"][0]
        self.assertEqual(day["break_seconds"], 22 * 60)
        self.assertEqual(day["break_hours_display"], "00h 22m")
        self.assertEqual(len(day["sessions"]), 2)

    def test_edit_punch_updates_effective_data_and_preserves_original_event_audit(self):
        original_event_count = AttendanceEvent.objects.filter(attendance=self.arun_att).count()
        response = self.api(self.admin_a).patch(f"{PUNCHES}{self.arun_att.pk}/", {
            "employee_id": self.arun.pk,
            "branch_id": self.branch_a.pk,
            "attendance_date": self.today.isoformat(),
            "action": "CHECK_IN",
            "time": "09:00",
            "reason": "Approved correction",
        }, format="json")
        self.assertEqual(response.status_code, 200, response.content)
        self.arun_att.refresh_from_db()
        self.assertEqual(self.arun_att.check_in_at, at(self.today, 9, 0))
        self.assertEqual(AttendanceEvent.objects.filter(attendance=self.arun_att).count(), original_event_count)
        audit = AttendancePunchAudit.objects.get(attendance=self.arun_att)
        self.assertEqual(audit.previous_at, at(self.today, 9, 12))
        self.assertEqual(audit.new_at, at(self.today, 9, 0))
        self.assertEqual(audit.actor, self.admin_a)
        report = self.api(self.admin_a).get("/api/v1/reports/daily-punch/", {
            "start_date": self.today.isoformat(), "end_date": self.today.isoformat(),
        })
        arun = next(row for row in report.json()["data"]["results"] if row["employee_code"] == "EMP001")
        self.assertEqual(arun["values"], ["09:00 AM"])
        master = self.api(self.admin_a).get("/api/v1/reports/attendance-master/", {
            "start_date": self.today.isoformat(), "end_date": self.today.isoformat(),
        })
        master_arun = next(row for row in master.json()["data"]["results"] if row["employee"]["employee_code"] == "EMP001")
        self.assertTrue(master_arun["first_punch_at"].endswith("T09:00:00+05:30"))
        working = self.api(self.admin_a).get("/api/v1/reports/working-hours/", {
            "start_date": self.today.isoformat(), "end_date": self.today.isoformat(),
        })
        working_arun = next(row for row in working.json()["data"]["results"] if row["employee_code"] == "EMP001")
        self.assertEqual(working_arun["values"], ["9h 8m"])
        branch = self.api(self.admin_a).get("/api/v1/reports/branch-wise-punch/", {
            "start_date": self.today.isoformat(), "end_date": self.today.isoformat(),
        })
        branch_arun = next(row for row in branch.json()["data"]["results"] if row["employee_code"] == "EMP001")
        self.assertEqual(branch_arun["values"], ["9h 8m"])
        muster = self.api(self.admin_a).get("/api/v1/reports/muster/", {
            "start_date": self.today.isoformat(), "end_date": self.today.isoformat(),
        })
        muster_arun = next(row for row in muster.json()["data"]["results"] if row["employee_code"] == "EMP001")
        self.assertEqual(muster_arun["values"], ["FD"])
        shift = Shift.objects.create(branch=self.branch_a, name="Test shift")
        ShiftAssignment.objects.create(employee=self.arun, shift=shift, effective_from=self.today)
        shift_report = self.api(self.admin_a).get("/api/v1/reports/shift-wise/", {
            "start_date": self.today.isoformat(), "end_date": self.today.isoformat(),
        })
        shift_arun = next(row for row in shift_report.json()["data"]["results"] if row["employee_code"] == "EMP001")
        self.assertEqual(shift_arun["first_punch"], "09:00 AM")

    def test_add_in_then_out_creates_real_manual_session_and_audit(self):
        start = self.api(self.admin_a).post(PUNCHES, {
            "employee_id": self.karthik.pk, "branch_id": self.branch_a.pk,
            "attendance_date": self.today.isoformat(), "action": "CHECK_IN", "time": "10:00",
        }, format="json")
        self.assertEqual(start.status_code, 200, start.content)
        attendance_id = start.json()["data"]["attendance_id"]
        finish = self.api(self.admin_a).post(PUNCHES, {
            "employee_id": self.karthik.pk, "branch_id": self.branch_a.pk,
            "attendance_date": self.today.isoformat(), "action": "CHECK_OUT", "time": "11:00",
        }, format="json")
        self.assertEqual(finish.status_code, 200, finish.content)
        created = Attendance.objects.get(pk=attendance_id)
        self.assertEqual(created.source, "MANUAL")
        self.assertEqual(created.created_by, self.admin_a)
        self.assertEqual(created.check_out_at, at(self.today, 11, 0))
        self.assertEqual(AttendancePunchAudit.objects.filter(attendance=created).count(), 2)
        self.assertEqual(AttendanceEvent.objects.filter(attendance=created, method="MANUAL").count(), 2)

    def test_rejects_invalid_sequence_and_users_without_change_permission(self):
        invalid = self.api(self.admin_a).patch(f"{PUNCHES}{self.arun_att.pk}/", {
            "employee_id": self.arun.pk, "branch_id": self.branch_a.pk,
            "attendance_date": self.today.isoformat(), "action": "CHECK_IN", "time": "18:30",
        }, format="json")
        self.assertEqual(invalid.status_code, 400, invalid.content)
        manager = self.admin("9111000099", [self.branch_a], role="MANAGER")
        denied = self.api(manager).patch(f"{PUNCHES}{self.arun_att.pk}/", {
            "employee_id": self.arun.pk, "branch_id": self.branch_a.pk,
            "attendance_date": self.today.isoformat(), "action": "CHECK_IN", "time": "09:00",
        }, format="json")
        self.assertEqual(denied.status_code, 403, denied.content)
