from rest_framework import serializers

from .models import AttendancePolicy, AttendancePolicyBreak


class PolicyCreateSerializer(serializers.Serializer):
    organization_id = serializers.IntegerField(min_value=1)
    name = serializers.CharField(max_length=120, trim_whitespace=True)
    description = serializers.CharField(max_length=500, required=False, allow_blank=True)
    scope = serializers.ChoiceField(choices=AttendancePolicy.Scope.choices)
    target_id = serializers.IntegerField(min_value=1, required=False, allow_null=True)
    effective_from = serializers.DateField()
    effective_to = serializers.DateField(required=False, allow_null=True)

    def validate(self, attrs):
        end = attrs.get("effective_to")
        if end is not None and end < attrs["effective_from"]:
            raise serializers.ValidationError({"effective_to": "Effective To must be on or after Effective From."})
        return attrs


class PolicyMetadataSerializer(serializers.Serializer):
    name = serializers.CharField(max_length=120, required=False, trim_whitespace=True)
    description = serializers.CharField(max_length=500, required=False, allow_blank=True)


class PolicyVersionDatesSerializer(serializers.Serializer):
    expected_updated_at = serializers.DateTimeField(required=False, write_only=True)
    effective_from = serializers.DateField()
    effective_to = serializers.DateField(required=False, allow_null=True)
    automatic_classification_enabled = serializers.BooleanField(required=False)
    full_day_threshold_type = serializers.ChoiceField(choices=(("FIXED_HOURS", "Fixed hours"), ("PERCENTAGE", "Percentage")), required=False, allow_null=True)
    full_day_threshold_value = serializers.DecimalField(max_digits=7, decimal_places=2, required=False, allow_null=True, min_value=0)
    half_day_threshold_type = serializers.ChoiceField(choices=(("FIXED_HOURS", "Fixed hours"), ("PERCENTAGE", "Percentage")), required=False, allow_null=True)
    half_day_threshold_value = serializers.DecimalField(max_digits=7, decimal_places=2, required=False, allow_null=True, min_value=0)
    below_half_day_status = serializers.ChoiceField(choices=(("ABSENT", "Absent"), ("REVIEW", "Review")), required=False)
    minimum_working_minutes = serializers.IntegerField(required=False, allow_null=True, min_value=0)
    grace_period_enabled = serializers.BooleanField(required=False)
    grace_period_minutes = serializers.IntegerField(required=False, allow_null=True, min_value=0)
    late_calculation_method = serializers.ChoiceField(choices=(("SHIFT_START_TO_FIRST_CHECK_IN", "Shift start to first check-in"),), required=False)
    late_duration_display = serializers.ChoiceField(choices=(("MINUTES", "Minutes"), ("HOURS_MINUTES", "Hours and minutes")), required=False)

    def validate(self, attrs):
        start = attrs.get("effective_from", getattr(self.instance, "effective_from", None))
        end = attrs.get("effective_to", getattr(self.instance, "effective_to", None))
        if start is not None and end is not None and end < start:
            raise serializers.ValidationError({"effective_to": "Effective To must be on or after Effective From."})
        for prefix in ("full_day", "half_day"):
            kind = attrs.get(f"{prefix}_threshold_type", getattr(self.instance, f"{prefix}_threshold_type", None))
            value = attrs.get(f"{prefix}_threshold_value", getattr(self.instance, f"{prefix}_threshold_value", None))
            if (kind is None) != (value is None):
                raise serializers.ValidationError({f"{prefix}_threshold_value": "Threshold type and value must be configured together."})
            if kind == "PERCENTAGE" and value is not None and value > 100:
                raise serializers.ValidationError({f"{prefix}_threshold_value": "Percentage must be at most 100."})
        full = attrs.get("full_day_threshold_value", getattr(self.instance, "full_day_threshold_value", None))
        half = attrs.get("half_day_threshold_value", getattr(self.instance, "half_day_threshold_value", None))
        full_type = attrs.get("full_day_threshold_type", getattr(self.instance, "full_day_threshold_type", None))
        half_type = attrs.get("half_day_threshold_type", getattr(self.instance, "half_day_threshold_type", None))
        if full is not None and half is not None and full_type == half_type and half > full:
            raise serializers.ValidationError({"half_day_threshold_value": "Half-day threshold cannot exceed full-day threshold."})
        grace_enabled = attrs.get("grace_period_enabled", getattr(self.instance, "grace_period_enabled", False))
        grace_minutes = attrs.get("grace_period_minutes", getattr(self.instance, "grace_period_minutes", None))
        if grace_enabled and grace_minutes is None:
            raise serializers.ValidationError({"grace_period_minutes": "Configure a duration when grace period is enabled."})
        return attrs


class PolicyBreakSerializer(serializers.ModelSerializer):
    shift_id = serializers.IntegerField(required=False, allow_null=True)
    expected_updated_at = serializers.DateTimeField(required=False, write_only=True)

    class Meta:
        model = AttendancePolicyBreak
        fields = ("id", "name", "break_type", "start_time", "end_time", "shift_id", "is_active", "expected_updated_at")
        read_only_fields = ("id",)

    def validate(self, attrs):
        start = attrs.get("start_time", getattr(self.instance, "start_time", None))
        end = attrs.get("end_time", getattr(self.instance, "end_time", None))
        if start and end and start >= end:
            raise serializers.ValidationError({"end_time": "Break end must be after its start."})
        return attrs


class PolicyInitialVersionSerializer(serializers.Serializer):
    automatic_classification_enabled = serializers.BooleanField(required=False)
    full_day_threshold_type = serializers.ChoiceField(choices=(("FIXED_HOURS", "Fixed hours"), ("PERCENTAGE", "Percentage")), required=False, allow_null=True)
    full_day_threshold_value = serializers.DecimalField(max_digits=7, decimal_places=2, required=False, allow_null=True, min_value=0)
    half_day_threshold_type = serializers.ChoiceField(choices=(("FIXED_HOURS", "Fixed hours"), ("PERCENTAGE", "Percentage")), required=False, allow_null=True)
    half_day_threshold_value = serializers.DecimalField(max_digits=7, decimal_places=2, required=False, allow_null=True, min_value=0)
    below_half_day_status = serializers.ChoiceField(choices=(("ABSENT", "Absent"), ("REVIEW", "Review")), required=False)
    minimum_working_minutes = serializers.IntegerField(required=False, allow_null=True, min_value=0)
    grace_period_enabled = serializers.BooleanField(required=False)
    grace_period_minutes = serializers.IntegerField(required=False, allow_null=True, min_value=0)
    late_calculation_method = serializers.ChoiceField(choices=(("SHIFT_START_TO_FIRST_CHECK_IN", "Shift start to first check-in"),), required=False)
    late_duration_display = serializers.ChoiceField(choices=(("MINUTES", "Minutes"), ("HOURS_MINUTES", "Hours and minutes")), required=False)
    breaks = PolicyBreakSerializer(many=True, required=False)


class PolicyUnifiedCreateSerializer(PolicyCreateSerializer):
    initial_version = PolicyInitialVersionSerializer(required=False)
    publish = serializers.BooleanField(required=False, default=False, write_only=True)

    def validate(self, attrs):
        attrs = super().validate(attrs)
        initial = attrs.get("initial_version", {})
        rules = {key: value for key, value in initial.items() if key != "breaks"}
        version_data = PolicyVersionDatesSerializer(data={
            "effective_from": attrs["effective_from"],
            "effective_to": attrs.get("effective_to"),
            **rules,
        })
        version_data.is_valid(raise_exception=True)
        attrs["validated_initial_version"] = version_data.validated_data
        return attrs


class PolicyCloneSerializer(PolicyCreateSerializer):
    organization_id = serializers.IntegerField(min_value=1, required=False)
    source_version_id = serializers.IntegerField(min_value=1, required=False)


class PolicyResolveQuerySerializer(serializers.Serializer):
    work_date = serializers.DateField()
    employee_id = serializers.IntegerField(min_value=1, required=False)


def policy_payload(policy):
    versions = list(policy.versions.all())
    latest = max(versions, key=lambda item: item.version, default=None)
    if policy.scope == AttendancePolicy.Scope.ORGANIZATION:
        target_name = policy.organization.name
    elif policy.scope == AttendancePolicy.Scope.BRANCH:
        target_name = policy.branch.name
    elif policy.scope == AttendancePolicy.Scope.SHIFT:
        target_name = policy.shift.name
    else:
        target_name = f"{policy.employee.employee_code} · {policy.employee.display_name or policy.employee.user.full_name}"
    return {
        "id": policy.pk,
        "organization_id": policy.organization_id,
        "organization_name": policy.organization.name,
        "name": policy.name,
        "description": policy.description,
        "scope": policy.scope,
        "scope_display": policy.get_scope_display(),
        "target_id": policy.branch_id or policy.shift_id or policy.employee_id,
        "target_name": target_name,
        "status": policy.status,
        "archived_at": policy.archived_at,
        "cloned_from_id": policy.cloned_from_id,
        "latest_version": version_payload(latest) if latest else None,
        "version_count": len(versions),
        "created_at": policy.created_at,
        "updated_at": policy.updated_at,
    }


def version_payload(version):
    return {
        "id": version.pk,
        "version": version.version,
        "status": version.status,
        "effective_from": version.effective_from,
        "effective_to": version.effective_to,
        "cloned_from_id": version.cloned_from_id,
        "created_by": version.created_by.full_name,
        "created_at": version.created_at,
        "updated_at": version.updated_at,
        "published_by": version.published_by.full_name if version.published_by_id else None,
        "published_at": version.published_at,
        "automatic_classification_enabled": version.automatic_classification_enabled,
        "full_day_threshold_type": version.full_day_threshold_type,
        "full_day_threshold_value": version.full_day_threshold_value,
        "half_day_threshold_type": version.half_day_threshold_type,
        "half_day_threshold_value": version.half_day_threshold_value,
        "below_half_day_status": version.below_half_day_status,
        "minimum_working_minutes": version.minimum_working_minutes,
        "grace_period_enabled": version.grace_period_enabled,
        "grace_period_minutes": version.grace_period_minutes,
        "late_calculation_method": version.late_calculation_method,
        "late_duration_display": version.late_duration_display,
        "breaks": PolicyBreakSerializer(version.breaks.all(), many=True).data,
    }
