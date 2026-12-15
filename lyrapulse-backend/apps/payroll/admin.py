from django.contrib import admin

from .models import PayrollGroup, PayrollGroupAssignment


@admin.register(PayrollGroup)
class PayrollGroupAdmin(admin.ModelAdmin):
    list_display = ("name", "code", "payroll_type", "organization", "branch", "is_active")
    list_filter = ("payroll_type", "is_active", "organization", "branch")
    search_fields = ("name", "code", "organization__name", "branch__name")
    readonly_fields = ("created_at", "updated_at", "created_by", "updated_by")


@admin.register(PayrollGroupAssignment)
class PayrollGroupAssignmentAdmin(admin.ModelAdmin):
    list_display = ("employee", "payroll_group", "branch", "assigned_at", "ended_at")
    list_filter = ("organization", "branch", "payroll_group")
    search_fields = ("employee__employee_code", "employee__user__first_name", "payroll_group__name")
    readonly_fields = tuple(field.name for field in PayrollGroupAssignment._meta.fields)
