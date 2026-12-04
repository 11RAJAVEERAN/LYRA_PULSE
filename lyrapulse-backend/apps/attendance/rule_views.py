from datetime import timedelta

from django.db import transaction
from django.db.models import Q
from django.utils import timezone
from rest_framework.exceptions import NotFound, PermissionDenied, ValidationError
from rest_framework.permissions import IsAuthenticated
from rest_framework import serializers
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.accounts.models import User
from apps.accounts.scope import scope_queryset
from apps.attendance.models import (
    Attendance, AttendanceAdjustment, CompOffCredit, HistoricalRecalculation,
    HistoricalRecalculationAudit, Holiday,
)
from apps.branches.models import Branch
from apps.common.responses import success_response
from apps.employees.models import Employee
from apps.organizations.models import Organization


class HolidayInputSerializer(serializers.Serializer):
    organization_id = serializers.IntegerField()
    branch_id = serializers.IntegerField(required=False, allow_null=True)
    holiday_date = serializers.DateField()
    name = serializers.CharField(max_length=120, trim_whitespace=True)
    kind = serializers.ChoiceField(choices=Holiday.Kind.choices, default=Holiday.Kind.PUBLIC)
    is_optional = serializers.BooleanField(required=False)
    work_allowed = serializers.BooleanField(required=False, default=True)
    overtime_eligible = serializers.BooleanField(required=False, default=False)
    comp_off_eligible = serializers.BooleanField(required=False, default=False)
    comp_off_expiry_days = serializers.IntegerField(required=False, min_value=1, max_value=365, default=90)


def _require(user, permission):
    if user.is_active and (user.role == User.Role.SUPERADMIN or user.has_perm(permission)):
        return
    raise PermissionDenied("You do not have permission to manage attendance rules.")


def _visible_holidays(user):
    queryset = Holiday.objects.select_related("organization", "branch", "created_by")
    if user.has_global_scope:
        return queryset
    return queryset.filter(organization_id=user.organization_id).filter(
        Q(branch__isnull=True) | Q(branch_id__in=user.scoped_branch_ids())
    )


def _holiday_payload(item):
    return {
        "id": item.pk, "organization_id": item.organization_id,
        "branch_id": item.branch_id, "branch_name": item.branch.name if item.branch_id else None,
        "holiday_date": item.holiday_date.isoformat(), "name": item.name,
        "kind": item.kind, "is_optional": item.is_optional, "work_allowed": item.work_allowed,
        "overtime_eligible": item.overtime_eligible, "comp_off_eligible": item.comp_off_eligible,
        "comp_off_expiry_days": item.comp_off_expiry_days,
    }


class HolidayCalendarView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        _require(request.user, "attendance.view_attendancepolicy")
        rows = list(_visible_holidays(request.user).order_by("holiday_date", "name"))
        return success_response({"count": len(rows), "results": [_holiday_payload(item) for item in rows]})

    @transaction.atomic
    def post(self, request):
        _require(request.user, "attendance.manage_attendancepolicy")
        serializer = HolidayInputSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        org_id, holiday_date = data["organization_id"], data["holiday_date"]
        organization = Organization.objects.filter(pk=org_id, is_active=True).first()
        if not organization or (not request.user.has_global_scope and organization.pk != request.user.organization_id):
            raise PermissionDenied("Organization is outside your access scope.")
        branch = None
        if data.get("branch_id") is not None:
            branch = Branch.objects.filter(pk=data["branch_id"], organization=organization).first()
            if not branch or (not request.user.has_global_scope and branch.pk not in request.user.scoped_branch_ids()):
                raise ValidationError({"branch_id": "Select a branch within the organization and your access scope."})
        name = data["name"]
        kind = data["kind"]
        try:
            item = Holiday.objects.create(
                organization=organization, branch=branch, holiday_date=holiday_date, name=name, kind=kind,
                is_optional=data.get("is_optional", kind == Holiday.Kind.OPTIONAL),
                work_allowed=data["work_allowed"], overtime_eligible=data["overtime_eligible"],
                comp_off_eligible=data["comp_off_eligible"], comp_off_expiry_days=data["comp_off_expiry_days"], created_by=request.user,
            )
        except Exception as exc:
            if "unique" in str(exc).lower() or "duplicate" in str(exc).lower():
                raise ValidationError({"name": "This holiday already exists for the selected calendar and date."}) from exc
            raise
        return success_response(_holiday_payload(item), "Holiday added.", status=201)


class HolidayCompOffView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request, holiday_id):
        _require(request.user, "attendance.view_attendancepolicy")
        holiday = _visible_holidays(request.user).filter(pk=holiday_id).first()
        if not holiday:
            raise NotFound("Holiday not found.")
        rows = CompOffCredit.objects.filter(holiday=holiday).select_related("employee", "reviewed_by").order_by("status", "employee__employee_code")
        today = timezone.localdate()
        expired_ids = list(rows.filter(status=CompOffCredit.Status.APPROVED, expires_on__lt=today).values_list("pk", flat=True))
        if expired_ids:
            CompOffCredit.objects.filter(pk__in=expired_ids).update(status=CompOffCredit.Status.EXPIRED)
        return success_response({"results": [{"id": row.pk, "employee_id": row.employee_id,
            "employee_code": row.employee.employee_code, "employee_name": row.employee.display_name or row.employee.employee_code,
            "worked_date": row.worked_date.isoformat(), "expires_on": row.expires_on.isoformat(), "status": row.status,
            "reviewed_by_id": row.reviewed_by_id} for row in rows]})

    @transaction.atomic
    def post(self, request, holiday_id):
        _require(request.user, "attendance.manage_attendancepolicy")
        holiday = _visible_holidays(request.user).filter(pk=holiday_id).first()
        if not holiday:
            raise NotFound("Holiday not found.")
        try:
            employee_id = int(request.data.get("employee_id"))
            worked_date = timezone.datetime.strptime(str(request.data.get("worked_date")), "%Y-%m-%d").date()
        except (TypeError, ValueError):
            raise ValidationError({"worked_date": "Provide an employee and valid worked date."}) from None
        employee = scope_queryset(Employee.objects.filter(pk=employee_id), request.user, "branch").select_related("branch").first()
        if not employee or (holiday.branch_id and employee.branch_id != holiday.branch_id) or worked_date != holiday.holiday_date or not holiday.comp_off_eligible:
            raise ValidationError({"employee_id": "Employee, holiday date, or Comp-Off eligibility is invalid."})
        if not Attendance.objects.filter(employee=employee, attendance_date=worked_date, check_out_at__isnull=False).exists():
            raise ValidationError({"worked_date": "A completed attendance session is required before requesting Comp-Off."})
        credit, created = CompOffCredit.objects.get_or_create(
            employee=employee, holiday=holiday, worked_date=worked_date,
            defaults={"expires_on": worked_date + timedelta(days=holiday.comp_off_expiry_days)},
        )
        return success_response({"id": credit.pk, "status": credit.status, "expires_on": credit.expires_on.isoformat(), "created": created}, "Comp-Off approval request recorded.", status=201 if created else 200)

    @transaction.atomic
    def patch(self, request, holiday_id):
        _require(request.user, "attendance.publish_attendancepolicy")
        _require(request.user, "attendance.manage_attendancepolicy")
        credit = CompOffCredit.objects.filter(pk=request.data.get("credit_id"), holiday_id=holiday_id).first()
        if not credit or credit.status != CompOffCredit.Status.PENDING:
            raise NotFound("Pending Comp-Off request not found.")
        new_status = request.data.get("status")
        if new_status not in (CompOffCredit.Status.APPROVED, CompOffCredit.Status.REJECTED):
            raise ValidationError({"status": "Choose APPROVED or REJECTED."})
        credit.status, credit.reviewed_by, credit.reviewed_at = new_status, request.user, timezone.now()
        credit.save(update_fields=("status", "reviewed_by", "reviewed_at"))
        return success_response({"id": credit.pk, "status": credit.status})


class HistoricalRecalculationPreviewView(APIView):
    permission_classes = [IsAuthenticated]

    @transaction.atomic
    def post(self, request):
        _require(request.user, "attendance.manage_attendancepolicy")
        try:
            org_id = int(request.data.get("organization_id"))
            start = timezone.datetime.strptime(str(request.data.get("start_date")), "%Y-%m-%d").date()
            end = timezone.datetime.strptime(str(request.data.get("end_date")), "%Y-%m-%d").date()
        except (TypeError, ValueError):
            raise ValidationError({"start_date": "Provide organization and dates in YYYY-MM-DD format."}) from None
        if end < start or (end - start).days > 30:
            raise ValidationError({"end_date": "Date range must be 1 to 31 days."})
        organization = Organization.objects.filter(pk=org_id, is_active=True).first()
        if not organization or (not request.user.has_global_scope and org_id != request.user.organization_id):
            raise PermissionDenied("Organization is outside your access scope.")
        reason = str(request.data.get("reason", "")).strip()
        if len(reason) < 10 or len(reason) > 500:
            raise ValidationError({"reason": "Enter a reason between 10 and 500 characters."})
        branch_id = request.data.get("branch_id") or None
        employee_id = request.data.get("employee_id") or None
        if not request.user.has_global_scope and not branch_id and not employee_id:
            raise ValidationError({"branch_id": "Select a branch or employee for a reviewable scoped recalculation."})
        if branch_id and not scope_queryset(Branch.objects.filter(pk=branch_id, organization=organization), request.user, "pk").exists():
            raise ValidationError({"branch_id": "Select a branch within your access scope."})
        employees = Employee.objects.filter(branch__organization=organization)
        if branch_id:
            employees = employees.filter(branch_id=branch_id)
        if employee_id:
            employees = employees.filter(pk=employee_id)
        employees = scope_queryset(employees, request.user, "branch").order_by("pk")
        selected = list(employees[:251])
        if employee_id and not selected:
            raise ValidationError({"employee_id": "Select an employee within your access scope and selected organization/branch."})
        if not selected:
            raise ValidationError({"branch_id": "The selected scope has no accessible employees."})
        record_branch_id = branch_id or (selected[0].branch_id if employee_id else None)
        if len(selected) > 250:
            raise ValidationError({"employee_id": "Preview is limited to 250 employees per request. Split the scope into smaller batches."})
        from apps.attendance.calculation_service import calculate_attendance_day
        snapshots = []
        for offset in range(0, len(selected), 50):
            batch = selected[offset:offset + 50]
            ids = [item.pk for item in batch]
            for employee in batch:
                for index in range((end - start).days + 1):
                    day = start + timedelta(days=index)
                    sessions = list(Attendance.objects.filter(employee=employee, attendance_date=day).order_by("check_in_at", "pk"))
                    adjustment = AttendanceAdjustment.objects.filter(employee=employee, attendance_date=day).values_list("code", flat=True).first()
                    proposed = calculate_attendance_day(employee, day, sessions, adjustment=adjustment)
                    snapshots.append({"employee_id": employee.pk, "employee_code": employee.employee_code,
                                      "date": day.isoformat(), "old_status": adjustment or "UNCLASSIFIED",
                                      "proposed_status": proposed.primary_status,
                                      "attendance": proposed.as_dict()})
        record = HistoricalRecalculation.objects.create(
            requested_by=request.user, organization=organization,
            branch_id=record_branch_id, employee_id=employee_id or None,
            start_date=start, end_date=end, reason=reason, preview=snapshots,
        )
        HistoricalRecalculationAudit.objects.create(recalculation=record, actor=request.user, action="PREVIEW_CREATED", details={"rows": len(snapshots)})
        return success_response({"id": record.pk, "status": record.status, "results": snapshots, "payroll_lock_integration": "UNAVAILABLE"}, "Preview created; attendance application is not enabled until payroll lock checks are integrated.", status=201)


class HistoricalRecalculationHistoryView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        _require(request.user, "attendance.view_attendancepolicy")
        rows = HistoricalRecalculation.objects.select_related("requested_by", "approved_by")
        if not request.user.has_global_scope:
            rows = rows.filter(organization_id=request.user.organization_id).filter(
                Q(branch_id__in=request.user.scoped_branch_ids())
                | Q(branch__isnull=True, requested_by=request.user)
            )
        return success_response({"results": [{"id": row.pk, "organization_id": row.organization_id,
            "branch_id": row.branch_id, "employee_id": row.employee_id, "start_date": row.start_date.isoformat(),
            "end_date": row.end_date.isoformat(), "reason": row.reason, "status": row.status,
            "row_count": len(row.preview), "created_at": row.created_at.isoformat(),
            "audit": list(row.audit_entries.values("action", "details", "changed_at", "actor_id"))}
            for row in rows[:100]]})


class HistoricalRecalculationApproveView(APIView):
    permission_classes = [IsAuthenticated]

    @transaction.atomic
    def post(self, request, recalculation_id):
        _require(request.user, "attendance.publish_attendancepolicy")
        record = HistoricalRecalculation.objects.filter(pk=recalculation_id).first()
        if not record or (not request.user.has_global_scope and (
            record.organization_id != request.user.organization_id
            or (record.branch_id and record.branch_id not in request.user.scoped_branch_ids())
            or (not record.branch_id and record.requested_by_id != request.user.pk)
        )):
            raise NotFound("Recalculation preview not found.")
        if record.requested_by_id == request.user.pk:
            raise PermissionDenied("A different authorized reviewer must approve the preview.")
        if record.status != HistoricalRecalculation.Status.PREVIEWED:
            raise ValidationError({"status": "Only a pending preview can be approved."})
        record.status = HistoricalRecalculation.Status.APPROVED
        record.approved_by, record.approved_at = request.user, timezone.now()
        record.save(update_fields=("status", "approved_by", "approved_at"))
        HistoricalRecalculationAudit.objects.create(recalculation=record, actor=request.user, action="APPROVED", details={})
        return success_response({"id": record.pk, "status": record.status})


class HistoricalRecalculationApplyView(APIView):
    permission_classes = [IsAuthenticated]

    @transaction.atomic
    def post(self, request, recalculation_id):
        _require(request.user, "attendance.publish_attendancepolicy")
        record = HistoricalRecalculation.objects.select_for_update().filter(pk=recalculation_id).first()
        if not record or (not request.user.has_global_scope and (
            record.organization_id != request.user.organization_id
            or (record.branch_id and record.branch_id not in request.user.scoped_branch_ids())
            or (not record.branch_id and record.requested_by_id != request.user.pk)
        )):
            raise NotFound("Recalculation preview not found.")
        record.status = HistoricalRecalculation.Status.BLOCKED
        record.save(update_fields=("status",))
        HistoricalRecalculationAudit.objects.create(recalculation=record, actor=request.user, action="APPLY_BLOCKED", details={"reason": "Payroll lock/finalization integration is not present."})
        return Response({"success": False, "message": "Historical attendance was not changed.",
                         "errors": {"payroll_lock": "Apply is blocked until the existing payroll system provides a lock-check integration."}}, status=409)
