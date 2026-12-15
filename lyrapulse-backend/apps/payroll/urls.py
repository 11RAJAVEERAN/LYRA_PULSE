from django.urls import path

from .views import (
    EmployeePayrollAssignmentHistoryView,
    PayrollAssignmentCreateView,
    PayrollGroupDetailView,
    PayrollGroupEmployeesView,
    PayrollGroupListCreateView,
    PayrollGroupStatusView,
)

urlpatterns = [
    path("groups/", PayrollGroupListCreateView.as_view(), name="payroll-group-list-create"),
    path("groups/<int:pk>/", PayrollGroupDetailView.as_view(), name="payroll-group-detail"),
    path("groups/<int:pk>/status/", PayrollGroupStatusView.as_view(), name="payroll-group-status"),
    path("groups/<int:pk>/employees/", PayrollGroupEmployeesView.as_view(), name="payroll-group-employees"),
    path("assignments/", PayrollAssignmentCreateView.as_view(), name="payroll-assignment-create"),
    path("employees/<int:employee_id>/assignments/", EmployeePayrollAssignmentHistoryView.as_view(), name="employee-payroll-assignment-history"),
]
