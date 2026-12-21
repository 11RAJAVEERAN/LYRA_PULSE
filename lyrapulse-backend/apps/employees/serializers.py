import re
from datetime import date

from rest_framework import serializers
from rest_framework.exceptions import PermissionDenied
from django.utils import timezone
from django.contrib.auth import get_user_model
from django.db import transaction

from apps.accounts.permissions import can_change_sensitive_employee_data, can_view_sensitive_employee_data
from apps.accounts.serializers import normalize_phone_number
from apps.branches.models import Branch
from apps.departments.models import Department
from apps.designations.models import Designation
from apps.fingerprints.models import EmployeeFingerprint, FingerprintEnrollment
from apps.payroll.models import PayrollGroup
from apps.payroll.services import assign_employee_to_group, unassign_employee_from_group
from .models import Employee, EmployeeDocument, EmployeeType

User = get_user_model()


class EmployeeSerializer(serializers.ModelSerializer):
    phone_number = serializers.CharField(source="user.phone_number", read_only=True)
    name = serializers.CharField(source="user.full_name", read_only=True)

    class Meta:
        model = Employee
        fields = ("id", "employee_code", "phone_number", "name", "branch", "department", "designation", "joining_date", "profile_photo", "date_of_birth", "gender", "emergency_contact", "address", "is_active", "biometric_attendance_enabled", "mobile_gps_attendance_enabled", "photo_attendance_enabled", "location_attendance_enabled", "auto_punch_out_enabled")


IFSC_PATTERN = re.compile(r"^[A-Z]{4}0[A-Z0-9]{6}$")
ACCOUNT_NUMBER_PATTERN = re.compile(r"^[A-Za-z0-9]{6,34}$")

# Salary and bank data are sensitive: only users with the *_employee_sensitive permissions (or SUPERADMIN) may
# read or write them; they are never part of the list response.
SENSITIVE_FIELDS = (
    "salary_type", "monthly_salary", "payroll_group",
    "bank_name", "bank_branch_name", "bank_account_number", "bank_account_number_masked", "bank_ifsc_code",
    "documents",
)
SENSITIVE_WRITE_FIELDS = (
    "salary_type", "monthly_salary", "payroll_group",
    "bank_name", "bank_branch_name", "bank_account_number", "bank_ifsc_code",
)


def mask_account_number(value):
    if not value:
        return ""
    return "X" * max(len(value) - 4, 0) + value[-4:]


class EmployeeDocumentSerializer(serializers.ModelSerializer):
    download_url = serializers.SerializerMethodField()

    class Meta:
        model = EmployeeDocument
        fields = ("id", "doc_type", "side", "original_name", "content_type", "size", "uploaded_at", "download_url")
        read_only_fields = fields

    def get_download_url(self, obj):
        return f"/api/v1/employees/{obj.employee_id}/documents/{obj.pk}/download/"


class EmployeeManagementSerializer(serializers.ModelSerializer):
    first_name = serializers.CharField(write_only=True, max_length=100)
    last_name = serializers.CharField(write_only=True, max_length=100, required=False, allow_blank=True)
    phone_number = serializers.CharField(max_length=20, write_only=True)
    email = serializers.EmailField(write_only=True, required=False, allow_blank=True)
    organization = serializers.SerializerMethodField()
    organization_name = serializers.SerializerMethodField()
    emergency_contact_number = serializers.CharField(source="emergency_contact", max_length=20, required=False, allow_blank=True)
    employee_type = serializers.PrimaryKeyRelatedField(queryset=EmployeeType.objects.all(), required=False, allow_null=True)
    payroll_group = serializers.PrimaryKeyRelatedField(queryset=PayrollGroup.objects.all(), required=False, allow_null=True)
    # Write-only; reads return only the masked value so the full account number is never sent back.
    bank_account_number = serializers.CharField(write_only=True, required=False, allow_blank=True, max_length=34)
    fingerprint_enrollment = serializers.SerializerMethodField()

    class Meta:
        model = Employee
        fields = ("id", "employee_code", "first_name", "last_name", "phone_number", "email",
                  "organization", "organization_name", "branch", "department", "designation", "joining_date", "relieving_date", "is_active",
                  # Basic details
                  "display_name", "employee_type", "door_lock_permission", "pf_number", "uan_number", "esic_number", "address",
                  # Personal information
                  "date_of_birth",
                  # Emergency contact
                  "emergency_contact_number", "emergency_contact_name", "emergency_contact_relation", "emergency_contact_address",
                  # Salary + bank (sensitive)
                  "salary_type", "monthly_salary", "payroll_group",
                  "bank_name", "bank_branch_name", "bank_account_number", "bank_ifsc_code",
                  "biometric_attendance_enabled", "mobile_gps_attendance_enabled", "photo_attendance_enabled",
                  "fingerprint_enrollment")
        read_only_fields = ("id",)

    def get_organization(self, obj):
        return obj.branch.organization_id if obj.branch_id else None

    def get_organization_name(self, obj):
        return obj.branch.organization.name if obj.branch_id and obj.branch.organization_id else None

    def get_fingerprint_enrollment(self, obj):
        mappings = getattr(obj, "_active_fingerprint_mappings", None)
        active_attempts = getattr(obj, "_active_fingerprint_enrollment_attempts", None)
        latest_attempts = getattr(obj, "_latest_fingerprint_enrollment_attempts", None)
        if mappings is None:
            mappings = list(EmployeeFingerprint.objects.filter(employee=obj, is_active=True).select_related("device"))
        if active_attempts is None:
            active_attempts = list(FingerprintEnrollment.objects.filter(
                employee=obj,
                status__in=FingerprintEnrollment.ACTIVE_STATUSES,
                expires_at__gt=timezone.now(),
            ).order_by("-created_at"))
        if latest_attempts is None:
            latest_attempts = list(FingerprintEnrollment.objects.filter(employee=obj).order_by("-created_at")[:1])

        latest_attempt = latest_attempts[0] if latest_attempts else None
        if active_attempts:
            state = "PENDING"
            latest_attempt = active_attempts[0]
        elif latest_attempt and latest_attempt.status == FingerprintEnrollment.Status.FAILED and len(mappings) < 2:
            state = "FAILED"
        elif mappings:
            state = "ENROLLED"
        elif latest_attempt and latest_attempt.status == FingerprintEnrollment.Status.FAILED:
            state = "FAILED"
        else:
            state = "NOT_ENROLLED"

        latest_mapping = max(mappings, key=lambda mapping: mapping.created_at, default=None)
        return {
            "status": state,
            "fingerprint_count": len(mappings),
            "last_enrolled": latest_mapping.created_at if latest_mapping else None,
            "device_id": latest_mapping.device.device_id if latest_mapping else None,
            "branch_name": obj.branch.name if obj.branch_id else None,
            "department_name": obj.department.name if obj.department_id else None,
            "enrollment_id": str(latest_attempt.id) if latest_attempt and state == "PENDING" else None,
            "failure_reason": latest_attempt.failure_reason if latest_attempt and state == "FAILED" else None,
        }

    def to_representation(self, instance):
        data = super().to_representation(instance)
        data.update({"first_name": instance.user.first_name, "last_name": instance.user.last_name,
                    "name": instance.user.full_name,
                    "phone_number": instance.user.phone_number, "email": instance.user.email})
        request = self.context.get("request")
        allowed = (not self.context.get("summary")) and can_view_sensitive_employee_data(getattr(request, "user", None))
        if allowed:
            data["bank_account_number_masked"] = mask_account_number(instance.bank_account_number)
            data["documents"] = EmployeeDocumentSerializer(instance.documents.all(), many=True).data
        else:
            for field in SENSITIVE_FIELDS:
                data.pop(field, None)
        user = getattr(request, "user", None)
        if not user or user.role not in (User.Role.SUPERADMIN, User.Role.ADMIN):
            for field in ("biometric_attendance_enabled", "mobile_gps_attendance_enabled", "photo_attendance_enabled"):
                data.pop(field, None)
        return data

    def validate(self, attrs):
        request = self.context.get("request")
        joining = attrs.get("joining_date", getattr(self.instance, "joining_date", None))
        relieving = attrs.get("relieving_date", getattr(self.instance, "relieving_date", None))
        if joining and relieving and relieving < joining:
            raise serializers.ValidationError({"relieving_date": "Relieving date must be on or after the joining date."})
        permission_fields = {"biometric_attendance_enabled", "mobile_gps_attendance_enabled", "photo_attendance_enabled"}
        if permission_fields.intersection(attrs):
            actor = getattr(request, "user", None)
            if actor is None or actor.role not in (User.Role.SUPERADMIN, User.Role.ADMIN):
                raise PermissionDenied("Only Super Admin and Admin users can change attendance permissions.")
        if any(field in attrs for field in SENSITIVE_WRITE_FIELDS) and not can_change_sensitive_employee_data(getattr(request, "user", None)):
            raise PermissionDenied("You do not have permission to change salary or bank details.")
        if "payroll_group" in attrs:
            actor = getattr(request, "user", None)
            if not actor or not (actor.role == User.Role.SUPERADMIN or actor.has_perm("payroll.assign_payrollgroup")):
                raise PermissionDenied("You do not have permission to assign payroll groups.")
        # Never trust client-supplied branch/department/designation ids: for scoped admins they must all
        # resolve to a branch the admin is allowed to manage (SUPERADMIN is unrestricted).
        request = self.context.get("request")
        user = getattr(request, "user", None)
        if user is None:
            return attrs
        allowed = None if user.has_global_scope else set(user.scoped_branch_ids())
        errors = {}
        branch = attrs.get("branch", getattr(self.instance, "branch", None))
        if not self.instance or "branch" in attrs:
            if branch is None:
                errors["branch"] = "Select a company-owned branch for this employee."
            elif (not branch.is_active or (branch.organization_id is not None and not branch.organization.is_active)):
                errors["branch"] = "Employees can only be assigned to an active branch in an active company."
        if allowed is not None and ("branch" in attrs or not self.instance):
            if branch is None or branch.pk not in allowed:
                errors["branch"] = "Select a branch you are allowed to manage."
        department = attrs.get("department")
        if allowed is not None and department is not None and department.branch_id not in allowed:
            errors["department"] = "This department belongs to a branch outside your scope."
        designation = attrs.get("designation")
        if allowed is not None and designation is not None and designation.department.branch_id not in allowed:
            errors["designation"] = "This designation belongs to a branch outside your scope."

        structure_fields = {"branch", "department", "designation"}
        if not self.instance or structure_fields.intersection(attrs):
            branch = attrs.get("branch", getattr(self.instance, "branch", None))
            department = attrs.get("department", getattr(self.instance, "department", None))
            designation = attrs.get("designation", getattr(self.instance, "designation", None))
            if department is not None and (branch is None or department.branch_id != branch.pk):
                errors["department"] = "The department must belong to the employee's branch."
            if designation is not None and department is None:
                errors["designation"] = "Select the department that owns this designation."
            elif designation is not None and designation.department_id != department.pk:
                errors["designation"] = "The designation must belong to the selected department."
            if designation is not None and branch is not None and designation.department.branch_id != branch.pk:
                errors["designation"] = "The designation must belong to the employee's branch."
        requested_group = attrs.get("payroll_group", getattr(self.instance, "payroll_group", None))
        if self.instance and "branch" in attrs and requested_group is not None:
            if requested_group.organization_id != branch.organization_id or (requested_group.branch_id and requested_group.branch_id != branch.pk):
                errors["payroll_group"] = "Reassign this employee to a group compatible with the new branch in the same change."
        if errors:
            raise serializers.ValidationError(errors)
        return attrs
    def validate_date_of_birth(self, value):
        if value and value >= date.today():
            raise serializers.ValidationError("Date of birth must be in the past.")
        return value

    def validate_emergency_contact_number(self, value):
        return normalize_phone_number(value) if value else ""

    def validate_bank_ifsc_code(self, value):
        value = (value or "").strip().upper()
        if value and not IFSC_PATTERN.match(value):
            raise serializers.ValidationError("Enter a valid 11-character IFSC code (e.g. SBIN0001234).")
        return value

    def validate_bank_account_number(self, value):
        value = re.sub(r"\s+", "", value or "")
        if value and not ACCOUNT_NUMBER_PATTERN.match(value):
            raise serializers.ValidationError("Enter a valid account number (6-34 letters or digits).")
        return value

    def _active_or_current(self, value, current):
        if value is not None and not value.is_active and value != current:
            raise serializers.ValidationError("This option is inactive.")
        return value

    def validate_employee_type(self, value):
        return self._active_or_current(value, getattr(self.instance, "employee_type", None))

    def validate_payroll_group(self, value):
        if value is None:
            return None
        request = self.context.get("request")
        user = getattr(request, "user", None)
        if not user or not (user.role == User.Role.SUPERADMIN or user.has_perm("payroll.assign_payrollgroup")):
            raise PermissionDenied("You do not have permission to assign payroll groups.")
        if not value.is_active:
            raise serializers.ValidationError("This payroll group is inactive.")
        if value.organization_id is None:
            raise serializers.ValidationError("Legacy unscoped groups cannot receive new assignments.")
        if not user.has_global_scope:
            if value.organization_id != user.organization_id:
                raise serializers.ValidationError("This payroll group is outside your organization.")
            if value.branch_id and value.branch_id not in user.scoped_branch_ids():
                raise serializers.ValidationError("This payroll group is outside your branch scope.")
        return value

    def validate_phone_number(self, value):
        phone = normalize_phone_number(value)
        users = User.objects.filter(phone_number=phone)
        if self.instance:
            users = users.exclude(pk=self.instance.user_id)
        if users.exists():
            raise serializers.ValidationError("A user with this phone number already exists.")
        return phone

    @transaction.atomic
    def create(self, validated_data):
        first_name = validated_data.pop("first_name")
        last_name = validated_data.pop("last_name", "")
        phone_number = validated_data.pop("phone_number")
        email = validated_data.pop("email", "")
        is_active = validated_data.get("is_active", True)
        user = User.objects.create_user(
            phone_number=phone_number, email=email, first_name=first_name,
            last_name=last_name, role=User.Role.EMPLOYEE, is_active=is_active,
        )
        payroll_group = validated_data.pop("payroll_group", None)
        employee = Employee.objects.create(user=user, **validated_data)
        if payroll_group:
            assign_employee_to_group(employee_id=employee.pk, payroll_group=payroll_group, actor=self.context["request"].user)
            employee.refresh_from_db(fields=("payroll_group",))
        changed = {field: getattr(employee, field) for field in ("biometric_attendance_enabled", "mobile_gps_attendance_enabled", "photo_attendance_enabled") if getattr(employee, field)}
        if changed:
            from .models import AttendancePermissionAudit
            AttendancePermissionAudit.objects.create(employee=employee, actor=self.context["request"].user,
                previous_values={field: False for field in changed}, new_values=changed)
        return employee

    @transaction.atomic
    def update(self, instance, validated_data):
        payroll_group_supplied = "payroll_group" in validated_data
        payroll_group = validated_data.pop("payroll_group", None)
        permission_fields = ("biometric_attendance_enabled", "mobile_gps_attendance_enabled", "photo_attendance_enabled")
        changed_permissions = {field: bool(validated_data[field]) for field in permission_fields if field in validated_data and getattr(instance, field) != validated_data[field]}
        previous_permissions = {field: getattr(instance, field) for field in changed_permissions}
        if validated_data.get("bank_account_number") == "":
            validated_data.pop("bank_account_number")  # blank on edit means "keep the stored value"
        user_fields = ("first_name", "last_name", "phone_number", "email")
        for field in user_fields:
            if field in validated_data:
                setattr(instance.user, field, validated_data.pop(field))
        if "is_active" in validated_data:
            instance.user.is_active = validated_data["is_active"]
            instance.user.save(update_fields=["first_name", "last_name", "phone_number", "email", "is_active", "updated_at"])
        elif any(field in self.initial_data for field in user_fields):
            instance.user.save(update_fields=["first_name", "last_name", "phone_number", "email", "updated_at"])
        instance = super().update(instance, validated_data)
        if payroll_group_supplied:
            if payroll_group is None:
                unassign_employee_from_group(employee_id=instance.pk, actor=self.context["request"].user)
            else:
                assign_employee_to_group(employee_id=instance.pk, payroll_group=payroll_group, actor=self.context["request"].user)
            instance.refresh_from_db(fields=("payroll_group",))
        if changed_permissions:
            from .models import AttendancePermissionAudit
            AttendancePermissionAudit.objects.create(
                employee=instance,
                actor=self.context["request"].user,
                previous_values=previous_permissions,
                new_values=changed_permissions,
            )
        return instance


class BranchOptionSerializer(serializers.ModelSerializer):
    class Meta:
        model = Branch
        fields = ("id", "name", "code", "is_active")
        read_only_fields = fields


class DepartmentOptionSerializer(serializers.ModelSerializer):
    class Meta:
        model = Department
        fields = ("id", "name", "branch", "is_active")
        read_only_fields = fields


class DesignationOptionSerializer(serializers.ModelSerializer):
    class Meta:
        model = Designation
        fields = ("id", "name", "department", "is_active")
        read_only_fields = fields


class EmployeeTypeOptionSerializer(serializers.ModelSerializer):
    class Meta:
        model = EmployeeType
        fields = ("id", "name", "is_active")
        read_only_fields = fields


class PayrollGroupOptionSerializer(serializers.ModelSerializer):
    class Meta:
        model = PayrollGroup
        fields = ("id", "name", "is_active")
        read_only_fields = fields

