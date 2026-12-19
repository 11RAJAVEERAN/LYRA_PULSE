from apps.attendance.models import Attendance, AttendanceAdjustment
from apps.attendance.test_admin_api import AdminAttendanceTestCase

from .models import LeaveRequest


MARK = "/api/v1/leaves/admin/mark/"
ATTENDANCE_LOG = "/api/v1/attendance/admin/log/"


class AdminLeaveMarkApiTests(AdminAttendanceTestCase):
    def test_admin_marks_single_date_leave_and_attendance_log_shows_leave(self):
        response = self.api(self.admin_a).post(MARK, {
            "employee_id": self.karthik.pk,
            "leave_type": "Annual",
            "start_date": self.yesterday.isoformat(),
            "end_date": self.yesterday.isoformat(),
            "duration": "FULL_DAY",
            "reason": "Admin regularization",
        }, format="json")

        self.assertEqual(response.status_code, 201, response.content)
        leave = LeaveRequest.objects.get(employee=self.karthik)
        self.assertEqual(leave.leave_type, "ANNUAL")
        self.assertEqual(leave.status, LeaveRequest.Status.APPROVED)
        self.assertEqual(leave.reviewed_by, self.admin_a)
        self.assertEqual(leave.reason, "Admin regularization")

        attendance = self.api(self.admin_a).get(ATTENDANCE_LOG, {
            "employee_id": self.karthik.pk,
            "branch_id": self.branch_a.pk,
            "start_date": self.yesterday.isoformat(),
            "end_date": self.yesterday.isoformat(),
            "selected_date": self.yesterday.isoformat(),
        })
        self.assertEqual(attendance.status_code, 200, attendance.content)
        day = attendance.json()["data"]["dates"][0]
        self.assertEqual(day["classification"], "LV")
        self.assertEqual(day["classification_display"], "Leave")
        self.assertEqual(day["sessions"], [])

    def test_admin_cannot_mark_leave_over_existing_attendance_adjustment(self):
        AttendanceAdjustment.objects.create(
            employee=self.karthik,
            attendance_date=self.yesterday,
            code=AttendanceAdjustment.Code.FULL_DAY,
            updated_by=self.admin_a,
            reason="Existing adjustment",
        )
        response = self.api(self.admin_a).post(MARK, {
            "employee_id": self.karthik.pk,
            "leave_type": "Annual",
            "start_date": self.yesterday.isoformat(),
            "end_date": self.yesterday.isoformat(),
            "duration": "FULL_DAY",
            "reason": "Admin regularization",
        }, format="json")

        self.assertEqual(response.status_code, 400, response.content)
        self.assertFalse(LeaveRequest.objects.filter(employee=self.karthik).exists())

    def test_marking_leave_never_removes_original_punches(self):
        response = self.api(self.admin_a).post(MARK, {
            "employee_id": self.divya.pk,
            "leave_type": "Annual",
            "start_date": self.today.isoformat(),
            "end_date": self.today.isoformat(),
            "duration": "HALF_DAY",
            "reason": "Admin regularization",
        }, format="json")

        self.assertEqual(response.status_code, 201, response.content)
        self.assertTrue(Attendance.objects.filter(pk=self.divya_att.pk).exists())
        self.assertEqual(
            Attendance.objects.get(pk=self.divya_att.pk).check_in_at,
            self.divya_att.check_in_at,
        )
