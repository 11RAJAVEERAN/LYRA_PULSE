from django.db import IntegrityError, transaction
from django.db.models import Count, Q
from django.shortcuts import get_object_or_404
from rest_framework import serializers, status
from rest_framework.exceptions import ValidationError
from rest_framework.pagination import PageNumberPagination
from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView

from apps.accounts.scope import scope_queryset
from apps.common.responses import success_response
from apps.employees.models import Employee
from .models import PayrollGroup, PayrollGroupAssignment
from .permissions import CanAddPayrollGroups, CanAssignPayrollGroups, CanChangePayrollGroups, CanViewPayrollGroups
from .serializers import PayrollAssignmentRequestSerializer, PayrollEmployeeSerializer, PayrollGroupAssignmentSerializer, PayrollGroupSerializer
from .services import assign_employee_to_group


class PayrollGroupPagination(PageNumberPagination):
    page_size = 15
    page_size_query_param = "page_size"
    max_page_size = 100


def scoped_groups(user):
    queryset = PayrollGroup.objects.select_related("organization", "branch", "created_by").annotate(
        assigned_employee_count=Count("employees", filter=Q(employees__is_active=True, employees__user__is_active=True), distinct=True),
    )
    if user.has_global_scope:
        return queryset
    if not user.organization_id or not user.has_active_company_access:
        return queryset.none()
    return queryset.filter(organization_id=user.organization_id).filter(
        Q(branch__isnull=True) | Q(branch_id__in=user.scoped_branch_ids())
    )


def _page_response(request, queryset, serializer_class, *, context=None):
    paginator = PayrollGroupPagination()
    page = paginator.paginate_queryset(queryset, request)
    data = serializer_class(page, many=True, context=context or {}).data
    return success_response({
        "results": data,
        "count": paginator.page.paginator.count,
        "page": paginator.page.number,
        "page_size": paginator.get_page_size(request),
    })


def _status_filter(queryset, request):
    value = request.query_params.get("status", "all").lower()
    if value == "active":
        return queryset.filter(is_active=True)
    if value == "inactive":
        return queryset.filter(is_active=False)
    if value != "all":
        raise ValidationError({"status": "Use active, inactive, or all."})
    return queryset


class PayrollGroupListCreateView(APIView):
    def get_permissions(self):
        permission = CanAddPayrollGroups if self.request.method == "POST" else CanViewPayrollGroups
        return [IsAuthenticated(), permission()]

    def get(self, request):
        queryset = scoped_groups(request.user)
        queryset = _status_filter(queryset, request)
        payroll_type = request.query_params.get("payroll_type")
        if payroll_type:
            queryset = queryset.filter(payroll_type=payroll_type)
        branch = request.query_params.get("branch")
        if branch:
            if not branch.isdecimal():
                raise ValidationError({"branch": "Select a valid branch."})
            queryset = queryset.filter(Q(branch_id=int(branch)) | Q(branch__isnull=True))
        search = request.query_params.get("search", "").strip()
        if search:
            queryset = queryset.filter(Q(name__icontains=search) | Q(code__icontains=search) | Q(description__icontains=search))
        return _page_response(request, queryset.order_by("name", "id"), PayrollGroupSerializer, context={"request": request})

    @transaction.atomic
    def post(self, request):
        serializer = PayrollGroupSerializer(data=request.data, context={"request": request})
        serializer.is_valid(raise_exception=True)
        try:
            group = serializer.save()
        except IntegrityError:
            raise ValidationError({"code": "A group with this name or code already exists in this organization and branch."}) from None
        return success_response(PayrollGroupSerializer(group, context={"request": request}).data, "Payroll group created.", status.HTTP_201_CREATED)


class PayrollGroupDetailView(APIView):
    def get_permissions(self):
        permission = CanChangePayrollGroups if self.request.method in {"PATCH", "PUT"} else CanViewPayrollGroups
        return [IsAuthenticated(), permission()]

    def get_object(self, request, pk):
        return get_object_or_404(scoped_groups(request.user), pk=pk)

    def get(self, request, pk):
        group = self.get_object(request, pk)
        return success_response(PayrollGroupSerializer(group, context={"request": request}).data)

    @transaction.atomic
    def patch(self, request, pk):
        group = self.get_object(request, pk)
        unknown = set(request.data) - {field.name for field in PayrollGroup._meta.fields} - {"organization", "branch"}
        if unknown:
            raise ValidationError({"detail": "Unsupported payroll group fields.", "fields": sorted(unknown)})
        serializer = PayrollGroupSerializer(group, data=request.data, partial=True, context={"request": request})
        serializer.is_valid(raise_exception=True)
        try:
            group = serializer.save()
        except IntegrityError:
            raise ValidationError({"code": "A group with this name or code already exists in this organization and branch."}) from None
        return success_response(PayrollGroupSerializer(group, context={"request": request}).data, "Payroll group updated.")


class PayrollGroupStatusView(APIView):
    permission_classes = [IsAuthenticated, CanChangePayrollGroups]

    def patch(self, request, pk):
        if set(request.data) != {"is_active"} or not isinstance(request.data.get("is_active"), bool):
            raise ValidationError({"is_active": "Send true to activate or false to deactivate the group."})
        group = get_object_or_404(scoped_groups(request.user), pk=pk)
        group.is_active = request.data["is_active"]
        group.updated_by = request.user
        group.save(update_fields=("is_active", "updated_by", "updated_at"))
        return success_response(PayrollGroupSerializer(group, context={"request": request}).data, "Payroll group status updated.")


class PayrollGroupEmployeesView(APIView):
    permission_classes = [IsAuthenticated, CanViewPayrollGroups]

    def get(self, request, pk):
        group = get_object_or_404(scoped_groups(request.user), pk=pk)
        employees = scope_queryset(Employee.objects.select_related("user", "branch", "department", "designation"), request.user, "branch")
        employees = employees.filter(payroll_group=group)
        if request.query_params.get("status") == "active":
            employees = employees.filter(is_active=True, user__is_active=True)
        elif request.query_params.get("status") == "inactive":
            employees = employees.filter(Q(is_active=False) | Q(user__is_active=False))
        search = request.query_params.get("search", "").strip()
        if search:
            employees = employees.filter(Q(employee_code__icontains=search) | Q(user__first_name__icontains=search) | Q(user__last_name__icontains=search))
        return _page_response(request, employees.order_by("employee_code"), PayrollEmployeeSerializer)


class PayrollAssignmentCreateView(APIView):
    permission_classes = [IsAuthenticated, CanAssignPayrollGroups]

    def post(self, request):
        payload = PayrollAssignmentRequestSerializer(data=request.data)
        payload.is_valid(raise_exception=True)
        employee = get_object_or_404(
            scope_queryset(Employee.objects.select_related("user", "branch__organization"), request.user, "branch"),
            pk=payload.validated_data["employee_id"],
        )
        group = get_object_or_404(scoped_groups(request.user).filter(is_active=True), pk=payload.validated_data["payroll_group_id"])
        assignment, changed = assign_employee_to_group(employee_id=employee.pk, payroll_group=group, actor=request.user)
        return success_response(PayrollGroupAssignmentSerializer(assignment).data, "Employee assigned to payroll group." if changed else "Employee is already assigned to this payroll group.", status.HTTP_201_CREATED if changed else status.HTTP_200_OK)


class EmployeePayrollAssignmentHistoryView(APIView):
    permission_classes = [IsAuthenticated, CanViewPayrollGroups]

    def get(self, request, employee_id):
        employee = get_object_or_404(scope_queryset(Employee.objects.all(), request.user, "branch"), pk=employee_id)
        queryset = PayrollGroupAssignment.objects.filter(employee=employee).select_related("payroll_group", "assigned_by", "ended_by", "organization", "branch")
        return _page_response(request, queryset, PayrollGroupAssignmentSerializer)
