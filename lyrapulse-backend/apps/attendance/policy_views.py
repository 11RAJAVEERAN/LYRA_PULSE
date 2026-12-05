from django.db import IntegrityError, transaction
from django.utils import timezone
from decimal import Decimal
from datetime import timedelta
from rest_framework.exceptions import APIException, NotFound, PermissionDenied, ValidationError
from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView

from apps.accounts.models import User
from apps.branches.models import Branch
from apps.common.responses import success_response
from apps.employees.models import Employee
from apps.organizations.models import Organization
from apps.shifts.models import Shift

from .models import AttendancePolicy, AttendancePolicyAudit, AttendancePolicyBreak, AttendancePolicyVersion
from .policy_serializers import (
    PolicyCloneSerializer, PolicyUnifiedCreateSerializer, PolicyMetadataSerializer,
    PolicyResolveQuerySerializer, PolicyVersionDatesSerializer, PolicyBreakSerializer, policy_payload, version_payload,
)
from .policy_services import (
    accessible_organization, audit, ensure_policy_write_scope, publish_version, resolve_policy_for_date,
    validate_scope_target, visible_policies, visible_policy,
)


def _require(user, permission):
    if user.is_active and (user.role == User.Role.SUPERADMIN or user.has_perm(permission)):
        return
    raise PermissionDenied("You do not have permission to manage attendance policies.")


def _audit_value(value):
    if hasattr(value, "isoformat"):
        return value.isoformat()
    if isinstance(value, Decimal):
        return str(value)
    return value


def _save_draft_revision(version, expected_updated_at, updates=None):
    changed_at = timezone.now()
    if changed_at <= expected_updated_at:
        changed_at = expected_updated_at + timedelta(microseconds=1)
    changed = AttendancePolicyVersion.objects.filter(
        pk=version.pk, status=AttendancePolicyVersion.Status.DRAFT, updated_at=expected_updated_at,
    ).update(**(updates or {}), updated_at=changed_at)
    if changed != 1:
        conflict = APIException("This draft changed after it was opened. Reload it and reapply your changes.")
        conflict.status_code = 409
        raise conflict
    version.refresh_from_db()


def _scope_options(user, organization):
    branches = Branch.objects.filter(organization=organization, is_active=True)
    if not user.has_global_scope:
        branches = branches.filter(pk__in=user.scoped_branch_ids())
    branch_rows = list(branches.order_by("name").values("id", "name"))
    branch_ids = [row["id"] for row in branch_rows]
    shift_rows = list(Shift.objects.filter(branch_id__in=branch_ids, is_active=True)
                      .select_related("branch").order_by("name").values("id", "name", "branch_id", "branch__name"))
    employee_rows = list(Employee.objects.filter(branch_id__in=branch_ids, is_active=True, user__is_active=True)
                         .select_related("user").order_by("employee_code")
                         .values("id", "employee_code", "display_name", "user__first_name", "user__last_name"))
    for row in employee_rows:
        row["name"] = (f"{row.pop('user__first_name')} {row.pop('user__last_name')}".strip()
                       or row.pop("display_name") or row["employee_code"])
    return {"branches": branch_rows, "shifts": shift_rows, "employees": employee_rows}


class AttendancePolicyOptionsView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        _require(request.user, "attendance.manage_attendancepolicy")
        if request.user.has_global_scope:
            organizations = Organization.objects.filter(is_active=True).order_by("name")
        else:
            organizations = Organization.objects.filter(pk=request.user.organization_id, is_active=True)
        organization_id = request.query_params.get("organization_id")
        if organization_id:
            organization = accessible_organization(request.user, organization_id)
            if not organizations.filter(pk=organization.pk).exists():
                raise PermissionDenied("Organization is outside your access scope.")
            org_rows = [{"id": organization.pk, "name": organization.name}]
            options = _scope_options(request.user, organization)
        else:
            org_rows = list(organizations.values("id", "name"))
            options = {"branches": [], "shifts": [], "employees": []}
        return success_response({"organizations": org_rows, **options})


class AttendancePolicyListCreateView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        _require(request.user, "attendance.view_attendancepolicy")
        rows = [policy_payload(policy) for policy in visible_policies(request.user)]
        return success_response({"count": len(rows), "results": rows})

    @transaction.atomic
    def post(self, request):
        _require(request.user, "attendance.manage_attendancepolicy")
        _require(request.user, "attendance.assign_attendancepolicy")
        serializer = PolicyUnifiedCreateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        publish = data.get("publish", False)
        if publish:
            _require(request.user, "attendance.publish_attendancepolicy")
        initial_version = data.get("initial_version", {})
        version_values = data.pop("validated_initial_version")
        organization = accessible_organization(request.user, data["organization_id"])
        branch, shift, employee = validate_scope_target(
            request.user, organization, data["scope"], data.get("target_id"),
        )
        if AttendancePolicy.objects.filter(organization=organization, name__iexact=data["name"]).exists():
            raise ValidationError({"name": "A policy with this name already exists in the organization."})
        try:
            policy = AttendancePolicy.objects.create(
                organization=organization, name=data["name"], description=data.get("description", ""),
                scope=data["scope"], branch=branch, shift=shift, employee=employee,
                created_by=request.user,
            )
            version = AttendancePolicyVersion.objects.create(
                policy=policy, version=1, effective_from=data["effective_from"],
                effective_to=data.get("effective_to"), created_by=request.user,
                **{key: value for key, value in version_values.items()
                   if key not in ("effective_from", "effective_to", "expected_updated_at")},
            )
            created_breaks = []
            for break_data in initial_version.get("breaks", []):
                break_values = dict(break_data)
                shift_id = break_values.pop("shift_id", None)
                break_values.pop("expected_updated_at", None)
                break_shift = Shift.objects.select_related("branch").filter(pk=shift_id).first() if shift_id else None
                if shift_id and (break_shift is None or break_shift.branch.organization_id != organization.pk):
                    raise ValidationError({"initial_version": {"breaks": "Select a shift in the policy organization."}})
                if break_shift and not request.user.has_global_scope and break_shift.branch_id not in request.user.scoped_branch_ids():
                    raise ValidationError({"initial_version": {"breaks": "Selected shift is outside your branch access."}})
                if break_shift and policy.scope == AttendancePolicy.Scope.BRANCH and break_shift.branch_id != policy.branch_id:
                    raise ValidationError({"initial_version": {"breaks": "Selected shift must belong to the policy branch."}})
                if break_shift and policy.scope == AttendancePolicy.Scope.SHIFT and policy.shift_id != break_shift.pk:
                    raise ValidationError({"initial_version": {"breaks": "Break shift must match the policy shift."}})
                if break_shift and policy.scope == AttendancePolicy.Scope.EMPLOYEE and break_shift.branch_id != policy.employee.branch_id:
                    raise ValidationError({"initial_version": {"breaks": "Selected shift must belong to the employee's branch."}})
                active = break_values.get("is_active", True)
                if active and any(
                    item["is_active"] and item["shift"] == break_shift
                    and break_values["start_time"] < item["end_time"]
                    and break_values["end_time"] > item["start_time"]
                    for item in created_breaks
                ):
                    raise ValidationError({"initial_version": {"breaks": "Scheduled breaks for the same shift cannot overlap."}})
                item = AttendancePolicyBreak.objects.create(
                    version=version, shift=break_shift, **break_values,
                )
                created_breaks.append({
                    "shift": break_shift, "start_time": item.start_time,
                    "end_time": item.end_time, "is_active": item.is_active,
                })
        except IntegrityError as exc:
            raise ValidationError({"name": "A policy with this name already exists in the organization."}) from exc
        audit(policy, request.user, "CREATED", version=version, after={
            "name": policy.name, "scope": policy.scope, "effective_from": version.effective_from.isoformat(),
            "effective_to": version.effective_to.isoformat() if version.effective_to else None,
        })
        if publish:
            publish_version(policy=policy, version_id=version.pk, actor=request.user)
            policy.refresh_from_db()
        return success_response(
            policy_payload(policy), "Policy published." if publish else "Draft policy saved.", status=201,
        )


class AttendancePolicyDetailView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request, policy_id):
        _require(request.user, "attendance.view_attendancepolicy")
        return success_response(policy_payload(visible_policy(request.user, policy_id)))

    @transaction.atomic
    def patch(self, request, policy_id):
        _require(request.user, "attendance.manage_attendancepolicy")
        policy = visible_policy(request.user, policy_id)
        ensure_policy_write_scope(request.user, policy)
        if policy.status == AttendancePolicy.Status.ARCHIVED:
            raise ValidationError({"status": "Archived policies cannot be edited."})
        serializer = PolicyMetadataSerializer(data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        values = serializer.validated_data
        if "name" in values and AttendancePolicy.objects.filter(
            organization=policy.organization, name__iexact=values["name"],
        ).exclude(pk=policy.pk).exists():
            raise ValidationError({"name": "A policy with this name already exists in the organization."})
        before = {key: getattr(policy, key) for key in values}
        for key, value in values.items():
            setattr(policy, key, value)
        try:
            policy.save()
        except IntegrityError as exc:
            raise ValidationError({"name": "A policy with this name already exists in the organization."}) from exc
        audit(policy, request.user, "UPDATED", before=before, after=values)
        return success_response(policy_payload(policy), "Policy details updated.")


class AttendancePolicyVersionsView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request, policy_id):
        _require(request.user, "attendance.view_attendancepolicy")
        policy = visible_policy(request.user, policy_id)
        versions = [version_payload(item) for item in policy.versions.select_related("created_by", "published_by")]
        return success_response({"policy_id": policy.pk, "results": versions})

    @transaction.atomic
    def post(self, request, policy_id):
        _require(request.user, "attendance.manage_attendancepolicy")
        policy = visible_policy(request.user, policy_id)
        policy = AttendancePolicy.objects.select_for_update().get(pk=policy.pk)
        ensure_policy_write_scope(request.user, policy)
        if policy.status == AttendancePolicy.Status.ARCHIVED:
            raise ValidationError({"status": "Archived policies cannot receive new versions."})
        if policy.versions.filter(status=AttendancePolicyVersion.Status.DRAFT).exists():
            conflict = APIException("A draft version already exists. Open and edit that draft instead of creating another.")
            conflict.status_code = 409
            raise conflict
        serializer = PolicyVersionDatesSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        previous = policy.versions.filter(status=AttendancePolicyVersion.Status.PUBLISHED).order_by("-version").first()
        try:
            version = AttendancePolicyVersion.objects.create(
                policy=policy, version=(policy.versions.order_by("-version").values_list("version", flat=True).first() or 0) + 1,
                effective_from=serializer.validated_data["effective_from"],
                effective_to=serializer.validated_data.get("effective_to"),
                cloned_from=previous, created_by=request.user,
                **{key: value for key, value in serializer.validated_data.items() if key not in ("effective_from", "effective_to")},
            )
        except IntegrityError as exc:
            conflict = APIException("A draft version was created at the same time. Reload the policy and edit that draft.")
            conflict.status_code = 409
            raise conflict from exc
        if previous:
            for field in ("automatic_classification_enabled", "full_day_threshold_type", "full_day_threshold_value",
                          "half_day_threshold_type", "half_day_threshold_value", "below_half_day_status",
                          "minimum_working_minutes", "grace_period_enabled", "grace_period_minutes",
                          "late_calculation_method", "late_duration_display"):
                setattr(version, field, getattr(previous, field))
            version.save()
            for old_break in previous.breaks.all():
                old_break.pk = None
                old_break.version = version
                old_break.save()
            for key, value in serializer.validated_data.items():
                if key not in ("effective_from", "effective_to"):
                    setattr(version, key, value)
            version.save()
        audit(policy, request.user, "DRAFT_VERSION_CREATED", version=version,
              before={"cloned_from_id": previous.pk if previous else None},
              after={"version": version.version, "effective_from": version.effective_from.isoformat(),
                     "effective_to": version.effective_to.isoformat() if version.effective_to else None})
        return success_response(version_payload(version), "Draft version created.", status=201)


class AttendancePolicyVersionDetailView(APIView):
    permission_classes = [IsAuthenticated]

    @transaction.atomic
    def patch(self, request, policy_id, version_id):
        _require(request.user, "attendance.manage_attendancepolicy")
        policy = visible_policy(request.user, policy_id)
        ensure_policy_write_scope(request.user, policy)
        version = AttendancePolicyVersion.objects.select_for_update().filter(policy=policy, pk=version_id).first()
        if version is None:
            raise NotFound("Policy version not found.")
        if version.status != AttendancePolicyVersion.Status.DRAFT:
            raise ValidationError({"status": "Published versions are immutable. Create a new draft version."})
        serializer = PolicyVersionDatesSerializer(version, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        values = dict(serializer.validated_data)
        expected_updated_at = values.pop("expected_updated_at", None)
        if expected_updated_at is None:
            raise ValidationError({"expected_updated_at": "Reload the draft and include its latest revision before saving."})
        if expected_updated_at != version.updated_at:
            conflict = APIException("This draft changed after it was opened. Reload it and reapply your changes.")
            conflict.status_code = 409
            raise conflict
        before = {key: getattr(version, key) for key in values}
        for key, value in values.items():
            setattr(version, key, value)
        version.full_clean()
        _save_draft_revision(version, expected_updated_at, values)
        audit(policy, request.user, "DRAFT_VERSION_UPDATED", version=version,
              before={key: _audit_value(value) for key, value in before.items()},
              after={key: _audit_value(value) for key, value in values.items()})
        return success_response(version_payload(version), "Draft version updated.")


class AttendancePolicyBreaksView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request, policy_id, version_id):
        _require(request.user, "attendance.view_attendancepolicy")
        policy = visible_policy(request.user, policy_id)
        version = policy.versions.filter(pk=version_id).first()
        if not version:
            raise NotFound("Policy version not found.")
        return success_response({"results": PolicyBreakSerializer(version.breaks.all(), many=True).data})

    @transaction.atomic
    def post(self, request, policy_id, version_id):
        _require(request.user, "attendance.manage_attendancepolicy")
        policy = visible_policy(request.user, policy_id)
        ensure_policy_write_scope(request.user, policy)
        version = policy.versions.select_for_update().filter(pk=version_id, status=AttendancePolicyVersion.Status.DRAFT).first()
        if not version:
            raise ValidationError({"version": "Breaks can only be changed on a draft version."})
        serializer = PolicyBreakSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        values = serializer.validated_data
        expected_updated_at = values.pop("expected_updated_at", None)
        if expected_updated_at is None:
            raise ValidationError({"expected_updated_at": "Reload the draft and include its latest revision before saving breaks."})
        shift_id = values.pop("shift_id", None)
        shift = Shift.objects.filter(pk=shift_id).first() if shift_id else None
        if shift_id and (shift is None or shift.branch.organization_id != policy.organization_id):
            raise ValidationError({"shift_id": "Select a shift in the policy organization."})
        if shift and not request.user.has_global_scope and shift.branch_id not in request.user.scoped_branch_ids():
            raise ValidationError({"shift_id": "Selected shift is outside your branch access."})
        if shift and policy.scope == AttendancePolicy.Scope.BRANCH and shift.branch_id != policy.branch_id:
            raise ValidationError({"shift_id": "Selected shift must belong to the policy branch."})
        if shift and policy.scope == AttendancePolicy.Scope.SHIFT and policy.shift_id != shift.pk:
            raise ValidationError({"shift_id": "This policy can configure breaks only for its target shift."})
        if shift and policy.scope == AttendancePolicy.Scope.EMPLOYEE and shift.branch_id != policy.employee.branch_id:
            raise ValidationError({"shift_id": "Selected shift must belong to the employee's branch."})
        conflicts = version.breaks.filter(is_active=True, shift=shift, start_time__lt=values["end_time"], end_time__gt=values["start_time"])
        if conflicts.exists():
            raise ValidationError({"start_time": "Scheduled breaks for the same shift cannot overlap."})
        _save_draft_revision(version, expected_updated_at)
        item = serializer.save(version=version, shift=shift)
        audit(policy, request.user, "BREAK_CREATED", version=version, after=PolicyBreakSerializer(item).data)
        return success_response({**PolicyBreakSerializer(item).data, "version_updated_at": version.updated_at}, "Break added.", status=201)

    @transaction.atomic
    def patch(self, request, policy_id, version_id):
        _require(request.user, "attendance.manage_attendancepolicy")
        policy = visible_policy(request.user, policy_id)
        ensure_policy_write_scope(request.user, policy)
        version = policy.versions.select_for_update().filter(pk=version_id, status=AttendancePolicyVersion.Status.DRAFT).first()
        if not version:
            raise ValidationError({"version": "Breaks can only be changed on a draft version."})
        item = version.breaks.filter(pk=request.data.get("id")).first()
        if not item:
            raise NotFound("Break not found.")
        serializer = PolicyBreakSerializer(item, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        values = serializer.validated_data
        expected_updated_at = values.pop("expected_updated_at", None)
        if expected_updated_at is None:
            raise ValidationError({"expected_updated_at": "Reload the draft and include its latest revision before saving breaks."})
        shift_id = values.pop("shift_id", item.shift_id)
        shift = Shift.objects.filter(pk=shift_id).first() if shift_id else None
        if shift_id and (shift is None or shift.branch.organization_id != policy.organization_id):
            raise ValidationError({"shift_id": "Select a shift in the policy organization."})
        if shift and not request.user.has_global_scope and shift.branch_id not in request.user.scoped_branch_ids():
            raise ValidationError({"shift_id": "Selected shift is outside your branch access."})
        if shift and policy.scope == AttendancePolicy.Scope.BRANCH and shift.branch_id != policy.branch_id:
            raise ValidationError({"shift_id": "Selected shift must belong to the policy branch."})
        if shift and policy.scope == AttendancePolicy.Scope.SHIFT and policy.shift_id != shift.pk:
            raise ValidationError({"shift_id": "This policy can configure breaks only for its target shift."})
        if shift and policy.scope == AttendancePolicy.Scope.EMPLOYEE and shift.branch_id != policy.employee.branch_id:
            raise ValidationError({"shift_id": "Selected shift must belong to the employee's branch."})
        start = values.get("start_time", item.start_time)
        end = values.get("end_time", item.end_time)
        if version.breaks.exclude(pk=item.pk).filter(is_active=True, shift=shift, start_time__lt=end, end_time__gt=start).exists():
            raise ValidationError({"start_time": "Scheduled breaks for the same shift cannot overlap."})
        _save_draft_revision(version, expected_updated_at)
        for key, value in values.items():
            setattr(item, key, value)
        item.shift = shift
        item.save()
        audit(policy, request.user, "BREAK_UPDATED", version=version, after=PolicyBreakSerializer(item).data)
        return success_response({**PolicyBreakSerializer(item).data, "version_updated_at": version.updated_at}, "Break updated.")


class AttendancePolicyPublishView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request, policy_id, version_id):
        _require(request.user, "attendance.publish_attendancepolicy")
        policy = visible_policy(request.user, policy_id)
        ensure_policy_write_scope(request.user, policy)
        version = publish_version(policy=policy, version_id=version_id, actor=request.user)
        version.refresh_from_db()
        return success_response(version_payload(version), "Policy version published.")


class AttendancePolicyArchiveView(APIView):
    permission_classes = [IsAuthenticated]

    @transaction.atomic
    def post(self, request, policy_id):
        _require(request.user, "attendance.publish_attendancepolicy")
        policy = visible_policy(request.user, policy_id)
        ensure_policy_write_scope(request.user, policy)
        policy = AttendancePolicy.objects.select_for_update().get(pk=policy.pk)
        if policy.status == AttendancePolicy.Status.ARCHIVED:
            raise ValidationError({"status": "This policy is already archived."})
        before = {"status": policy.status, "archived_at": policy.archived_at.isoformat() if policy.archived_at else None}
        policy.status = AttendancePolicy.Status.ARCHIVED
        policy.archived_at = timezone.localdate()
        policy.save(update_fields=("status", "archived_at", "updated_at"))
        audit(policy, request.user, "ARCHIVED", before=before,
              after={"status": policy.status, "archived_at": policy.archived_at.isoformat()})
        return success_response(policy_payload(policy), "Policy archived.")


class AttendancePolicyCloneView(APIView):
    permission_classes = [IsAuthenticated]

    @transaction.atomic
    def post(self, request, policy_id):
        _require(request.user, "attendance.manage_attendancepolicy")
        _require(request.user, "attendance.assign_attendancepolicy")
        source = visible_policy(request.user, policy_id)
        serializer = PolicyCloneSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        organization = accessible_organization(request.user, data.get("organization_id", source.organization_id))
        if organization.pk != source.organization_id:
            raise ValidationError({"organization_id": "A policy can only be cloned within its organization."})
        branch, shift, employee = validate_scope_target(request.user, organization, data["scope"], data.get("target_id"))
        if AttendancePolicy.objects.filter(organization=organization, name__iexact=data["name"]).exists():
            raise ValidationError({"name": "A policy with this name already exists in the organization."})
        source_version_id = data.get("source_version_id")
        if source_version_id:
            source_version = source.versions.filter(pk=source_version_id).first()
            if source_version is None:
                raise ValidationError({"source_version_id": "Select a version from the source policy."})
        else:
            source_version = source.versions.filter(status=AttendancePolicyVersion.Status.PUBLISHED).order_by("-version").first()
        policy = AttendancePolicy.objects.create(
            organization=organization, name=data["name"], description=data.get("description", source.description),
            scope=data["scope"], branch=branch, shift=shift, employee=employee,
            cloned_from=source, created_by=request.user,
        )
        version = AttendancePolicyVersion.objects.create(
            policy=policy, version=1, effective_from=data["effective_from"],
            effective_to=data.get("effective_to"), cloned_from=source_version, created_by=request.user,
        )
        if source_version:
            for field in ("automatic_classification_enabled", "full_day_threshold_type", "full_day_threshold_value",
                          "half_day_threshold_type", "half_day_threshold_value", "below_half_day_status",
                          "minimum_working_minutes", "grace_period_enabled", "grace_period_minutes",
                          "late_calculation_method", "late_duration_display"):
                setattr(version, field, getattr(source_version, field))
            version.save()
            for old_break in source_version.breaks.all():
                old_break.pk = None
                old_break.version = version
                old_break.save()
        audit(policy, request.user, "CLONED", version=version,
              before={"source_policy_id": source.pk, "source_version_id": source_version.pk if source_version else None},
              after={"name": policy.name, "scope": policy.scope})
        return success_response(policy_payload(policy), "Draft policy cloned.", status=201)


class AttendancePolicyAuditView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request, policy_id):
        _require(request.user, "attendance.view_attendancepolicy")
        policy = visible_policy(request.user, policy_id)
        rows = list(policy.audit_entries.select_related("actor", "version").values(
            "id", "version_id", "actor__first_name", "actor__last_name", "actor__phone_number",
            "action", "before", "after", "reason", "changed_at",
        ))
        for row in rows:
            first = row.pop("actor__first_name")
            last = row.pop("actor__last_name")
            phone = row.pop("actor__phone_number")
            row["actor"] = f"{first} {last}".strip() or phone
        return success_response({"policy_id": policy.pk, "results": rows})


class AttendancePolicyResolveView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        serializer = PolicyResolveQuerySerializer(data=request.query_params)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        employee_id = data.get("employee_id")
        if request.user.role == User.Role.EMPLOYEE:
            employee = Employee.objects.filter(user=request.user, is_active=True).select_related("branch__organization").first()
            if employee is None or (employee_id is not None and employee_id != employee.pk):
                raise PermissionDenied("Employees may resolve only their own attendance policy.")
        else:
            _require(request.user, "attendance.view_attendancepolicy")
            employees = Employee.objects.select_related("branch__organization")
            if not request.user.has_global_scope:
                employees = employees.filter(branch_id__in=request.user.scoped_branch_ids())
            employee = employees.filter(pk=employee_id).first() if employee_id else None
            if employee is None:
                raise ValidationError({"employee_id": "Select an employee in your access scope."})
        result = resolve_policy_for_date(employee, data["work_date"])
        if result is None:
            return success_response({"resolved": False, "employee_id": employee.pk, "work_date": data["work_date"]})
        policy, version = result["policy"], result["version"]
        return success_response({
            "resolved": True, "employee_id": employee.pk, "work_date": data["work_date"],
            "scope": result["scope"], "policy": {"id": policy.pk, "name": policy.name},
            "version": version_payload(version),
        })
