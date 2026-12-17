from django.urls import path

from .views import (
    EmployeePayrollAssignmentHistoryView,
    PayrollAssignmentCreateView,
    PayrollGroupDetailView,
    PayrollGroupEmployeesView,
    PayrollGroupListCreateView,
    PayrollGroupStatusView,
    PayrollRunListCreateView, PayrollRunDetailView, PayrollRunCalculateView,
    PayrollRunReviewView, PayrollRecordReviewView, PayrollFinalizeView,
    PayrollRegisterView, PayrollAdjustmentListCreateView, PayrollAdjustmentReviewView,
    PayrollSettingsView,
    PayrollSummaryView,
    PayrollEligibleEmployeesView,
)

urlpatterns = [
    path("groups/", PayrollGroupListCreateView.as_view(), name="payroll-group-list-create"),
    path("groups/<int:pk>/", PayrollGroupDetailView.as_view(), name="payroll-group-detail"),
    path("groups/<int:pk>/status/", PayrollGroupStatusView.as_view(), name="payroll-group-status"),
    path("groups/<int:pk>/employees/", PayrollGroupEmployeesView.as_view(), name="payroll-group-employees"),
    path("assignments/", PayrollAssignmentCreateView.as_view(), name="payroll-assignment-create"),
    path("employees/<int:employee_id>/assignments/", EmployeePayrollAssignmentHistoryView.as_view(), name="employee-payroll-assignment-history"),
    path("runs/", PayrollRunListCreateView.as_view(), name="payroll-run-list-create"),
    path("eligible-employees/", PayrollEligibleEmployeesView.as_view(), name="payroll-eligible-employees"),
    path("runs/<int:pk>/", PayrollRunDetailView.as_view(), name="payroll-run-detail"),
    path("runs/<int:pk>/calculate/", PayrollRunCalculateView.as_view(), name="payroll-run-calculate"),
    path("runs/<int:pk>/recalculate/", PayrollRunCalculateView.as_view(), name="payroll-run-recalculate"),
    path("runs/<int:pk>/review/", PayrollRunReviewView.as_view(), name="payroll-run-review"),
    path("runs/<int:pk>/finalize/", PayrollFinalizeView.as_view(), name="payroll-run-finalize"),
    path("runs/<int:pk>/register/", PayrollRegisterView.as_view(), name="payroll-run-register"),
    path("runs/<int:pk>/summary/", PayrollSummaryView.as_view(), name="payroll-run-summary"),
    path("records/<int:pk>/review/", PayrollRecordReviewView.as_view(), name="payroll-record-review"),
    path("records/<int:record_id>/adjustments/", PayrollAdjustmentListCreateView.as_view(), name="payroll-adjustments"),
    path("adjustments/<int:pk>/review/", PayrollAdjustmentReviewView.as_view(), name="payroll-adjustment-review"),
    path("settings/", PayrollSettingsView.as_view(), name="payroll-settings"),
]
