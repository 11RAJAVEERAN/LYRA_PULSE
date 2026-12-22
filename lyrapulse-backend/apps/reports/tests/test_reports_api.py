import importlib.util
import datetime as dt
import unittest
from io import BytesIO

from openpyxl import load_workbook

from apps.attendance.test_admin_api import AdminAttendanceTestCase
from apps.attendance.models import AttendanceAdjustment, AttendancePolicy, AttendancePolicyVersion
from apps.attendance.models import HistoricalRecalculationAudit, Holiday
from apps.shifts.models import AssignmentWeekOff, Shift, ShiftAssignment, ShiftDaySchedule, ShiftScheduleRevision
from apps.leaves.models import LeaveRequest
from apps.reports.exports.renderers import _calculated_cell, _format_minutes


BASE = "/api/v1/reports/"


class ReportsApiTests(AdminAttendanceTestCase):
    def test_manual_bulk_codes_are_reflected_in_muster_totals(self):
        from apps.attendance.attendance_adjustment_service import apply_attendance_adjustments
        start = self.today - dt.timedelta(days=4)
        codes = ["FD", "HD", "A", "WO", "L"]
        apply_attendance_adjustments(self.admin_all, [
            {"employee_id": self.karthik.pk, "attendance_date": start + dt.timedelta(days=i), "code": code}
            for i, code in enumerate(codes)
        ])
        response = self.get(f"{BASE}muster/", start_date=start, end_date=self.today, branch=self.branch_a.pk)
        self.assertEqual(response.status_code, 200, response.content)
        row = next(item for item in response.json()["data"]["results"] if item["employee_code"] == self.karthik.employee_code)
        self.assertEqual(row["values"], codes)
        self.assertEqual((row["full_days"], row["half_days"], row["absent_days"],
                          row["week_off_days"], row["leave_days"]), (1, 1, 1, 1, 1))

    def test_muster_counts_displayed_week_off_for_nonworking_schedule_and_manual_adjustment(self):
        shift = Shift.objects.create(branch=self.branch_a, name="Nonworking schedule")
        ShiftAssignment.objects.create(employee=self.karthik, shift=shift, effective_from=self.today)
        revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=self.today)
        ShiftDaySchedule.objects.create(revision=revision, weekday=self.today.strftime("%A").upper(), is_working=False)
        AttendanceAdjustment.objects.create(employee=self.arun, attendance_date=self.today, code="WO", updated_by=self.superadmin)
        response = self.get(f"{BASE}muster/", start_date=self.today, end_date=self.today, branch=self.branch_a.pk)
        self.assertEqual(response.status_code, 200, response.content)
        rows = {row["employee_code"]: row for row in response.json()["data"]["results"]}
        self.assertEqual((rows[self.karthik.employee_code]["values"], rows[self.karthik.employee_code]["week_off_days"]), (["WO"], 1))
        self.assertEqual((rows[self.arun.employee_code]["values"], rows[self.arun.employee_code]["week_off_days"]), (["WO"], 1))

    def test_overnight_punch_is_reported_on_effective_shift_date(self):
        from apps.attendance.models import Attendance
        from django.utils import timezone
        shift = Shift.objects.create(branch=self.branch_a, name="Night report")
        ShiftAssignment.objects.create(employee=self.karthik, shift=shift, effective_from=self.yesterday)
        revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=self.yesterday)
        ShiftDaySchedule.objects.create(revision=revision, weekday=self.yesterday.strftime("%A").upper(),
            is_working=True, start_time=dt.time(22), end_time=dt.time(6), ends_next_day=True)
        Attendance.objects.create(employee=self.karthik, branch=self.branch_a, attendance_date=self.today,
            check_in_at=timezone.make_aware(dt.datetime.combine(self.today, dt.time(2))),
            check_out_at=timezone.make_aware(dt.datetime.combine(self.today, dt.time(6))))
        response = self.get(f"{BASE}muster/", start_date=self.yesterday, end_date=self.yesterday, branch=self.branch_a.pk)
        self.assertEqual(response.status_code, 200, response.content)
        row = next(item for item in response.json()["data"]["results"] if item["employee_code"] == self.karthik.employee_code)
        self.assertEqual((row["values"], row["full_days"]), (["FD"], 1))

    def test_report_durations_use_hours_and_minutes_without_late_labels(self):
        self.assertEqual(_format_minutes(719), "11h 59m")
        self.assertEqual(_format_minutes(432), "7h 12m")
        self.assertEqual(_format_minutes(60), "1h")
        self.assertEqual(_format_minutes(59), "59m")
        calculated = _calculated_cell("09:00 AM", {
            "primary_status": "FD", "primary_status_display": "FD",
            "is_late": True, "late_minutes": 719,
            "is_early_out": True, "early_out_minutes": 432,
        })
        self.assertEqual(calculated, "09:00 AM · FD · 11h 59m · 7h 12m")

    def test_muster_without_policy_preserves_legacy_completed_and_incomplete_classification(self):
        response = self.get(f"{BASE}muster/", start_date=self.today, end_date=self.today, branch=self.branch_a.pk)
        self.assertEqual(response.status_code, 200, response.content)
        rows = {row["employee_code"]: row for row in response.json()["data"]["results"]}

        # Without an effective schedule, a completed session cannot be safely
        # classified by hours; an open session is explicitly an incomplete punch.
        self.assertEqual(rows[self.arun.employee_code]["values"], ["SCHEDULE_UNAVAILABLE"])
        self.assertEqual(rows[self.divya.employee_code]["values"], ["MISSING_PUNCH"])

    def test_muster_without_policy_keeps_manual_adjustments_and_week_offs(self):
        AttendanceAdjustment.objects.create(
            employee=self.arun, attendance_date=self.today, code="HD",
            updated_by=self.superadmin, reason="Approved manual adjustment",
        )
        shift = Shift.objects.create(branch=self.branch_a, name="Week-off fixture")
        assignment = ShiftAssignment.objects.create(employee=self.karthik, shift=shift, effective_from=self.today)
        AssignmentWeekOff.objects.create(assignment=assignment, weekday=self.today.strftime("%A").upper())

        response = self.get(f"{BASE}muster/", start_date=self.today, end_date=self.today, branch=self.branch_a.pk)
        self.assertEqual(response.status_code, 200, response.content)
        rows = {row["employee_code"]: row for row in response.json()["data"]["results"]}
        self.assertEqual(rows[self.arun.employee_code]["values"], ["HD"])
        self.assertEqual(rows[self.karthik.employee_code]["values"], ["WO"])

    def test_attendance_reports_share_one_primary_status_late_and_worked_duration(self):
        shift = Shift.objects.create(branch=self.branch_a, name="Report Day Shift")
        ShiftAssignment.objects.create(employee=self.arun, shift=shift, effective_from=self.today)
        revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=self.today, created_by=self.superadmin)
        ShiftDaySchedule.objects.create(
            revision=revision, weekday=self.today.strftime("%A").upper(), is_working=True,
            start_time=dt.time(9), end_time=dt.time(18),
        )
        policy = AttendancePolicy.objects.create(
            organization=self.org, name="Report Policy", scope=AttendancePolicy.Scope.SHIFT,
            shift=shift, created_by=self.superadmin, status=AttendancePolicy.Status.PUBLISHED,
        )
        AttendancePolicyVersion.objects.create(
            policy=policy, version=1, effective_from=self.today, created_by=self.superadmin,
            status=AttendancePolicyVersion.Status.PUBLISHED, automatic_classification_enabled=True,
            full_day_threshold_type="PERCENTAGE", full_day_threshold_value=90,
            half_day_threshold_type="PERCENTAGE", half_day_threshold_value=50,
            grace_period_enabled=True, grace_period_minutes=10,
        )

        outputs = {}
        for report in ("attendance-master", "daily-punch", "shift-wise", "working-hours", "muster", "branch-wise-punch"):
            response = self.get(f"{BASE}{report}/", start_date=self.today, end_date=self.today, branch=self.branch_a.pk)
            self.assertEqual(response.status_code, 200, (report, response.content))
            rows = response.json()["data"]["results"]
            row = next(item for item in rows if
                       item.get("employee_code") == self.arun.employee_code
                       or item.get("employee", {}).get("employee_code") == self.arun.employee_code)
            if report == "attendance-master":
                calculation = row["calculation"]
            elif report == "muster":
                calculation = row["calculations"][0]
                self.assertEqual(row["values"][0], "FD")
            elif report in ("daily-punch", "working-hours", "branch-wise-punch"):
                calculation = row["calculations"][0]
            else:
                calculation = row["calculation"]
            outputs[report] = (calculation["primary_status"], calculation["is_late"], calculation["actual_work_minutes"])

        self.assertEqual(set(outputs.values()), {("FD", True, 536)})

    def test_all_report_endpoints_return_scoped_real_data_envelopes(self):
        for report in (
            "attendance-master", "daily-punch", "shift-wise", "working-hours",
            "muster", "branch-wise-punch", "leave-taken",
        ):
            response = self.get(f"{BASE}{report}/", start_date=self.today, end_date=self.today)
            self.assertEqual(response.status_code, 200, (report, response.content))
            body = response.json()["data"]
            for key in ("count", "page", "page_size", "total_pages", "dates", "results"):
                self.assertIn(key, body, report)
        self.assertTrue(self.get(f"{BASE}leave-taken/", start_date=self.today, end_date=self.today).json()["data"]["source_available"])

    def test_leave_taken_api_preserves_attendance_flags_and_approved_leave_records(self):
        LeaveRequest.objects.create(
            employee=self.arun, branch=self.branch_a, leave_type="Annual",
            start_date=self.today, end_date=self.today, duration="FULL_DAY", total_days="1.0",
            reason="Approved report fixture", status=LeaveRequest.Status.APPROVED,
        )
        response = self.get(f"{BASE}leave-taken/", start_date=self.today, end_date=self.today, branch=self.branch_a.pk)
        self.assertEqual(response.status_code, 200, response.content)
        data = response.json()["data"]
        self.assertTrue(data["source_available"])
        self.assertTrue(data["attendance_calculation_available"])
        self.assertTrue(data["leave_classification_integration_available"])
        self.assertEqual(data["results"][0]["employee_code"], self.arun.employee_code)
        self.assertEqual(data["results"][0]["days"], 1)
        self.assertEqual(data["results"][0]["attendance_calculations"][0]["employee_id"], self.arun.pk)

    def test_approved_leave_with_punches_is_reported_as_a_leave_conflict(self):
        LeaveRequest.objects.create(employee=self.arun, branch=self.branch_a, leave_type="Annual",
            start_date=self.today, end_date=self.today, duration="FULL_DAY", total_days="1.0",
            reason="Approved while punch records exist", status=LeaveRequest.Status.APPROVED)
        response = self.get(f"{BASE}attendance-master/", start_date=self.today, end_date=self.today, branch=self.branch_a.pk)
        self.assertEqual(response.status_code, 200, response.content)
        row = next(item for item in response.json()["data"]["results"] if item["employee"]["employee_code"] == self.arun.employee_code)
        calc = row["calculation"]
        self.assertEqual(calc["primary_status"], "LEAVE_CONFLICT")
        self.assertEqual(calc["primary_status_display"], "Leave and Attendance Conflict")
        self.assertEqual(calc["leave_status"], "APPROVED")
        self.assertEqual(calc["leave_duration"], "FULL_DAY")
        self.assertTrue(calc["leave_conflict"])
        self.assertIn("APPROVED_LEAVE_WITH_PUNCHES", calc["review_reasons"])

    def test_approved_leave_without_punches_is_leave_not_absent(self):
        LeaveRequest.objects.create(employee=self.karthik, branch=self.branch_a, leave_type="Annual",
            start_date=self.today, end_date=self.today, duration="FULL_DAY", total_days="1.0",
            reason="No punches on leave day", status=LeaveRequest.Status.APPROVED)
        response = self.get(f"{BASE}muster/", start_date=self.today, end_date=self.today, branch=self.branch_a.pk)
        self.assertEqual(response.status_code, 200, response.content)
        row = next(item for item in response.json()["data"]["results"] if item["employee_code"] == self.karthik.employee_code)
        self.assertEqual(row["values"], ["LEAVE"])
        self.assertEqual(row["calculations"][0]["primary_status_display"], "Leave")
        self.assertEqual(row["calculations"][0]["leave_status"], "APPROVED")
        self.assertFalse(row["calculations"][0]["leave_conflict"])

    def test_approved_half_day_leave_can_coexist_with_calculated_half_day_work(self):
        shift = Shift.objects.create(branch=self.branch_a, name="Half-day leave fixture")
        ShiftAssignment.objects.create(employee=self.karthik, shift=shift, effective_from=self.today)
        revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=self.today, created_by=self.superadmin)
        ShiftDaySchedule.objects.create(revision=revision, weekday=self.today.strftime("%A").upper(),
            is_working=True, start_time=dt.time(9), end_time=dt.time(18))
        policy = AttendancePolicy.objects.create(organization=self.org, name="Half-day leave policy",
            scope=AttendancePolicy.Scope.SHIFT, shift=shift, created_by=self.superadmin,
            status=AttendancePolicy.Status.PUBLISHED)
        AttendancePolicyVersion.objects.create(policy=policy, version=1, effective_from=self.today,
            created_by=self.superadmin, status=AttendancePolicyVersion.Status.PUBLISHED,
            automatic_classification_enabled=True, full_day_threshold_type="PERCENTAGE",
            full_day_threshold_value=90, half_day_threshold_type="PERCENTAGE", half_day_threshold_value=50)
        self.attendance(self.karthik, self.today, (9, 0), (14, 0))
        LeaveRequest.objects.create(employee=self.karthik, branch=self.branch_a, leave_type="Annual",
            start_date=self.today, end_date=self.today, duration="HALF_DAY", total_days="0.5",
            reason="Approved half day", status=LeaveRequest.Status.APPROVED)
        response = self.get(f"{BASE}muster/", start_date=self.today, end_date=self.today, branch=self.branch_a.pk)
        self.assertEqual(response.status_code, 200, response.content)
        row = next(item for item in response.json()["data"]["results"] if item["employee_code"] == self.karthik.employee_code)
        self.assertEqual(row["values"], ["HD"])
        self.assertEqual(row["calculations"][0]["leave_duration"], "HALF_DAY")
        self.assertFalse(row["calculations"][0]["leave_conflict"])

    def test_pending_rejected_and_withdrawn_leave_do_not_change_attendance_status(self):
        from apps.attendance.calculation_service import calculate_attendance_day
        leave = LeaveRequest.objects.create(employee=self.karthik, branch=self.branch_a, leave_type="Annual",
            start_date=self.today, end_date=self.today, duration="FULL_DAY", total_days="1.0",
            reason="Status coexistence fixture", status=LeaveRequest.Status.PENDING)
        for leave_status in (LeaveRequest.Status.PENDING, LeaveRequest.Status.REJECTED, LeaveRequest.Status.WITHDRAWN):
            leave.status = leave_status
            leave.save(update_fields=("status",))
            result = calculate_attendance_day(self.karthik, self.today, [])
            self.assertEqual(result.leave_status, leave_status)
            self.assertEqual(result.primary_status, "SCHEDULE_UNAVAILABLE")
            self.assertFalse(result.leave_conflict)

    def test_optional_holiday_is_in_central_muster_result(self):
        Holiday.objects.create(organization=self.org, holiday_date=self.today, name="Local Festival",
            kind=Holiday.Kind.OPTIONAL, is_optional=True, work_allowed=True, overtime_eligible=True,
            comp_off_eligible=True, created_by=self.superadmin)
        response = self.get(f"{BASE}muster/", start_date=self.today, end_date=self.today, branch=self.branch_a.pk)
        self.assertEqual(response.status_code, 200, response.content)
        row = next(item for item in response.json()["data"]["results"] if item["employee_code"] == self.arun.employee_code)
        calculation = row["calculations"][0]
        self.assertEqual(calculation["holiday_name"], "Local Festival")
        self.assertEqual(calculation["holiday_kind"], "OPTIONAL")
        self.assertTrue(calculation["holiday_worked"])
        self.assertTrue(calculation["holiday_overtime_eligible"])
        self.assertTrue(calculation["comp_off_eligible"])
        self.assertEqual(row["holiday_days"], 1)

    def test_holiday_api_prevents_duplicates_and_comp_off_is_approved_idempotently(self):
        client = self.api(self.superadmin)
        holiday_response = client.post("/api/v1/attendance/holidays/", {
            "organization_id": self.org.pk, "branch_id": self.branch_a.pk,
            "holiday_date": self.today.isoformat(), "name": "Branch Festival", "kind": "FESTIVAL",
            "work_allowed": True, "overtime_eligible": True, "comp_off_eligible": True,
            "comp_off_expiry_days": 45,
        }, format="json")
        self.assertEqual(holiday_response.status_code, 201, holiday_response.content)
        holiday_id = holiday_response.json()["data"]["id"]
        duplicate = client.post("/api/v1/attendance/holidays/", {
            "organization_id": self.org.pk, "branch_id": self.branch_a.pk,
            "holiday_date": self.today.isoformat(), "name": "Branch Festival", "kind": "FESTIVAL",
        }, format="json")
        self.assertEqual(duplicate.status_code, 400, duplicate.content)
        payload = {"employee_id": self.arun.pk, "worked_date": self.today.isoformat()}
        first = client.post(f"/api/v1/attendance/holidays/{holiday_id}/comp-off/", payload, format="json")
        second = client.post(f"/api/v1/attendance/holidays/{holiday_id}/comp-off/", payload, format="json")
        self.assertEqual(first.status_code, 201, first.content)
        self.assertEqual(second.status_code, 200, second.content)
        self.assertEqual(first.json()["data"]["id"], second.json()["data"]["id"])
        review = client.patch(f"/api/v1/attendance/holidays/{holiday_id}/comp-off/", {
            "credit_id": first.json()["data"]["id"], "status": "APPROVED",
        }, format="json")
        self.assertEqual(review.status_code, 200, review.content)
        listing = client.get(f"/api/v1/attendance/holidays/{holiday_id}/comp-off/")
        self.assertEqual(listing.status_code, 200, listing.content)
        self.assertEqual(listing.json()["data"]["results"][0]["status"], "APPROVED")

    def test_overnight_shift_uses_next_calendar_day_and_calculates_late_early(self):
        from django.utils import timezone
        from apps.attendance.test_admin_api import at
        from apps.attendance.calculation_service import calculate_attendance_day

        shift = Shift.objects.create(branch=self.branch_b, name="Night shift")
        assignment = ShiftAssignment.objects.create(employee=self.meena, shift=shift, effective_from=self.today)
        AssignmentWeekOff.objects.create(assignment=assignment, weekday=self.today.strftime("%A").upper())
        revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=self.today, created_by=self.superadmin)
        ShiftDaySchedule.objects.create(revision=revision, weekday=self.today.strftime("%A").upper(),
            is_working=True, start_time=dt.time(22), end_time=dt.time(6), ends_next_day=True,
            break_start_time=dt.time(2), break_end_time=dt.time(2, 30))
        policy = AttendancePolicy.objects.create(organization=self.org, name="Night Policy", scope=AttendancePolicy.Scope.SHIFT,
            shift=shift, created_by=self.superadmin, status=AttendancePolicy.Status.PUBLISHED)
        AttendancePolicyVersion.objects.create(policy=policy, version=1, effective_from=self.today,
            created_by=self.superadmin, status=AttendancePolicyVersion.Status.PUBLISHED,
            grace_period_enabled=True, grace_period_minutes=5)
        session = self.attendance(self.meena, self.today, (22, 10), None,
            check_out_at=at(self.today + dt.timedelta(days=1), 6, 10))
        Holiday.objects.create(organization=self.org, branch=self.branch_b, holiday_date=self.today,
            name="Night Work Holiday", kind=Holiday.Kind.PUBLIC, overtime_eligible=True,
            comp_off_eligible=True, created_by=self.superadmin)
        result = calculate_attendance_day(self.meena, self.today, [session], week_off=True)
        self.assertEqual(result.scheduled_gross_minutes, 480)
        self.assertEqual(result.scheduled_unpaid_break_minutes, 30)
        self.assertTrue(result.is_late)
        self.assertEqual(result.late_minutes, 10)
        self.assertFalse(result.is_early_out)
        self.assertTrue(result.week_off)
        self.assertTrue(result.holiday_worked)
        self.assertTrue(result.holiday_overtime_eligible)
        self.assertTrue(result.comp_off_eligible)
        self.assertEqual(result.scheduled_end[:10], (self.today + dt.timedelta(days=1)).isoformat())

    def test_post_midnight_check_in_is_reported_on_overnight_shift_start_date(self):
        from apps.attendance.test_admin_api import at

        work_date = self.yesterday
        shift = Shift.objects.create(branch=self.branch_b, name="Cross midnight report shift")
        ShiftAssignment.objects.create(employee=self.meena, shift=shift, effective_from=work_date)
        revision = ShiftScheduleRevision.objects.create(shift=shift, effective_from=work_date, created_by=self.superadmin)
        ShiftDaySchedule.objects.create(revision=revision, weekday=work_date.strftime("%A").upper(),
            is_working=True, start_time=dt.time(22), end_time=dt.time(6), ends_next_day=True)
        self.attendance(self.meena, self.today, (0, 10), None, check_out_at=at(self.today, 6, 10))
        response = self.get(f"{BASE}attendance-master/", start_date=work_date, end_date=work_date, branch=self.branch_b.pk)
        self.assertEqual(response.status_code, 200, response.content)
        row = next(item for item in response.json()["data"]["results"] if item["employee"]["employee_code"] == self.meena.employee_code)
        self.assertEqual(row["attendance_date"], work_date.isoformat())
        self.assertEqual(row["calculation"]["actual_work_minutes"], 360)
        self.assertEqual(row["calculation"]["scheduled_start"][:10], work_date.isoformat())

    def test_recalculation_preview_approval_and_payroll_lock_block_are_audited(self):
        from apps.attendance.models import HistoricalRecalculation
        reviewer = type(self.superadmin).objects.create_user("9111000099", role="SUPERADMIN", is_superuser=True)
        response = self.api(self.superadmin).post(f"{BASE.replace('reports/', 'attendance/') }recalculations/preview/", {
            "organization_id": self.org.pk, "start_date": self.today.isoformat(), "end_date": self.today.isoformat(),
            "reason": "Review revised attendance policy outcomes",
        }, format="json")
        self.assertEqual(response.status_code, 201, response.content)
        recalculation_id = response.json()["data"]["id"]
        approve = self.api(reviewer).post(f"/api/v1/attendance/recalculations/{recalculation_id}/approve/", {}, format="json")
        self.assertEqual(approve.status_code, 200, approve.content)
        apply = self.api(reviewer).post(f"/api/v1/attendance/recalculations/{recalculation_id}/apply/", {}, format="json")
        self.assertEqual(apply.status_code, 409, apply.content)
        self.assertEqual(HistoricalRecalculation.objects.get(pk=recalculation_id).status, "BLOCKED")
        self.assertEqual(HistoricalRecalculationAudit.objects.filter(recalculation_id=recalculation_id).count(), 3)

    def test_attendance_master_reuses_existing_punch_and_working_time_rules(self):
        response = self.get(f"{BASE}attendance-master/", start_date=self.today, end_date=self.today, branch=self.branch_a.pk)
        self.assertEqual(response.status_code, 200, response.content)
        data = response.json()["data"]
        self.assertEqual(data["count"], 3)
        arun = next(row for row in data["results"] if row["employee"]["employee_code"] == "EMP001")
        self.assertEqual(arun["working_seconds"], 8 * 3600 + 56 * 60)
        self.assertEqual(arun["first_punch_at"], self.arun_att.check_in_at.isoformat())
        self.assertEqual(arun["total_break_seconds"], 0)
        self.assertEqual(arun["break_hours_display"], "-")

    def test_employee_date_matrix_uses_actual_attendance(self):
        response = self.get(f"{BASE}daily-punch/", start_date=self.today, end_date=self.today)
        self.assertEqual(response.status_code, 200, response.content)
        rows = response.json()["data"]["results"]
        arun = next(row for row in rows if row["employee_code"] == "EMP001")
        self.assertEqual(arun["values"], ["09:12 AM"])

    def test_xlsx_export_contains_all_filtered_rows(self):
        response = self.get(f"{BASE}attendance-master/export/", start_date=self.today,
                            end_date=self.today, branch=self.branch_a.pk, export_format="xlsx")
        self.assertEqual(response.status_code, 200, response.content)
        workbook = load_workbook(BytesIO(response.content), read_only=True)
        rows = list(workbook.active.values)
        self.assertEqual(rows[0][0:5], ("Employee", "Employee ID", "Role", "Department", "Date"))
        self.assertEqual(len(rows), 4)
        values = " ".join(str(value) for row in rows for value in row)
        self.assertIn("Shift Schedule Unavailable", values)
        self.assertIn("Missing Punch", values)

    @unittest.skipUnless(importlib.util.find_spec("reportlab"), "reportlab is installed from backend requirements")
    def test_pdf_export_is_a_real_pdf_attachment(self):
        response = self.get(f"{BASE}attendance-master/export/", start_date=self.today,
                            end_date=self.today, export_format="pdf")
        self.assertEqual(response.status_code, 200, response.content[:200])
        self.assertEqual(response["Content-Type"], "application/pdf")
        self.assertTrue(response.content.startswith(b"%PDF"))
