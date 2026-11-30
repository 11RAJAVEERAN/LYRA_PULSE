from django.utils import timezone
from rest_framework import serializers

from .models import AttendanceEvent

MAX_LOG_RANGE_DAYS = 92


class AttendanceLogQuerySerializer(serializers.Serializer):
    employee_id = serializers.IntegerField(min_value=1)
    branch_id = serializers.IntegerField(required=False, allow_null=True, default=None, min_value=1)
    start_date = serializers.DateField()
    end_date = serializers.DateField()
    selected_date = serializers.DateField()

    def validate(self, attrs):
        start, end, selected = attrs["start_date"], attrs["end_date"], attrs["selected_date"]
        if start > end:
            raise serializers.ValidationError({"end_date": "End date must be on or after start date."})
        if end > timezone.localdate():
            raise serializers.ValidationError({"end_date": "Future attendance dates are not available."})
        if (end - start).days + 1 > MAX_LOG_RANGE_DAYS:
            raise serializers.ValidationError({"end_date": f"Attendance log ranges cannot exceed {MAX_LOG_RANGE_DAYS} days."})
        if not start <= selected <= end:
            raise serializers.ValidationError({"selected_date": "Selected date must be inside the requested range."})
        return attrs


class AttendancePunchSerializer(serializers.Serializer):
    employee_id = serializers.IntegerField(min_value=1)
    branch_id = serializers.IntegerField(min_value=1)
    attendance_date = serializers.DateField()
    action = serializers.ChoiceField(choices=AttendanceEvent.Action.choices)
    time = serializers.TimeField()
    reason = serializers.CharField(required=False, allow_blank=True, max_length=500)

    def validate_attendance_date(self, value):
        if value > timezone.localdate():
            raise serializers.ValidationError("Future attendance dates cannot be changed.")
        return value
