from rest_framework import serializers

from .models import LeaveRequest


class LeaveRequestSerializer(serializers.ModelSerializer):
    employee_name = serializers.CharField(source="employee.user.full_name", read_only=True)
    employee_code = serializers.CharField(source="employee.employee_code", read_only=True)
    branch_name = serializers.CharField(source="branch.name", read_only=True)
    department_name = serializers.CharField(source="employee.department.name", read_only=True, default="")
    designation_name = serializers.CharField(source="employee.designation.name", read_only=True, default="")

    class Meta:
        model = LeaveRequest
        fields = ("id", "employee_name", "employee_code", "branch_name", "department_name", "designation_name",
                  "leave_type", "start_date", "end_date", "duration", "total_days", "reason", "status",
                  "applied_at", "reviewed_at", "review_note")
        read_only_fields = fields


class LeaveCreateSerializer(serializers.ModelSerializer):
    class Meta:
        model = LeaveRequest
        fields = ("leave_type", "start_date", "end_date", "duration", "reason")

    def validate_leave_type(self, value):
        value = value.strip().upper()
        if not value:
            raise serializers.ValidationError("Leave type is required.")
        return value

    def validate_reason(self, value):
        value = value.strip()
        if not value:
            raise serializers.ValidationError("Reason is required.")
        return value

    def validate(self, attrs):
        start, end = attrs["start_date"], attrs["end_date"]
        if end < start:
            raise serializers.ValidationError({"end_date": "End date must be on or after start date."})
        if attrs["duration"] == "HALF_DAY" and end != start:
            raise serializers.ValidationError({"duration": "Half-day leave must cover exactly one date."})
        employee = self.context["employee"]
        overlaps_approved = LeaveRequest.objects.filter(
            employee=employee,
            status=LeaveRequest.Status.APPROVED,
            start_date__lte=end,
            end_date__gte=start,
        ).exists()
        if overlaps_approved:
            raise serializers.ValidationError({
                "start_date": "This date range includes a date that already has approved leave. Choose another date."
            })
        return attrs

    def create(self, validated_data):
        days = (validated_data["end_date"] - validated_data["start_date"]).days + 1
        validated_data["total_days"] = 0.5 if validated_data["duration"] == "HALF_DAY" else days
        return super().create(validated_data)


class DecisionSerializer(serializers.Serializer):
    note = serializers.CharField(required=False, allow_blank=True, max_length=2000)


class AdminLeaveMarkSerializer(serializers.Serializer):
    employee_id = serializers.IntegerField(min_value=1)
    leave_type = serializers.CharField(max_length=40)
    start_date = serializers.DateField()
    end_date = serializers.DateField()
    duration = serializers.ChoiceField(choices=("FULL_DAY", "HALF_DAY"))
    reason = serializers.CharField()

    def validate_leave_type(self, value):
        value = value.strip().upper()
        if not value:
            raise serializers.ValidationError("Leave type is required.")
        return value

    def validate_reason(self, value):
        value = value.strip()
        if not value:
            raise serializers.ValidationError("Reason is required.")
        return value

    def validate(self, attrs):
        if attrs["end_date"] < attrs["start_date"]:
            raise serializers.ValidationError(
                {"end_date": "End date must be on or after start date."}
            )
        if attrs["start_date"] != attrs["end_date"]:
            raise serializers.ValidationError(
                {"end_date": "Attendance Quick Actions can mark leave for one date only."}
            )
        return attrs
