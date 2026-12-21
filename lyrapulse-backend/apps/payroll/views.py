from datetime import date
from django.db import IntegrityError, transaction
from django.db.models import Count, Q
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import serializers, status
from rest_framework.exceptions import ValidationError
from rest_framework.pagination import PageNumberPagination
from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView

from apps.accounts.scope import scope_queryset
from apps.common.responses import success_response
from apps.employees.models import Employee
from .models import PayrollAdjustment, PayrollAudit, PayrollGroup, PayrollGroupAssignment, PayrollRecord, PayrollRun, PayrollSettings
from .permissions import CanAddPayrollGroups, CanAssignPayrollGroups, CanChangePayrollGroups, CanFinalizePayroll, CanProcessPayroll, CanReviewPayroll, CanViewPayrollGroups, CanViewPayrollRuns
from .serializers import PayrollAdjustmentSerializer, PayrollAssignmentRequestSerializer, PayrollEmployeeSerializer, PayrollGroupAssignmentSerializer, PayrollGroupSerializer, PayrollRecordSerializer, PayrollRunCreateSerializer, PayrollRunSerializer, PayrollSettingsSerializer
from .services import assign_employee_to_group, calculate_run, finalize_run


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


def scoped_runs(user):
    qs = PayrollRun.objects.select_related("organization", "branch", "payroll_group")
    if user.has_global_scope:
        return qs
    if not user.organization_id or not user.has_active_company_access:
        return qs.none()
    from apps.branches.models import Branch
    branch_ids = user.scoped_branch_ids()
    all_ids = set(Branch.objects.filter(organization_id=user.organization_id).values_list("pk", flat=True))
    scope = Q(branch_id__in=branch_ids)
    if all_ids.issubset(set(branch_ids)):
        scope |= Q(branch__isnull=True)
    return qs.filter(organization_id=user.organization_id).filter(scope)


class PayrollRunListCreateView(APIView):
    def get_permissions(self):
        return [IsAuthenticated(), (CanProcessPayroll if self.request.method == "POST" else CanViewPayrollRuns)()]

    def get(self, request):
        qs = scoped_runs(request.user)
        if "start_date" in request.query_params or "end_date" in request.query_params:
            try:
                start = date.fromisoformat(request.query_params.get("start_date", ""))
                end = date.fromisoformat(request.query_params.get("end_date", ""))
            except ValueError:
                raise ValidationError({"period": "Provide valid ISO start_date and end_date."}) from None
            if end < start:
                raise ValidationError({"end_date": "End date must be on or after start date."})
            qs = qs.filter(start_date=start, end_date=end)
        if request.query_params.get("month", "").isdecimal(): qs = qs.filter(month=int(request.query_params["month"]))
        if request.query_params.get("year", "").isdecimal(): qs = qs.filter(year=int(request.query_params["year"]))
        if request.query_params.get("status"): qs = qs.filter(status=request.query_params["status"].upper())
        if request.query_params.get("branch", "").isdecimal(): qs = qs.filter(Q(branch_id=int(request.query_params["branch"])) | Q(branch__isnull=True))
        return _page_response(request, qs, PayrollRunSerializer, context={"request": request})

    def post(self, request):
        payload = PayrollRunCreateSerializer(data=request.data); payload.is_valid(raise_exception=True)
        data = payload.validated_data
        group = get_object_or_404(scoped_groups(request.user).filter(is_active=True), pk=data["payroll_group_id"])
        org = group.organization
        branch_id = data.get("branch_id")
        if branch_id:
            branch = get_object_or_404(scope_queryset(__import__("apps.branches.models", fromlist=["Branch"]).Branch.objects.filter(organization=org), request.user, "id"), pk=branch_id)
            if group.branch_id and group.branch_id != branch.pk:
                raise ValidationError({"branch_id": "Branch must match the payroll group's assigned branch."})
        else:
            branch = group.branch
        if branch is None and not request.user.has_global_scope:
            from apps.branches.models import Branch
            all_ids = set(Branch.objects.filter(organization=org).values_list("pk", flat=True))
            if not all_ids.issubset(set(request.user.scoped_branch_ids())):
                raise ValidationError({"branch_id": "Select a branch within your access scope."})
        month, year = data["month"], data["year"]
        start, end = data["start_date"], data["end_date"]
        if PayrollRun.objects.filter(organization=org, branch=branch, payroll_group=group, start_date=start, end_date=end).exists():
            raise ValidationError({"period": "A payroll run already exists for this group and scope."})
        try:
            with transaction.atomic():
                run = PayrollRun.objects.create(organization=org, branch=branch, payroll_group=group, month=month, year=year,
                    start_date=start, end_date=end, created_by=request.user)
        except IntegrityError:
            raise ValidationError({"period": "A payroll run already exists for this group and scope."}) from None
        PayrollAudit.objects.create(run=run, actor=request.user, action="CREATED", details={"start_date": str(start), "end_date": str(end)})
        return success_response(PayrollRunSerializer(run).data, "Payroll run created.", status.HTTP_201_CREATED)


class PayrollEligibleEmployeesView(APIView):
    permission_classes = [IsAuthenticated, CanViewPayrollRuns]
    def get(self, request):
        group = get_object_or_404(scoped_groups(request.user), pk=request.query_params.get("payroll_group_id"))
        try:
            start = date.fromisoformat(request.query_params.get("start_date", ""))
            end = date.fromisoformat(request.query_params.get("end_date", ""))
        except ValueError:
            raise ValidationError({"period": "Provide valid ISO start_date and end_date."}) from None
        if end < start:
            raise ValidationError({"end_date": "End date must be on or after start date."})
        assignments = PayrollGroupAssignment.objects.filter(payroll_group=group, assigned_at__date__lte=end).filter(Q(ended_at__isnull=True) | Q(ended_at__date__gte=start))
        employees = scope_queryset(Employee.objects.select_related("user", "branch", "department", "designation"), request.user, "branch")
        employees = employees.filter(
            Q(pk__in=assignments.values_list("employee_id", flat=True).distinct()) | Q(payroll_group=group),
        ).filter(Q(is_active=True, user__is_active=True) | Q(relieving_date__gte=start)).filter(
            Q(joining_date__isnull=True) | Q(joining_date__lte=end)
        ).filter(Q(relieving_date__isnull=True) | Q(relieving_date__gte=start))
        branch_id = request.query_params.get("branch_id")
        if branch_id:
            employees = employees.filter(branch_id=branch_id)
        return _page_response(request, employees.order_by("employee_code"), PayrollEmployeeSerializer)


class PayrollRunDetailView(APIView):
    permission_classes = [IsAuthenticated, CanViewPayrollRuns]
    def get(self, request, pk):
        run = get_object_or_404(scoped_runs(request.user), pk=pk)
        data = PayrollRunSerializer(run).data
        data["records"] = PayrollRecordSerializer(run.records.select_related("employee").all(), many=True).data
        return success_response(data)


class PayrollRunCalculateView(APIView):
    permission_classes = [IsAuthenticated, CanProcessPayroll]
    def post(self, request, pk):
        run = get_object_or_404(scoped_runs(request.user), pk=pk)
        result = calculate_run(run_id=run.pk, actor=request.user)
        return success_response(PayrollRunSerializer(result).data, "Payroll calculated.")


class PayrollRunReviewView(APIView):
    permission_classes = [IsAuthenticated, CanReviewPayroll]
    def post(self, request, pk):
        run = get_object_or_404(scoped_runs(request.user), pk=pk)
        if run.status != PayrollRun.Status.CALCULATED:
            raise ValidationError({"status": "Only a calculated run can be submitted for review."})
        run.status = PayrollRun.Status.UNDER_REVIEW; run.save(update_fields=("status", "updated_at"))
        PayrollAudit.objects.create(run=run, actor=request.user, action="UNDER_REVIEW")
        return success_response(PayrollRunSerializer(run).data, "Payroll submitted for review.")


class PayrollRecordReviewView(APIView):
    permission_classes = [IsAuthenticated, CanReviewPayroll]
    def patch(self, request, pk):
        record = get_object_or_404(PayrollRecord.objects.select_related("run"), pk=pk, run__in=scoped_runs(request.user))
        if record.run.status != PayrollRun.Status.UNDER_REVIEW:
            raise ValidationError({"status": "Records can only be reviewed while the run is under review."})
        if request.data != {"reviewed": True}:
            raise ValidationError({"reviewed": "Send reviewed=true to mark this record reviewed."})
        record.reviewed = True; record.save(update_fields=("reviewed",))
        PayrollAudit.objects.create(run=record.run, actor=request.user, action="RECORD_REVIEWED", details={"employee_code": record.employee_code})
        return success_response(PayrollRecordSerializer(record).data, "Payroll record reviewed.")


class PayrollFinalizeView(APIView):
    permission_classes = [IsAuthenticated, CanFinalizePayroll]
    def post(self, request, pk):
        run = get_object_or_404(scoped_runs(request.user), pk=pk)
        return success_response(PayrollRunSerializer(finalize_run(run_id=run.pk, actor=request.user)).data, "Payroll finalized.")


class PayrollRegisterView(APIView):
    permission_classes = [IsAuthenticated, CanViewPayrollRuns]
    def get(self, request, pk):
        run = get_object_or_404(scoped_runs(request.user), pk=pk)
        records = run.records.all()
        search = request.query_params.get("search", "").strip()
        if search: records = records.filter(Q(employee_code__icontains=search) | Q(employee_name__icontains=search))
        return _page_response(request, records, PayrollRecordSerializer)


class PayrollSummaryView(APIView):
    permission_classes = [IsAuthenticated, CanViewPayrollRuns]
    def get(self, request, pk):
        run = get_object_or_404(scoped_runs(request.user), pk=pk)
        return success_response({"run_id": run.pk, "status": run.status, "employee_count": run.total_employees,
            "gross_earnings": run.total_gross_earnings, "deductions": run.total_deductions,
            "to_pay": run.total_to_pay, "pending_review": run.records.filter(reviewed=False).count(),
            "warning_count": sum(len(row.warnings or []) for row in run.records.only("warnings"))})


class PayrollAdjustmentListCreateView(APIView):
    permission_classes = [IsAuthenticated, CanReviewPayroll]
    def get(self, request, record_id):
        record = get_object_or_404(PayrollRecord.objects.select_related("run"), pk=record_id, run__in=scoped_runs(request.user))
        return success_response(PayrollAdjustmentSerializer(record.adjustments.all(), many=True).data)
    def post(self, request, record_id):
        record = get_object_or_404(PayrollRecord.objects.select_related("run"), pk=record_id, run__in=scoped_runs(request.user))
        if record.run.status != PayrollRun.Status.UNDER_REVIEW:
            raise ValidationError({"status": "Adjustments are allowed only during review, before finalization."})
        serializer = PayrollAdjustmentSerializer(data={**request.data, "record": record.pk}); serializer.is_valid(raise_exception=True)
        item = serializer.save(record=record, created_by=request.user)
        PayrollAudit.objects.create(run=record.run, actor=request.user, action="ADJUSTMENT_CREATED", details={"employee_code": record.employee_code, "kind": item.kind})
        return success_response(PayrollAdjustmentSerializer(item).data, "Adjustment added for approval.", status.HTTP_201_CREATED)


class PayrollAdjustmentReviewView(APIView):
    permission_classes = [IsAuthenticated, CanReviewPayroll]
    def patch(self, request, pk):
        item = get_object_or_404(PayrollAdjustment.objects.select_related("record__run"), pk=pk, record__run__in=scoped_runs(request.user))
        if item.record.run.status != PayrollRun.Status.UNDER_REVIEW or item.status != PayrollAdjustment.Status.PENDING:
            raise ValidationError({"status": "Only pending adjustments on a run under review can be approved/rejected."})
        decision = request.data.get("status")
        if decision not in (PayrollAdjustment.Status.APPROVED, PayrollAdjustment.Status.REJECTED) or set(request.data) != {"status"}:
            raise ValidationError({"status": "Send status=APPROVED or REJECTED."})
        item.status = decision; item.reviewed_by = request.user; item.reviewed_at = timezone.now(); item.save(update_fields=("status", "reviewed_by", "reviewed_at"))
        PayrollAudit.objects.create(run=item.record.run, actor=request.user, action="ADJUSTMENT_" + decision, details={"adjustment_id": item.pk})
        return success_response(PayrollAdjustmentSerializer(item).data)


class PayrollSettingsView(APIView):
    permission_classes = [IsAuthenticated, CanChangePayrollGroups]
    def _organization(self, user):
        if not user.has_global_scope and (not user.organization_id or not user.has_active_company_access):
            raise ValidationError({"organization": "An active organization is required."})
        if user.has_global_scope:
            org_id = self.request.query_params.get("organization") or self.request.data.get("organization")
            if not org_id: raise ValidationError({"organization": "Select an organization."})
            return get_object_or_404(__import__("apps.organizations.models", fromlist=["Organization"]).Organization, pk=org_id)
        return user.organization
    def get(self, request):
        obj, _ = PayrollSettings.objects.get_or_create(organization=self._organization(request.user))
        return success_response(PayrollSettingsSerializer(obj).data)
    def patch(self, request):
        obj, _ = PayrollSettings.objects.get_or_create(organization=self._organization(request.user))
        serializer = PayrollSettingsSerializer(obj, data=request.data, partial=True); serializer.is_valid(raise_exception=True)
        obj = serializer.save(updated_by=request.user)
        return success_response(PayrollSettingsSerializer(obj).data, "Payroll settings saved.")
