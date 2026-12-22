from rest_framework import serializers

from apps.accounts.models import User
from apps.branches.models import Branch
from apps.employees.models import Employee
from apps.organizations.models import Organization
from .models import PayrollAdjustment, PayrollGroup, PayrollGroupAssignment, PayrollRecord, PayrollRun, PayrollSettings


class PayrollGroupSerializer(serializers.ModelSerializer):
    organization_name = serializers.CharField(source="organization.name", read_only=True, default=None)
    branch_name = serializers.CharField(source="branch.name", read_only=True, default=None)
    payroll_type_label = serializers.CharField(source="get_payroll_type_display", read_only=True)
    assigned_employee_count = serializers.SerializerMethodField()
    created_by_name = serializers.CharField(source="created_by.full_name", read_only=True, default=None)
    organization = serializers.PrimaryKeyRelatedField(queryset=Organization.objects.filter(is_active=True), allow_null=True, required=False)
    branch = serializers.PrimaryKeyRelatedField(queryset=Branch.objects.filter(is_active=True), allow_null=True, required=False)

    class Meta:
        model = PayrollGroup
        fields = (
            "id", "organization", "organization_name", "branch", "branch_name", "name", "code",
            "payroll_type", "payroll_type_label", "description", "salary_frequency",
            "attendance_based_salary", "pf_applicable", "esic_applicable", "pf_employee_rate",
            "pf_employer_rate", "esic_employee_rate", "esic_employer_rate", "pf_wage_basis", "esic_wage_basis", "hourly_rate",
            "overtime_enabled", "overtime_multiplier", "is_active", "assigned_employee_count",
            "created_at", "updated_at", "created_by", "created_by_name",
        )
        read_only_fields = ("id", "salary_frequency", "created_at", "updated_at", "created_by", "created_by_name", "assigned_employee_count")

    def get_assigned_employee_count(self, obj):
        if hasattr(obj, "assigned_employee_count"):
            return obj.assigned_employee_count
        return obj.employees.filter(is_active=True, user__is_active=True).count()

    def validate_code(self, value):
        value = value.strip().upper()
        if not value or not value.replace("-", "").replace("_", "").isalnum():
            raise serializers.ValidationError("Use letters, numbers, hyphens or underscores for the group code.")
        return value

    def validate(self, attrs):
        request = self.context["request"]
        user = request.user
        org = attrs.get("organization", getattr(self.instance, "organization", None))
        branch = attrs.get("branch", getattr(self.instance, "branch", None))
        if user.has_global_scope:
            if org is None:
                raise serializers.ValidationError({"organization": "Select an organization for this payroll group."})
        else:
            if not user.organization_id or not user.organization.is_active:
                raise serializers.ValidationError({"organization": "An active organization is required."})
            if org is not None and org.pk != user.organization_id:
                raise serializers.ValidationError({"organization": "You can only manage payroll groups in your organization."})
            org = user.organization
            attrs["organization"] = org
        if branch and branch.organization_id != org.pk:
            raise serializers.ValidationError({"branch": "The selected branch must belong to the selected organization."})
        if branch and not user.has_global_scope and branch.pk not in user.scoped_branch_ids():
            raise serializers.ValidationError({"branch": "The selected branch is outside your permitted scope."})
        payroll_type = attrs.get("payroll_type", getattr(self.instance, "payroll_type", PayrollGroup.Type.MONTHLY_NO_COMPLIANCE))
        hourly = payroll_type == PayrollGroup.Type.HOURLY
        attrs["salary_frequency"] = PayrollGroup.SalaryFrequency.HOURLY if hourly else PayrollGroup.SalaryFrequency.MONTHLY
        if hourly:
            rate = attrs.get("hourly_rate", getattr(self.instance, "hourly_rate", None))
            if rate is None or rate <= 0:
                raise serializers.ValidationError({"hourly_rate": "Enter a positive hourly rate for hourly payroll."})
            attrs["pf_applicable"] = False
            attrs["esic_applicable"] = False
            attrs["pf_employee_rate"] = None
            attrs["pf_employer_rate"] = None
            attrs["esic_employee_rate"] = None
            attrs["esic_employer_rate"] = None
        elif payroll_type == PayrollGroup.Type.MONTHLY_NO_COMPLIANCE:
            attrs["hourly_rate"] = None
            attrs["overtime_enabled"] = False
            attrs["overtime_multiplier"] = None
            attrs["pf_applicable"] = False
            attrs["esic_applicable"] = False
            attrs["pf_employee_rate"] = None
            attrs["pf_employer_rate"] = None
            attrs["esic_employee_rate"] = None
            attrs["esic_employer_rate"] = None
        else:
            attrs["hourly_rate"] = None
            for key in ("pf_employee_rate", "pf_employer_rate", "esic_employee_rate", "esic_employer_rate"):
                rate = attrs.get(key, getattr(self.instance, key, None))
                if rate is not None and not (0 < rate <= 100):
                    raise serializers.ValidationError({key: "Enter a rate greater than 0 and no more than 100."})
        if payroll_type == PayrollGroup.Type.MONTHLY_COMPLIANCE:
            for enabled, fields, label in (
                (attrs.get("pf_applicable", getattr(self.instance, "pf_applicable", False)), ("pf_employee_rate", "pf_employer_rate"), "PF"),
                (attrs.get("esic_applicable", getattr(self.instance, "esic_applicable", False)), ("esic_employee_rate", "esic_employer_rate"), "ESIC"),
            ):
                if enabled and any(attrs.get(field, getattr(self.instance, field, None)) is None for field in fields):
                    raise serializers.ValidationError({fields[0]: f"Enter both employee and employer rates when {label} is configured."})
        overtime_enabled = attrs.get("overtime_enabled", getattr(self.instance, "overtime_enabled", False))
        overtime_multiplier = attrs.get("overtime_multiplier", getattr(self.instance, "overtime_multiplier", None))
        if overtime_enabled and (overtime_multiplier is None or overtime_multiplier <= 0):
            raise serializers.ValidationError({"overtime_multiplier": "Enter a positive overtime multiplier when overtime is enabled."})
        if self.instance and ("organization" in attrs or "branch" in attrs):
            next_org_id = attrs.get("organization", self.instance.organization)
            next_branch_id = attrs.get("branch", self.instance.branch)
            next_org_id = getattr(next_org_id, "pk", next_org_id)
            next_branch_id = getattr(next_branch_id, "pk", next_branch_id)
            if self.instance.employees.exists() and (next_org_id != self.instance.organization_id or next_branch_id != self.instance.branch_id):
                raise serializers.ValidationError({"branch": "Organization and branch scope cannot change while employees are assigned. Reassign employees first."})
        duplicate = PayrollGroup.objects.filter(organization=org, branch=branch)
        if self.instance:
            duplicate = duplicate.exclude(pk=self.instance.pk)
        name = attrs.get("name", getattr(self.instance, "name", None))
        code = attrs.get("code", getattr(self.instance, "code", None))
        if name and duplicate.filter(name__iexact=name.strip()).exists():
            raise serializers.ValidationError({"name": "A payroll group with this name already exists in this scope."})
        if code and duplicate.filter(code__iexact=code.strip()).exists():
            raise serializers.ValidationError({"code": "A payroll group with this code already exists in this scope."})
        if self.instance:
            next_type = attrs.get("payroll_type", self.instance.payroll_type)
            if next_type != self.instance.payroll_type:
                assigned = self.instance.employees.filter(payroll_group__isnull=False)
                hourly_employee = assigned.filter(salary_type=Employee.SalaryType.HOURLY).exists()
                monthly_employee = assigned.exclude(salary_type=Employee.SalaryType.HOURLY).exists()
                if (next_type == PayrollGroup.Type.HOURLY and monthly_employee) or (next_type != PayrollGroup.Type.HOURLY and hourly_employee):
                    raise serializers.ValidationError({"payroll_type": "Group type cannot change while assigned employees have an incompatible salary type."})
        return attrs

    def create(self, validated_data):
        request = self.context["request"]
        validated_data["created_by"] = request.user
        validated_data["updated_by"] = request.user
        return super().create(validated_data)

    def update(self, instance, validated_data):
        validated_data["updated_by"] = self.context["request"].user
        return super().update(instance, validated_data)


class PayrollEmployeeSerializer(serializers.ModelSerializer):
    employee_name = serializers.CharField(source="user.full_name", read_only=True)
    branch_name = serializers.CharField(source="branch.name", read_only=True, default=None)
    department_name = serializers.CharField(source="department.name", read_only=True, default=None)
    designation_name = serializers.CharField(source="designation.name", read_only=True, default=None)

    class Meta:
        model = Employee
        fields = ("id", "employee_code", "employee_name", "branch", "branch_name", "department_name", "designation_name", "salary_type", "is_active")


class PayrollAssignmentRequestSerializer(serializers.Serializer):
    employee_id = serializers.IntegerField(min_value=1)
    payroll_group_id = serializers.IntegerField(min_value=1)


class PayrollGroupAssignmentSerializer(serializers.ModelSerializer):
    employee_name = serializers.CharField(source="employee.user.full_name", read_only=True)
    employee_code = serializers.CharField(source="employee.employee_code", read_only=True)
    payroll_group_name = serializers.CharField(source="payroll_group.name", read_only=True)
    payroll_group_code = serializers.CharField(source="payroll_group.code", read_only=True)
    assigned_by_name = serializers.CharField(source="assigned_by.full_name", read_only=True, default=None)
    ended_by_name = serializers.CharField(source="ended_by.full_name", read_only=True, default=None)

    class Meta:
        model = PayrollGroupAssignment
        fields = ("id", "organization", "branch", "employee", "employee_name", "employee_code", "payroll_group", "payroll_group_name", "payroll_group_code", "assigned_at", "ended_at", "assigned_by", "assigned_by_name", "ended_by", "ended_by_name")
        read_only_fields = fields


class PayrollSettingsSerializer(serializers.ModelSerializer):
    rounding_precision = serializers.IntegerField(min_value=0, max_value=2)
    class Meta:
        model = PayrollSettings
        fields = ("payable_days_basis", "rounding_precision", "leave_type_mappings", "updated_at")
        read_only_fields = ("updated_at",)

    def validate_leave_type_mappings(self, value):
        if not isinstance(value, dict):
            raise serializers.ValidationError("Enter a mapping of leave type labels to PAID or UNPAID.")
        cleaned = {}
        for name, kind in value.items():
            if not isinstance(name, str) or not name.strip() or str(kind).upper() not in {"PAID", "UNPAID"}:
                raise serializers.ValidationError("Each leave type must map to PAID or UNPAID.")
            cleaned[name.strip()] = str(kind).upper()
        return cleaned


class PayrollRunCreateSerializer(serializers.Serializer):
    payroll_group_id = serializers.IntegerField(min_value=1)
    branch_id = serializers.IntegerField(min_value=1, required=False, allow_null=True)
    month = serializers.IntegerField(min_value=1, max_value=12, required=False)
    year = serializers.IntegerField(min_value=2000, max_value=9999, required=False)
    start_date = serializers.DateField(required=False)
    end_date = serializers.DateField(required=False)

    def validate(self, attrs):
        import calendar
        from datetime import date

        start, end = attrs.get("start_date"), attrs.get("end_date")
        if start or end:
            if not start or not end or end < start:
                raise serializers.ValidationError({"period": "Provide a start and end date in chronological order."})
            if start.year < 2000:
                raise serializers.ValidationError({"start_date": "Payroll dates must be in 2000 or later."})
            if ("month" in attrs and attrs["month"] != start.month) or ("year" in attrs and attrs["year"] != start.year):
                raise serializers.ValidationError({"period": "Month and year must match the start date."})
        else:
            if "month" not in attrs or "year" not in attrs:
                raise serializers.ValidationError({"period": "Provide start_date and end_date, or month and year."})
            start = date(attrs["year"], attrs["month"], 1)
            end = date(start.year, start.month, calendar.monthrange(start.year, start.month)[1])
        return {**attrs, "start_date": start, "end_date": end, "month": start.month, "year": start.year}


class PayrollRecordSerializer(serializers.ModelSerializer):
    balance_arrears = serializers.DecimalField(source="arrears", max_digits=14, decimal_places=2, read_only=True)
    earned_ctc = serializers.DecimalField(source="gross_earnings", max_digits=14, decimal_places=2, read_only=True)
    payment_method = serializers.SerializerMethodField()

    def get_payment_method(self, obj):
        employee = obj.employee
        return "Bank Transfer" if employee.bank_account_number and employee.bank_ifsc_code else None

    class Meta:
        model = PayrollRecord
        fields = ("id", "employee", "employee_code", "employee_name", "department", "designation", "attendance_breakdown", "earnings_breakdown", "deductions_breakdown", "warnings", "full_days", "half_days", "off_days", "paid_leave", "unpaid_leave", "paid_days", "unpaid_days", "eligible_hours", "daily_wage", "gross_wages", "earned_wages", "other_earnings", "overtime", "extras", "gross_earnings", "employee_pf", "employee_esic", "employer_pf", "employer_esic", "total_employee_compliance", "total_employer_compliance", "total_deductions", "loan_advance", "arrears", "balance_arrears", "round_off", "to_pay", "payment_method", "earned_ctc", "reviewed")
        read_only_fields = fields


class PayrollRunSerializer(serializers.ModelSerializer):
    attendance_stale = serializers.SerializerMethodField()

    def get_attendance_stale(self, obj):
        from .services import payroll_attendance_is_stale
        return payroll_attendance_is_stale(obj)

    payroll_group_name = serializers.CharField(source="payroll_group.name", read_only=True)
    branch_name = serializers.CharField(source="branch.name", read_only=True, default="All branches")

    class Meta:
        model = PayrollRun
        fields = ("id", "organization", "branch", "branch_name", "payroll_group", "payroll_group_name", "month", "year", "start_date", "end_date", "status", "config_snapshot", "total_employees", "total_gross_earnings", "total_deductions", "total_to_pay", "revision", "created_at", "calculated_at", "finalized_at", "attendance_stale")
        read_only_fields = fields


class PayrollAdjustmentSerializer(serializers.ModelSerializer):
    class Meta:
        model = PayrollAdjustment
        fields = ("id", "record", "kind", "component_name", "amount", "reason", "status", "created_at")
        read_only_fields = ("id", "status", "created_at")
