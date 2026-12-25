"""Serializers for the Admin attendance APIs: query validation and read-only representations."""
from django.utils import timezone
from django.urls import reverse
from rest_framework import serializers

from apps.accounts.scope import scope_queryset
from apps.branches.models import Branch
from apps.departments.models import Department
from apps.designations.models import Designation
from apps.employees.models import Employee

from .admin_services import (
    MAX_RANGE_DAYS, ORDERING_CHOICES, STATUS_FILTER_VALUES, DEFAULT_EXPORT_ORDERING, DEFAULT_LIST_ORDERING,
    attendance_classification_label, attendance_first_last_punches,
    AttendanceFilters, format_duration, total_break_seconds, total_working_seconds, working_seconds,
)
from .models import Attendance

MAX_PAGE_SIZE = 100


# ----------------------------------------------------------------------------------------------------------------
# Query-string validation
# ----------------------------------------------------------------------------------------------------------------
class _StatusField(serializers.ChoiceField):
    """Case-insensitive; only present / absent are supported (late, early and overtime are NOT implemented)."""

    def to_internal_value(self, data):
        return super().to_internal_value(str(data).strip().lower())


class _BaseQuerySerializer(serializers.Serializer):
    date = serializers.DateField(required=False, help_text="Single day, YYYY-MM-DD. Defaults to today.")
    start_date = serializers.DateField(required=False, help_text="Range start, YYYY-MM-DD (use with end_date).")
    end_date = serializers.DateField(required=False, help_text="Range end, YYYY-MM-DD (use with start_date).")
    branch = serializers.IntegerField(required=False, min_value=1)
    department = serializers.IntegerField(required=False, min_value=1)
    designation = serializers.IntegerField(required=False, min_value=1)
    employee = serializers.CharField(required=False, allow_blank=True)
    search = serializers.CharField(required=False, allow_blank=True, max_length=100)

    # ---- ids must be inside the caller's own scope; out-of-scope and non-existent look identical (no leak) ----
    def _in_scope(self, model, value, branch_lookup, label):
        user = self.context["request"].user
        if not scope_queryset(model.objects.filter(pk=value), user, branch_lookup).exists():
            raise serializers.ValidationError(f"Invalid {label}.")
        return value

    def validate_branch(self, value):
        return self._in_scope(Branch, value, "id", "branch")

    def validate_department(self, value):
        return self._in_scope(Department, value, "branch", "department")

    def validate_designation(self, value):
        return self._in_scope(Designation, value, "department__branch", "designation")

    def validate_employee(self, value):
        if not value:
            return ()
        try:
            ids = tuple(dict.fromkeys(int(part) for part in value.split(",")))
        except ValueError:
            raise serializers.ValidationError("Provide comma-separated employee IDs.")
        if any(pk < 1 for pk in ids):
            raise serializers.ValidationError("Provide valid employee IDs.")
        user = self.context["request"].user
        found = set(scope_queryset(Employee.objects.filter(pk__in=ids), user, "branch").values_list("pk", flat=True))
        if found != set(ids):
            raise serializers.ValidationError("Invalid employee selection.")
        return ids

    # ---- date resolution ----
    def validate(self, attrs):
        today = timezone.localdate()
        single, start, end = attrs.pop("date", None), attrs.pop("start_date", None), attrs.pop("end_date", None)
        if single and (start or end):
            raise serializers.ValidationError({"date": "Use either date or start_date/end_date, not both."})
        if single:
            start = end = single
        elif start or end:
            if not (start and end):
                raise serializers.ValidationError({
                    "end_date" if start else "start_date": "start_date and end_date must be provided together.",
                })
        else:
            start = end = today
        if start > end:
            raise serializers.ValidationError({"end_date": "end_date must be on or after start_date."})
        if end > today:
            raise serializers.ValidationError({("date" if single else "end_date"): "The date cannot be in the future."})
        if (end - start).days + 1 > MAX_RANGE_DAYS:
            raise serializers.ValidationError({"end_date": f"The date range cannot exceed {MAX_RANGE_DAYS} days."})
        attrs["start_date"], attrs["end_date"] = start, end
        return attrs

    def filters(self, **extra):
        data = self.validated_data
        return AttendanceFilters(
            branch=data.get("branch"), department=data.get("department"), designation=data.get("designation"),
            employee_ids=data.get("employee", ()), search=data.get("search", "").strip(), **extra,
        )


class SummaryQuerySerializer(_BaseQuerySerializer):
    """status / ordering / pagination do not apply to the summary and are ignored."""


class ListQuerySerializer(_BaseQuerySerializer):
    status = _StatusField(
        choices=STATUS_FILTER_VALUES, required=False,
        error_messages={"invalid_choice": "Unsupported status. Use 'present' or 'absent'."},
    )
    ordering = serializers.ChoiceField(choices=ORDERING_CHOICES, required=False, default=DEFAULT_LIST_ORDERING)
    page = serializers.IntegerField(required=False, min_value=1)
    page_size = serializers.IntegerField(required=False, min_value=1, max_value=MAX_PAGE_SIZE)

    def filters(self):
        return super().filters(status=self.validated_data.get("status"), ordering=self.validated_data["ordering"])


class ExportQuerySerializer(ListQuerySerializer):
    ordering = serializers.ChoiceField(choices=ORDERING_CHOICES, required=False, default=DEFAULT_EXPORT_ORDERING)
    format = serializers.ChoiceField(choices=("csv", "xlsx", "pdf"), required=False, default="csv")


class DetailQuerySerializer(serializers.Serializer):
    date = serializers.DateField(required=False, help_text="YYYY-MM-DD. Defaults to today.")

    def validate_date(self, value):
        if value > timezone.localdate():
            raise serializers.ValidationError("The date cannot be in the future.")
        return value


# ----------------------------------------------------------------------------------------------------------------
# Presentation helpers (shared with the CSV export)
# ----------------------------------------------------------------------------------------------------------------
def employee_name(employee):
    """First + last name, else the display name, else the employee code. Never falls back to the phone number."""
    full = f"{employee.user.first_name} {employee.user.last_name}".strip()
    return full or employee.display_name or employee.employee_code


def media_url(request, field_file):
    """Absolute URL for an ImageField/FileField, or None when there is no file."""
    if not field_file:
        return None
    try:
        return request.build_absolute_uri(field_file.url)
    except ValueError:
        return None


def attendance_photo_url(request, attendance, kind):
    field_file = attendance.check_in_photo if kind == "check-in" else attendance.check_out_photo
    if not field_file:
        return None
    return request.build_absolute_uri(reverse(
        "attendance-photo",
        kwargs={"attendance_id": attendance.pk, "kind": kind},
    ))


_DATETIME = serializers.DateTimeField()


def _when(value):
    """ISO-8601 in the project time zone, exactly like the existing mobile attendance serializers."""
    return None if value is None else _DATETIME.to_representation(value)


def _brief(obj):
    return None if obj is None else {"id": obj.pk, "name": obj.name}


def _number(value):
    return None if value is None else float(value)


def _branch_location(branch):
    """Branch id/name plus its configured attendance coordinates (null when not configured). Display only."""
    if branch is None:
        return None
    return {**_brief(branch), "latitude": _number(branch.latitude), "longitude": _number(branch.longitude)}


def _display_punch_sessions(sessions):
    """Select the sessions containing the first check-in and last actual checkout."""
    first = min(sessions, key=lambda item: item.check_in_at, default=None)
    completed = (item for item in sessions if item.check_out_at is not None)
    last = max(completed, key=lambda item: item.check_out_at, default=None)
    return first, last


class _RowSerializer(serializers.Serializer):
    """Base for serializers whose instance is an `AttendanceRow`."""

    def _request(self):
        return self.context["request"]

    def _employee(self, row):
        employee = row.employee
        return {
            "id": employee.pk,
            "employee_code": employee.employee_code,
            "name": employee_name(employee),
            "profile_photo": media_url(self._request(), employee.profile_photo),
        }


class AdminAttendanceRowSerializer(_RowSerializer):
    """One table row of the Admin Attendance page."""

    def to_representation(self, row):
        attendance, seconds = row.attendance, total_working_seconds(row.sessions)
        break_seconds = total_break_seconds(row.sessions)
        first_punch, last_punch = attendance_first_last_punches(row.sessions)
        first, last = _display_punch_sessions(row.sessions or ([attendance] if attendance else []))
        return {
            "employee": self._employee(row),
            "branch": _brief(row.employee.branch),
            "department": _brief(row.employee.department),
            "designation": _brief(row.employee.designation),
            "attendance_date": row.attendance_date,
            "day": row.attendance_date.strftime("%A"),
            "status": row.status,
            "classification": getattr(row, "classification", None),
            "classification_display": attendance_classification_label(getattr(row, "classification", None)),
            "state": attendance.state.value if attendance else Attendance.State.NOT_CHECKED_IN.value,
            "has_check_in": attendance is not None,
            "has_check_out": last is not None,
            "check_in_at": _when(first.check_in_at) if first else None,
            "check_out_at": _when(last.check_out_at) if last else None,
            "working_seconds": seconds,
            "working_hours_display": format_duration(seconds),
            "first_punch_at": _when(first_punch),
            "last_punch_at": _when(last_punch),
            "total_break_seconds": break_seconds,
            "break_hours_display": format_duration(break_seconds),
            "check_in_location_verified": first.check_in_location_verified if first else None,
            "check_out_location_verified": last.check_out_location_verified if last else None,
            "session_count": len(row.sessions),
            "sessions": [{"id": item.pk, "check_in_at": _when(item.check_in_at), "check_out_at": _when(item.check_out_at), "source": item.source, "actions": [{"action": action.action, "method": action.method, "occurred_at": _when(action.occurred_at)} for action in item.actions.all()], "working_seconds": working_seconds(item)} for item in row.sessions],
        }


class AdminAttendanceDetailSerializer(_RowSerializer):
    """Everything the right-hand detail panel needs, taken straight from the stored attendance record."""

    def _check_in(self, attendance):
        if attendance is None:
            return None
        return {
            "time": _when(attendance.check_in_at),
            "latitude": _number(attendance.check_in_latitude),
            "longitude": _number(attendance.check_in_longitude),
            "accuracy_m": attendance.check_in_accuracy,
            "distance_from_branch_m": attendance.check_in_distance_meters,
            "location_verified": attendance.check_in_location_verified,
            "photo": attendance_photo_url(self._request(), attendance, "check-in"),
        }

    def _check_out(self, attendance):
        if attendance is None or attendance.check_out_at is None:
            return None
        return {
            "time": _when(attendance.check_out_at),
            "latitude": _number(attendance.check_out_latitude),
            "longitude": _number(attendance.check_out_longitude),
            "accuracy_m": attendance.check_out_accuracy,
            "distance_from_branch_m": attendance.check_out_distance_meters,
            "location_verified": attendance.check_out_location_verified,
            "photo": attendance_photo_url(self._request(), attendance, "check-out"),
        }

    def to_representation(self, row):
        sessions = row.sessions or ([row.attendance] if row.attendance else [])
        attendance, seconds = row.attendance, total_working_seconds(sessions)
        first, last = _display_punch_sessions(sessions)
        break_seconds = total_break_seconds(sessions)
        employee = row.employee
        return {
            "employee": {
                **self._employee(row),
                "branch": _brief(employee.branch),
                "department": _brief(employee.department),
                "designation": _brief(employee.designation),
            },
            "attendance_date": row.attendance_date,
            "status": row.status,
            "state": attendance.state.value if attendance else Attendance.State.NOT_CHECKED_IN.value,
            "attendance_branch": _branch_location(attendance.branch) if attendance else None,
            "check_in": self._check_in(first),
            "check_out": self._check_out(last),
            "working_seconds": seconds,
            "working_hours_display": format_duration(seconds),
            "break_seconds": break_seconds,
            "break_hours_display": format_duration(break_seconds),
            "sessions": [{
                "id": item.pk, "source": item.source,
                "check_in": self._check_in(item), "check_out": self._check_out(item),
                "actions": list(item.actions.values("action", "method", "actor_id", "occurred_at")),
                "working_seconds": working_seconds(item),
            } for item in row.sessions or ([row.attendance] if row.attendance else [])],
        }
