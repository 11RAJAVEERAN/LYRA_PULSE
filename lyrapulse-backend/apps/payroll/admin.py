from django.contrib import admin

from .models import PayrollAdjustment, PayrollAudit, PayrollGroup, PayrollGroupAssignment, PayrollRecord, PayrollRun, PayrollSettings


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


@admin.register(PayrollSettings)
class PayrollSettingsAdmin(admin.ModelAdmin):
    list_display = ("organization", "payable_days_basis", "rounding_precision", "updated_at")
    readonly_fields = tuple(field.name for field in PayrollSettings._meta.fields)


@admin.register(PayrollRun)
class PayrollRunAdmin(admin.ModelAdmin):
    list_display = ("organization", "branch", "payroll_group", "year", "month", "status", "total_to_pay")
    list_filter = ("status", "year", "month", "organization", "branch")
    readonly_fields = tuple(field.name for field in PayrollRun._meta.fields)


@admin.register(PayrollRecord)
class PayrollRecordAdmin(admin.ModelAdmin):
    list_display = ("employee_code", "employee_name", "run", "gross_earnings", "total_deductions", "to_pay", "reviewed")
    list_filter = ("run__status", "run__organization", "run__year", "run__month")
    search_fields = ("employee_code", "employee_name")
    readonly_fields = tuple(field.name for field in PayrollRecord._meta.fields)


@admin.register(PayrollAdjustment)
class PayrollAdjustmentAdmin(admin.ModelAdmin):
    list_display = ("record", "kind", "amount", "status", "created_at")
    list_filter = ("kind", "status")
    readonly_fields = tuple(field.name for field in PayrollAdjustment._meta.fields)


@admin.register(PayrollAudit)
class PayrollAuditAdmin(admin.ModelAdmin):
    list_display = ("run", "actor", "action", "created_at")
    readonly_fields = tuple(field.name for field in PayrollAudit._meta.fields)
