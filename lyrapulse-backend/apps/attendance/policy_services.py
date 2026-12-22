"""Policy scope checks, publication validation, and work-date resolution."""
from datetime import date

from django.db import transaction
from django.db.models import Q
from django.utils import timezone
from rest_framework.exceptions import ValidationError

from apps.branches.models import Branch
from apps.employees.models import Employee
from apps.organizations.models import Organization
from apps.shifts.models import Shift, ShiftAssignment

from .models import AttendancePolicy, AttendancePolicyAudit, AttendancePolicyVersion


def visible_policies(user):
    policies = AttendancePolicy.objects.select_related(
        "organization", "branch", "shift", "employee__user", "created_by",
    ).prefetch_related("versions")
    if user.has_global_scope:
        return policies
    branch_ids = user.scoped_branch_ids()
    return policies.filter(organization_id=user.organization_id).filter(
        Q(scope=AttendancePolicy.Scope.ORGANIZATION)
        | Q(branch_id__in=branch_ids)
        | Q(shift__branch_id__in=branch_ids)
        | Q(employee__branch_id__in=branch_ids)
    )


def visible_policy(user, policy_id):
    policy = visible_policies(user).filter(pk=policy_id).first()
    if policy is None:
        from rest_framework.exceptions import NotFound
        raise NotFound("Attendance policy not found.")
    return policy


def accessible_organization(user, organization_id):
    organization = Organization.objects.filter(pk=organization_id, is_active=True).first()
    if organization is None:
        raise ValidationError({"organization_id": "Select an active organization."})
    if not user.has_global_scope and organization.pk != user.organization_id:
        raise ValidationError({"organization_id": "Organization is outside your access scope."})
    if not user.has_global_scope and not user.has_active_company_access:
        raise ValidationError({"organization_id": "Your organization access is inactive."})
    return organization


def validate_scope_target(user, organization, scope, target_id=None):
    if scope == AttendancePolicy.Scope.ORGANIZATION:
        if target_id is not None:
            raise ValidationError({"target_id": "Organization policies do not use a target ID."})
        ensure_organization_write_scope(user, organization)
        return None, None, None

    target_model = {
        AttendancePolicy.Scope.BRANCH: Branch,
        AttendancePolicy.Scope.SHIFT: Shift,
        AttendancePolicy.Scope.EMPLOYEE: Employee,
    }.get(scope)
    if target_model is None:
        raise ValidationError({"scope": "Select Organization, Branch, Shift, or Employee."})
    target = target_model.objects.filter(pk=target_id).first()
    if target is None:
        raise ValidationError({"target_id": "Selected scope target was not found."})

    if scope == AttendancePolicy.Scope.BRANCH:
        branch = target
    elif scope == AttendancePolicy.Scope.SHIFT:
        branch = target.branch
    else:
        branch = target.branch
    if branch is None or branch.organization_id != organization.pk:
        raise ValidationError({"target_id": "Selected target is outside this organization."})
    if not user.has_global_scope and branch.pk not in user.scoped_branch_ids():
        raise ValidationError({"target_id": "Selected target is outside your branch access."})
    if scope == AttendancePolicy.Scope.BRANCH:
        return target, None, None
    if scope == AttendancePolicy.Scope.SHIFT:
        return None, target, None
    return None, None, target


def ensure_organization_write_scope(user, organization):
    """Only users whose branch scope covers the organization may change its default policy."""
    if user.has_global_scope:
        return
    active_branch_ids = set(Branch.objects.filter(organization=organization, is_active=True).values_list("pk", flat=True))
    if organization.pk != user.organization_id or not active_branch_ids.issubset(set(user.scoped_branch_ids())):
        raise ValidationError({"scope": "Organization-wide policies require access to every active branch in the organization."})


def ensure_policy_write_scope(user, policy):
    if policy.scope == AttendancePolicy.Scope.ORGANIZATION:
        ensure_organization_write_scope(user, policy.organization)


def scope_filter(policy):
    if policy.scope == AttendancePolicy.Scope.ORGANIZATION:
        return {"policy__scope": policy.scope, "policy__organization_id": policy.organization_id}
    target_field = {
        AttendancePolicy.Scope.BRANCH: "branch_id",
        AttendancePolicy.Scope.SHIFT: "shift_id",
        AttendancePolicy.Scope.EMPLOYEE: "employee_id",
    }[policy.scope]
    return {f"policy__{target_field}": getattr(policy, target_field), "policy__organization_id": policy.organization_id}


def ensure_publish_has_no_overlap(version):
    start, end = version.effective_from, version.effective_to
    scope_match = scope_filter(version.policy)
    candidates = AttendancePolicyVersion.objects.filter(
        **scope_match, status=AttendancePolicyVersion.Status.PUBLISHED,
    ).exclude(policy_id=version.policy_id)
    if end is None:
        candidates = candidates.filter(Q(effective_to__isnull=True) | Q(effective_to__gte=start))
    else:
        candidates = candidates.filter(effective_from__lte=end).filter(Q(effective_to__isnull=True) | Q(effective_to__gte=start))
    conflict = candidates.select_related("policy").first()
    if conflict:
        raise ValidationError({
            "effective_from": f"This date range overlaps published {conflict.policy.name} v{conflict.version} for the same scope."
        })


@transaction.atomic
def publish_version(*, policy, version_id, actor):
    policy = AttendancePolicy.objects.select_for_update().get(pk=policy.pk)
    # Serialize publication for the same exact target so concurrent requests cannot
    # both pass the overlap check and publish conflicting assignments.
    if policy.scope == AttendancePolicy.Scope.ORGANIZATION:
        Organization.objects.select_for_update().get(pk=policy.organization_id)
    elif policy.scope == AttendancePolicy.Scope.BRANCH:
        Branch.objects.select_for_update().get(pk=policy.branch_id)
    elif policy.scope == AttendancePolicy.Scope.SHIFT:
        Shift.objects.select_for_update().get(pk=policy.shift_id)
    else:
        Employee.objects.select_for_update().get(pk=policy.employee_id)
    version = AttendancePolicyVersion.objects.select_for_update().filter(policy=policy, pk=version_id).first()
    if version is None:
        from rest_framework.exceptions import NotFound
        raise NotFound("Draft version not found.")
    if version.status != AttendancePolicyVersion.Status.DRAFT:
        raise ValidationError({"status": "Only a draft version can be published."})
    prior = policy.versions.filter(status=AttendancePolicyVersion.Status.PUBLISHED).order_by("-effective_from", "-version").first()
    if prior and version.effective_from <= timezone.localdate():
        raise ValidationError({"effective_from": "A new version must take effect after today so published historical dates remain stable."})
    if prior and version.effective_from <= prior.effective_from:
        raise ValidationError({"effective_from": "A new version must start after the latest published version."})
    ensure_publish_has_no_overlap(version)
    version.status = AttendancePolicyVersion.Status.PUBLISHED
    version.published_by = actor
    version.published_at = timezone.now()
    version.save(update_fields=("status", "published_by", "published_at"))
    policy.status = AttendancePolicy.Status.PUBLISHED
    policy.archived_at = None
    policy.save(update_fields=("status", "archived_at", "updated_at"))
    audit(policy, actor, "PUBLISHED", version=version, after={"status": version.status})
    return version


def audit(policy, actor, action, *, version=None, before=None, after=None, reason=""):
    return AttendancePolicyAudit.objects.create(
        policy=policy, version=version, actor=actor, action=action,
        before=before or {}, after=after or {}, reason=reason,
    )


def resolve_policy_for_date(employee, work_date: date, *, branch_id=None, shift_id=None, preloaded_versions=None, assignment_resolved=False, branch_organization_id=None):
    """Return the most specific published policy version active on the employee's work date."""
    branch_id = branch_id or employee.branch_id
    if not branch_id:
        return None
    targets = []
    assignment = None
    if shift_id:
        targets.append((AttendancePolicy.Scope.EMPLOYEE, employee.pk))
        targets.append((AttendancePolicy.Scope.SHIFT, shift_id))
    elif not assignment_resolved:
        assignment = (ShiftAssignment.objects.filter(
            employee=employee, shift__branch_id=branch_id, effective_from__lte=work_date,
        ).filter(Q(effective_to__isnull=True) | Q(effective_to__gte=work_date))
          .select_related("shift").order_by("-effective_from", "-pk").first())
    if assignment:
        targets.append((AttendancePolicy.Scope.EMPLOYEE, employee.pk))
        targets.append((AttendancePolicy.Scope.SHIFT, assignment.shift_id))
    else:
        targets.append((AttendancePolicy.Scope.EMPLOYEE, employee.pk))
    targets.append((AttendancePolicy.Scope.BRANCH, branch_id))
    from apps.branches.models import Branch
    if preloaded_versions is not None:
        if branch_organization_id:
            targets.append((AttendancePolicy.Scope.ORGANIZATION, branch_organization_id))
    else:
        branch = Branch.objects.select_related("organization").filter(pk=branch_id).first()
        if branch and branch.organization_id:
            targets.append((AttendancePolicy.Scope.ORGANIZATION, branch.organization_id))

    for scope, target_id in targets:
        if preloaded_versions is not None:
            for version in preloaded_versions:
                policy = version.policy
                if (policy.organization_id != employee.branch.organization_id or policy.scope != scope
                    or version.effective_from > work_date or (version.effective_to and version.effective_to < work_date)
                    or (policy.archived_at and policy.archived_at < work_date)):
                    continue
                if scope == AttendancePolicy.Scope.BRANCH and policy.branch_id != target_id:
                    continue
                if scope == AttendancePolicy.Scope.SHIFT and policy.shift_id != target_id:
                    continue
                if scope == AttendancePolicy.Scope.EMPLOYEE and policy.employee_id != target_id:
                    continue
                return {"policy": policy, "version": version, "scope": scope, "work_date": work_date}
            continue
        policies = AttendancePolicy.objects.filter(organization_id=employee.branch.organization_id, scope=scope)
        if scope == AttendancePolicy.Scope.BRANCH:
            policies = policies.filter(branch_id=target_id)
        elif scope == AttendancePolicy.Scope.SHIFT:
            policies = policies.filter(shift_id=target_id)
        elif scope == AttendancePolicy.Scope.EMPLOYEE:
            policies = policies.filter(employee_id=target_id)
        versions = AttendancePolicyVersion.objects.filter(
            policy__in=policies, status=AttendancePolicyVersion.Status.PUBLISHED,
            policy__status__in=(AttendancePolicy.Status.PUBLISHED, AttendancePolicy.Status.ARCHIVED),
            effective_from__lte=work_date,
        ).filter(Q(effective_to__isnull=True) | Q(effective_to__gte=work_date)).filter(
            Q(policy__archived_at__isnull=True) | Q(policy__archived_at__gte=work_date)
        ).select_related("policy").order_by("-effective_from", "-version")
        version = versions.first()
        if version:
            return {"policy": version.policy, "version": version, "scope": scope, "work_date": work_date}
    return None
