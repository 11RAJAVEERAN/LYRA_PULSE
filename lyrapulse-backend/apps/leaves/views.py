from django.db import transaction
from django.db.models import Count, Q
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import status
from rest_framework.exceptions import PermissionDenied, ValidationError
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.accounts.permissions import CanChangeEmployees, CanViewEmployees, IsEmployee
from apps.accounts.scope import scope_queryset
from apps.common.responses import success_response
from apps.employees.models import Employee

from .models import LeaveRequest
from .serializers import DecisionSerializer, LeaveCreateSerializer, LeaveRequestSerializer


class MyLeavesView(APIView):
    permission_classes = [IsAuthenticated, IsEmployee]

    def get_employee(self, request):
        employee = Employee.objects.select_related("branch").filter(user=request.user, is_active=True).first()
        if not employee or not employee.branch_id:
            raise PermissionDenied("An active employee profile and branch are required.")
        return employee

    def get(self, request):
        leaves = LeaveRequest.objects.filter(employee=self.get_employee(request)).select_related("branch")
        return success_response(LeaveRequestSerializer(leaves, many=True).data)

    def post(self, request):
        employee = self.get_employee(request)
        with transaction.atomic():
            # Lock the employee row only. Joining the nullable branch relation while using FOR UPDATE
            # makes PostgreSQL reject the query (FOR UPDATE on the nullable side of an outer join).
            employee = Employee.objects.select_for_update().get(pk=employee.pk)
            serializer = LeaveCreateSerializer(data=request.data, context={"employee": employee})
            serializer.is_valid(raise_exception=True)
            leave = serializer.save(employee=employee, branch=employee.branch)
        return success_response(LeaveRequestSerializer(leave).data, "Leave request submitted.", status.HTTP_201_CREATED)


class WithdrawLeaveView(APIView):
    permission_classes = [IsAuthenticated, IsEmployee]

    def post(self, request, pk):
        employee = get_object_or_404(Employee, user=request.user, is_active=True)
        with transaction.atomic():
            leave = get_object_or_404(LeaveRequest.objects.select_for_update(), pk=pk, employee=employee)
            if leave.status not in (LeaveRequest.Status.PENDING, LeaveRequest.Status.APPROVED):
                raise ValidationError("Only pending or approved leave can be withdrawn.")
            leave.status = LeaveRequest.Status.WITHDRAWN
            leave.withdrawn_at = timezone.now()
            leave.save(update_fields=["status", "withdrawn_at"])
        return success_response(LeaveRequestSerializer(leave).data, "Leave withdrawn.")


class ApprovalListView(APIView):
    permission_classes = [IsAuthenticated, CanViewEmployees]

    def get(self, request):
        qs = LeaveRequest.objects.select_related("employee__user", "employee__department", "employee__designation", "branch", "reviewed_by")
        qs = scope_queryset(qs, request.user, "branch")
        applied_from, applied_to = request.query_params.get("applied_from"), request.query_params.get("applied_to")
        if applied_from:
            qs = qs.filter(applied_at__date__gte=applied_from)
        if applied_to:
            qs = qs.filter(applied_at__date__lte=applied_to)
        if request.query_params.get("leave_type"):
            qs = qs.filter(leave_type=request.query_params["leave_type"].upper())
        if request.query_params.get("branch"):
            qs = qs.filter(branch_id=request.query_params["branch"])
        search = request.query_params.get("search", "").strip()
        if search:
            qs = qs.filter(Q(employee__user__first_name__icontains=search) | Q(employee__user__last_name__icontains=search) | Q(employee__employee_code__icontains=search))
        counts = {row["status"]: row["count"] for row in qs.values("status").annotate(count=Count("id"))}
        leave_types = list(qs.order_by().values_list("leave_type", flat=True).distinct())
        status_filter = request.query_params.get("status", "PENDING").upper()
        if status_filter not in LeaveRequest.Status.values:
            raise ValidationError({"status": "Choose PENDING, APPROVED, REJECTED or WITHDRAWN."})
        qs = qs.filter(status=status_filter)
        try:
            page, page_size = max(1, int(request.query_params.get("page", 1))), min(100, max(1, int(request.query_params.get("page_size", 10))))
        except ValueError:
            raise ValidationError("page and page_size must be integers.")
        count = qs.count()
        rows = qs[(page - 1) * page_size:page * page_size]
        return success_response({"count": count, "page": page, "page_size": page_size, "results": LeaveRequestSerializer(rows, many=True).data,
                                "counts": {key: counts.get(key, 0) for key in LeaveRequest.Status.values},
                                "leave_types": leave_types})


class ApprovalDecisionView(APIView):
    permission_classes = [IsAuthenticated, CanChangeEmployees]
    decision = None

    def post(self, request, pk):
        serializer = DecisionSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        qs = scope_queryset(LeaveRequest.objects.select_for_update(), request.user, "branch")
        with transaction.atomic():
            leave = get_object_or_404(qs, pk=pk)
            if leave.status != LeaveRequest.Status.PENDING:
                raise ValidationError("This request has already been reviewed.")
            if self.decision == LeaveRequest.Status.APPROVED:
                # Serialize approval decisions for a single employee to prevent concurrent overlapping approvals.
                Employee.objects.select_for_update().get(pk=leave.employee_id)
                conflict = LeaveRequest.objects.filter(
                    employee_id=leave.employee_id,
                    status=LeaveRequest.Status.APPROVED,
                    start_date__lte=leave.end_date,
                    end_date__gte=leave.start_date,
                ).exclude(pk=leave.pk).exists()
                if conflict:
                    raise ValidationError("This leave overlaps another approved leave for this employee.")
            leave.status = self.decision
            leave.reviewed_by = request.user
            leave.reviewed_at = timezone.now()
            leave.review_note = serializer.validated_data.get("note", "")
            leave.save(update_fields=["status", "reviewed_by", "reviewed_at", "review_note"])
        return success_response(LeaveRequestSerializer(leave).data, f"Leave {leave.get_status_display().lower()}.")


class ApproveLeaveView(ApprovalDecisionView):
    decision = LeaveRequest.Status.APPROVED


class RejectLeaveView(ApprovalDecisionView):
    decision = LeaveRequest.Status.REJECTED
