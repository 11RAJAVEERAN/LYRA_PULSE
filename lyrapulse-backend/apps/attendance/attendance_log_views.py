from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView

from apps.accounts.permissions import CanChangeEmployees, CanViewEmployees
from apps.common.responses import success_response

from .attendance_adjustment_service import add_attendance_punch, get_attendance_log, update_attendance_punch
from .attendance_log_serializers import AttendanceLogQuerySerializer, AttendancePunchSerializer


class AttendanceLogView(APIView):
    permission_classes = [IsAuthenticated, CanViewEmployees]

    def get(self, request):
        serializer = AttendanceLogQuerySerializer(data=request.query_params)
        serializer.is_valid(raise_exception=True)
        data = get_attendance_log(request.user, **serializer.validated_data)
        return success_response(data)


class AttendancePunchCreateView(APIView):
    permission_classes = [IsAuthenticated, CanChangeEmployees]

    def post(self, request):
        serializer = AttendancePunchSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        values = serializer.validated_data.copy()
        values["punch_time"] = values.pop("time")
        attendance = add_attendance_punch(request.user, **values)
        return success_response({"attendance_id": attendance.pk}, "Attendance punch added.")


class AttendancePunchUpdateView(APIView):
    permission_classes = [IsAuthenticated, CanChangeEmployees]

    def patch(self, request, attendance_id):
        serializer = AttendancePunchSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        values = serializer.validated_data.copy()
        values["punch_time"] = values.pop("time")
        attendance = update_attendance_punch(
            request.user, attendance_id=attendance_id, **values,
        )
        return success_response({"attendance_id": attendance.pk}, "Attendance punch updated.")
