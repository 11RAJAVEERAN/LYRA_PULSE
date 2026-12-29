from django.urls import path

from .admin_views import (
    AdminAttendanceDetailView, AdminAttendanceExportView, AdminAttendanceListView, AdminAttendanceSummaryView,
)
from .views import (
    AttendancePhotoView, CheckInView, CheckOutView, EmployeeAttendanceHistoryView,
    TodayAttendanceView, VerifyLocationView,
    EmployeeAttendanceDayView,
)
from .device_views import AdminManualAttendanceView, FingerprintAttendanceEventView
from .bulk_adjustment_api import (
    AttendanceAdjustmentBulkUpdateView, AttendanceAdjustmentCodesView, AttendanceAdjustmentDeleteView,
    AttendanceAdjustmentExportView, AttendanceAdjustmentGridView,
)
from .attendance_log_views import AttendanceLogView, AttendancePunchCreateView, AttendancePunchUpdateView
from .policy_views import (
    AttendancePolicyArchiveView, AttendancePolicyAuditView, AttendancePolicyCloneView,
    AttendancePolicyDetailView, AttendancePolicyListCreateView, AttendancePolicyOptionsView,
    AttendancePolicyPublishView, AttendancePolicyResolveView, AttendancePolicyVersionDetailView,
    AttendancePolicyVersionsView, AttendancePolicyBreaksView,
)
from .rule_views import (
    HolidayCalendarView, HolidayCompOffView, HistoricalRecalculationApproveView,
    HistoricalRecalculationApplyView, HistoricalRecalculationHistoryView,
    HistoricalRecalculationPreviewView,
)

urlpatterns = [
    path("holidays/", HolidayCalendarView.as_view(), name="attendance-holiday-calendar"),
    path("holidays/<int:holiday_id>/comp-off/", HolidayCompOffView.as_view(), name="attendance-holiday-comp-off"),
    path("recalculations/preview/", HistoricalRecalculationPreviewView.as_view(), name="attendance-recalculation-preview"),
    path("recalculations/history/", HistoricalRecalculationHistoryView.as_view(), name="attendance-recalculation-history"),
    path("recalculations/<int:recalculation_id>/approve/", HistoricalRecalculationApproveView.as_view(), name="attendance-recalculation-approve"),
    path("recalculations/<int:recalculation_id>/apply/", HistoricalRecalculationApplyView.as_view(), name="attendance-recalculation-apply"),
    path("policies/options/", AttendancePolicyOptionsView.as_view(), name="attendance-policy-options"),
    path("policies/resolve/", AttendancePolicyResolveView.as_view(), name="attendance-policy-resolve"),
    path("policies/", AttendancePolicyListCreateView.as_view(), name="attendance-policy-list-create"),
    path("policies/<int:policy_id>/", AttendancePolicyDetailView.as_view(), name="attendance-policy-detail"),
    path("policies/<int:policy_id>/versions/", AttendancePolicyVersionsView.as_view(), name="attendance-policy-versions"),
    path("policies/<int:policy_id>/versions/<int:version_id>/", AttendancePolicyVersionDetailView.as_view(), name="attendance-policy-version-detail"),
    path("policies/<int:policy_id>/versions/<int:version_id>/breaks/", AttendancePolicyBreaksView.as_view(), name="attendance-policy-breaks"),
    path("policies/<int:policy_id>/versions/<int:version_id>/publish/", AttendancePolicyPublishView.as_view(), name="attendance-policy-publish"),
    path("policies/<int:policy_id>/clone/", AttendancePolicyCloneView.as_view(), name="attendance-policy-clone"),
    path("policies/<int:policy_id>/archive/", AttendancePolicyArchiveView.as_view(), name="attendance-policy-archive"),
    path("policies/<int:policy_id>/audit/", AttendancePolicyAuditView.as_view(), name="attendance-policy-audit"),
    # ==========================================
    # MOBILE EMPLOYEE ATTENDANCE APIs (unchanged)
    # ==========================================
    path("verify-location/", VerifyLocationView.as_view(), name="attendance-verify-location"),
    path("check-in/", CheckInView.as_view(), name="attendance-check-in"),
    path("check-out/", CheckOutView.as_view(), name="attendance-check-out"),
    path("today/", TodayAttendanceView.as_view(), name="attendance-today"),
    path("history/", EmployeeAttendanceHistoryView.as_view(), name="attendance-history"),
    path("day/<str:attendance_date>/", EmployeeAttendanceDayView.as_view(), name="attendance-day-detail"),
    path("<int:attendance_id>/photos/<str:kind>/", AttendancePhotoView.as_view(), name="attendance-photo"),
    path("fingerprint/events/", FingerprintAttendanceEventView.as_view(), name="attendance-fingerprint-event"),

    # ==========================================
    # ADMIN WEB ATTENDANCE APIs (read-only)
    # ==========================================
    path("admin/", AdminAttendanceListView.as_view(), name="attendance-admin-list"),
    path("admin/summary/", AdminAttendanceSummaryView.as_view(), name="attendance-admin-summary"),
    path("admin/export/", AdminAttendanceExportView.as_view(), name="attendance-admin-export"),
    path("admin/bulk-adjustments/", AttendanceAdjustmentGridView.as_view(), name="attendance-bulk-adjustments-grid"),
    path("admin/bulk-adjustments/codes/", AttendanceAdjustmentCodesView.as_view(), name="attendance-bulk-adjustments-codes"),
    path("admin/bulk-adjustments/save/", AttendanceAdjustmentBulkUpdateView.as_view(), name="attendance-bulk-adjustments-save"),
    path(
        "admin/<int:employee_id>/adjustments/<str:attendance_date>/",
        AttendanceAdjustmentDeleteView.as_view(),
        name="attendance-admin-full-day-adjustment-delete",
    ),
    path("admin/bulk-adjustments/export/", AttendanceAdjustmentExportView.as_view(), name="attendance-bulk-adjustments-export"),
    path("admin/log/", AttendanceLogView.as_view(), name="attendance-admin-log"),
    path("admin/log/punches/", AttendancePunchCreateView.as_view(), name="attendance-admin-log-punch-create"),
    path("admin/log/punches/<int:attendance_id>/", AttendancePunchUpdateView.as_view(), name="attendance-admin-log-punch-update"),
    path("admin/manual/", AdminManualAttendanceView.as_view(), name="attendance-admin-manual"),
    path("admin/<int:employee_id>/", AdminAttendanceDetailView.as_view(), name="attendance-admin-detail"),
]
