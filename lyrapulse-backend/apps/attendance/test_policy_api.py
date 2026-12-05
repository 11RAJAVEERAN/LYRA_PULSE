import datetime as dt

from django.test import TestCase
from django.utils import timezone
from django.contrib.auth.models import Permission
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.branches.models import Branch
from apps.employees.models import Employee
from apps.organizations.models import Organization

from .models import AttendancePolicy, AttendancePolicyBreak, AttendancePolicyVersion


class AttendancePolicyApiTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.admin = User.objects.create_user(
            "9300000001", role=User.Role.SUPERADMIN, is_staff=True, is_superuser=True,
        )
        self.client.force_authenticate(self.admin)
        self.organization = Organization.objects.create(name="Policy Org", code="POLICY-ORG")
        self.branch = Branch.objects.create(organization=self.organization, name="Policy Branch", code="POLICY-BR")
        self.employee_user = User.objects.create_user("9300000002", role=User.Role.EMPLOYEE)
        self.employee = Employee.objects.create(
            employee_code="POLICY-EMP", user=self.employee_user, branch=self.branch,
        )
        self.base = "/api/v1/attendance/policies/"
        self.work_date = timezone.localdate()

    def create_policy(self, *, name, scope="ORGANIZATION", target_id=None, effective_from=None,
                      initial_version=None, publish=False):
        payload = {
            "organization_id": self.organization.pk,
            "name": name,
            "description": "Policy test fixture",
            "scope": scope,
            "target_id": target_id,
            "effective_from": (effective_from or self.work_date).isoformat(),
            "effective_to": None,
        }
        if initial_version is not None:
            payload["initial_version"] = initial_version
        if publish:
            payload["publish"] = True
        response = self.client.post(self.base, payload, format="json")
        self.assertEqual(response.status_code, 201, response.data)
        return response.data["data"]

    def publish(self, policy):
        version_id = policy["latest_version"]["id"]
        response = self.client.post(f"{self.base}{policy['id']}/versions/{version_id}/publish/", {}, format="json")
        self.assertEqual(response.status_code, 200, response.data)
        return version_id

    def test_create_publish_and_resolve_by_work_date(self):
        policy = self.create_policy(name="Organization Default")
        version_id = self.publish(policy)

        response = self.client.get(f"{self.base}resolve/", {"employee_id": self.employee.pk, "work_date": self.work_date.isoformat()})

        self.assertEqual(response.status_code, 200, response.data)
        data = response.data["data"]
        self.assertTrue(data["resolved"])
        self.assertEqual(data["policy"]["id"], policy["id"])
        self.assertEqual(data["version"]["id"], version_id)

    def test_unified_create_saves_policy_and_complete_draft_v1_together(self):
        policy = self.create_policy(
            name="Unified Draft",
            effective_from=self.work_date + dt.timedelta(days=1),
            initial_version={
                "automatic_classification_enabled": True,
                "full_day_threshold_type": "PERCENTAGE", "full_day_threshold_value": "90",
                "half_day_threshold_type": "PERCENTAGE", "half_day_threshold_value": "50",
                "below_half_day_status": "ABSENT", "minimum_working_minutes": 30,
                "grace_period_enabled": True, "grace_period_minutes": 7,
                "late_calculation_method": "SHIFT_START_TO_FIRST_CHECK_IN",
                "late_duration_display": "HOURS_MINUTES",
                "breaks": [{
                    "name": "Lunch", "break_type": "UNPAID", "start_time": "13:00",
                    "end_time": "13:30", "shift_id": None, "is_active": True,
                }],
            },
        )

        saved_policy = AttendancePolicy.objects.get(pk=policy["id"])
        versions = list(saved_policy.versions.all())
        self.assertEqual(len(versions), 1)
        version = versions[0]
        self.assertEqual(version.version, 1)
        self.assertEqual(version.status, AttendancePolicyVersion.Status.DRAFT)
        self.assertTrue(version.automatic_classification_enabled)
        self.assertEqual(str(version.full_day_threshold_value), "90.00")
        self.assertEqual(str(version.half_day_threshold_value), "50.00")
        self.assertEqual(version.below_half_day_status, "ABSENT")
        self.assertEqual(version.minimum_working_minutes, 30)
        self.assertTrue(version.grace_period_enabled)
        self.assertEqual(version.grace_period_minutes, 7)
        self.assertEqual(version.late_duration_display, "HOURS_MINUTES")
        self.assertEqual(version.breaks.count(), 1)
        self.assertEqual(version.breaks.get().name, "Lunch")
        self.assertEqual(saved_policy.audit_entries.count(), 1)

    def test_unified_create_publish_is_atomic_and_does_not_duplicate_v1(self):
        future = self.work_date + dt.timedelta(days=2)
        policy = self.create_policy(
            name="Unified Published", scope="BRANCH", target_id=self.branch.pk,
            effective_from=future, publish=True,
            initial_version={
                "automatic_classification_enabled": True,
                "full_day_threshold_type": "PERCENTAGE", "full_day_threshold_value": "90",
                "half_day_threshold_type": "PERCENTAGE", "half_day_threshold_value": "50",
            },
        )
        saved_policy = AttendancePolicy.objects.get(pk=policy["id"])
        versions = list(saved_policy.versions.all())
        self.assertEqual(len(versions), 1)
        self.assertEqual(versions[0].version, 1)
        self.assertEqual(versions[0].status, AttendancePolicyVersion.Status.PUBLISHED)
        self.assertEqual(saved_policy.status, AttendancePolicy.Status.PUBLISHED)
        self.assertEqual(policy["status"], AttendancePolicy.Status.PUBLISHED)
        self.assertEqual(
            set(saved_policy.audit_entries.values_list("action", flat=True)),
            {"CREATED", "PUBLISHED"},
        )

        rejected = self.client.post(self.base, {
            "organization_id": self.organization.pk, "name": "Overlapping Unified Policy",
            "scope": "BRANCH", "target_id": self.branch.pk,
            "effective_from": (future + dt.timedelta(days=1)).isoformat(),
            "publish": True,
            "initial_version": {},
        }, format="json")
        self.assertEqual(rejected.status_code, 400, rejected.data)
        self.assertFalse(AttendancePolicy.objects.filter(name="Overlapping Unified Policy").exists())
        self.assertEqual(AttendancePolicy.objects.count(), 1)

    def test_unified_create_validation_and_permission_failures_leave_no_policy(self):
        invalid_rules = self.client.post(self.base, {
            "organization_id": self.organization.pk, "name": "Invalid Unified Rules",
            "scope": "ORGANIZATION", "effective_from": self.work_date.isoformat(),
            "initial_version": {
                "full_day_threshold_type": "PERCENTAGE", "full_day_threshold_value": "101",
            },
        }, format="json")
        self.assertEqual(invalid_rules.status_code, 400, invalid_rules.data)
        self.assertFalse(AttendancePolicy.objects.exists())

        bad_break_target = self.client.post(self.base, {
            "organization_id": self.organization.pk, "name": "Invalid Unified Break",
            "scope": "ORGANIZATION", "effective_from": self.work_date.isoformat(),
            "initial_version": {"breaks": [{
                "name": "Out of scope", "break_type": "UNPAID", "start_time": "13:00",
                "end_time": "13:30", "shift_id": 999999, "is_active": True,
            }]},
        }, format="json")
        self.assertEqual(bad_break_target.status_code, 400, bad_break_target.data)
        self.assertFalse(AttendancePolicy.objects.exists())

        branch_admin = User.objects.create_user(
            "9300000010", role=User.Role.ADMIN, organization=self.organization,
        )
        branch_admin.allowed_branches.add(self.branch)
        branch_admin.user_permissions.add(*Permission.objects.filter(
            content_type__app_label="attendance",
            codename__in=("manage_attendancepolicy", "assign_attendancepolicy"),
        ))
        self.client.force_authenticate(branch_admin)
        unauthorized_publish = self.client.post(self.base, {
            "organization_id": self.organization.pk, "name": "Unauthorized Unified Publish",
            "scope": "BRANCH", "target_id": self.branch.pk,
            "effective_from": (self.work_date + dt.timedelta(days=1)).isoformat(),
            "publish": True,
        }, format="json")
        self.assertEqual(unauthorized_publish.status_code, 403, unauthorized_publish.data)
        self.assertFalse(AttendancePolicy.objects.exists())

    def test_more_specific_branch_policy_replaces_organization_policy(self):
        organization_policy = self.create_policy(name="Organization Default")
        self.publish(organization_policy)
        branch_policy = self.create_policy(name="Branch Override", scope="BRANCH", target_id=self.branch.pk)
        self.publish(branch_policy)

        response = self.client.get(f"{self.base}resolve/", {"employee_id": self.employee.pk, "work_date": self.work_date.isoformat()})

        self.assertEqual(response.status_code, 200, response.data)
        self.assertEqual(response.data["data"]["policy"]["id"], branch_policy["id"])
        self.assertEqual(response.data["data"]["scope"], AttendancePolicy.Scope.BRANCH)

    def test_overlapping_published_policies_for_same_scope_are_rejected(self):
        first = self.create_policy(name="Branch A", scope="BRANCH", target_id=self.branch.pk)
        self.publish(first)
        second = self.create_policy(name="Branch B", scope="BRANCH", target_id=self.branch.pk)

        response = self.client.post(
            f"{self.base}{second['id']}/versions/{second['latest_version']['id']}/publish/", {}, format="json",
        )

        self.assertEqual(response.status_code, 400, response.data)
        self.assertEqual(AttendancePolicyVersion.objects.get(pk=second["latest_version"]["id"]).status, AttendancePolicyVersion.Status.DRAFT)

    def test_published_version_is_immutable_and_later_version_preserves_history(self):
        policy = self.create_policy(name="Versioned Policy")
        old_version_id = self.publish(policy)
        old_version = policy["latest_version"]
        edit = self.client.patch(
            f"{self.base}{policy['id']}/versions/{old_version_id}/",
            {"effective_to": (self.work_date + dt.timedelta(days=2)).isoformat()}, format="json",
        )
        self.assertEqual(edit.status_code, 400, edit.data)

        future = self.work_date + dt.timedelta(days=3)
        created = self.client.post(
            f"{self.base}{policy['id']}/versions/", {"effective_from": future.isoformat()}, format="json",
        )
        self.assertEqual(created.status_code, 201, created.data)
        self.assertEqual(created.data["data"]["version"], 2)
        published = self.client.post(
            f"{self.base}{policy['id']}/versions/{created.data['data']['id']}/publish/", {}, format="json",
        )
        self.assertEqual(published.status_code, 200, published.data)

        historical = self.client.get(f"{self.base}resolve/", {
            "employee_id": self.employee.pk, "work_date": self.work_date.isoformat(),
        })
        future_result = self.client.get(f"{self.base}resolve/", {
            "employee_id": self.employee.pk, "work_date": future.isoformat(),
        })
        self.assertEqual(historical.data["data"]["version"]["id"], old_version["id"])
        self.assertEqual(future_result.data["data"]["version"]["id"], created.data["data"]["id"])

    def test_employee_can_resolve_only_their_own_policy(self):
        self.client.force_authenticate(self.employee_user)
        own = self.client.get(f"{self.base}resolve/", {"work_date": self.work_date.isoformat()})
        another = self.client.get(f"{self.base}resolve/", {"employee_id": 999999, "work_date": self.work_date.isoformat()})
        self.assertEqual(own.status_code, 200, own.data)
        self.assertEqual(another.status_code, 403, another.data)

    def test_branch_scoped_admin_cannot_create_outside_scope_or_org_wide_policy(self):
        other_branch = Branch.objects.create(organization=self.organization, name="Other Branch", code="POLICY-OTHER")
        branch_admin = User.objects.create_user(
            "9300000003", role=User.Role.ADMIN, organization=self.organization,
        )
        branch_admin.allowed_branches.add(self.branch)
        branch_admin.user_permissions.add(*Permission.objects.filter(
            content_type__app_label="attendance",
            codename__in=("manage_attendancepolicy", "assign_attendancepolicy"),
        ))
        self.client.force_authenticate(branch_admin)

        outside = self.client.post(self.base, {
            "organization_id": self.organization.pk, "name": "Outside Scope", "scope": "BRANCH",
            "target_id": other_branch.pk, "effective_from": self.work_date.isoformat(),
        }, format="json")
        organization_wide = self.client.post(self.base, {
            "organization_id": self.organization.pk, "name": "Too Broad", "scope": "ORGANIZATION",
            "effective_from": self.work_date.isoformat(),
        }, format="json")

        self.assertEqual(outside.status_code, 400, outside.data)
        self.assertEqual(organization_wide.status_code, 400, organization_wide.data)
        self.assertEqual(AttendancePolicy.objects.count(), 0)

    def test_clone_records_parent_policy_and_version(self):
        source = self.create_policy(name="Organization Parent")
        self.publish(source)
        response = self.client.post(f"{self.base}{source['id']}/clone/", {
            "name": "Employee Copy", "scope": "EMPLOYEE", "target_id": self.employee.pk,
            "effective_from": self.work_date.isoformat(),
        }, format="json")

        self.assertEqual(response.status_code, 201, response.data)
        cloned = AttendancePolicy.objects.get(pk=response.data["data"]["id"])
        self.assertEqual(cloned.cloned_from_id, source["id"])
        self.assertEqual(cloned.versions.get().cloned_from_id, source["latest_version"]["id"])

    def test_audit_history_and_archive_preserve_past_resolution(self):
        policy = self.create_policy(name="Archive Test")
        self.publish(policy)
        audit = self.client.get(f"{self.base}{policy['id']}/audit/")
        self.assertEqual(audit.status_code, 200, audit.data)
        self.assertEqual([row["action"] for row in audit.data["data"]["results"]], ["PUBLISHED", "CREATED"])

        archived = self.client.post(f"{self.base}{policy['id']}/archive/", {}, format="json")
        self.assertEqual(archived.status_code, 200, archived.data)
        self.assertEqual(archived.data["data"]["status"], AttendancePolicy.Status.ARCHIVED)
        past = self.client.get(f"{self.base}resolve/", {"employee_id": self.employee.pk, "work_date": self.work_date.isoformat()})
        future = self.client.get(f"{self.base}resolve/", {
            "employee_id": self.employee.pk, "work_date": (self.work_date + dt.timedelta(days=1)).isoformat(),
        })
        self.assertTrue(past.data["data"]["resolved"])
        self.assertFalse(future.data["data"]["resolved"])

    def test_published_policy_cannot_receive_a_backdated_version(self):
        policy = self.create_policy(name="No Backdate")
        self.publish(policy)
        yesterday = self.work_date - dt.timedelta(days=1)
        draft = self.client.post(f"{self.base}{policy['id']}/versions/", {"effective_from": yesterday.isoformat()}, format="json")
        self.assertEqual(draft.status_code, 201, draft.data)
        response = self.client.post(
            f"{self.base}{policy['id']}/versions/{draft.data['data']['id']}/publish/", {}, format="json",
        )
        self.assertEqual(response.status_code, 400, response.data)

    def test_drafts_can_be_saved_repeatedly_and_published_as_immutable_versions(self):
        policy = self.create_policy(name="Editable Version Workflow")
        version_one = policy["latest_version"]
        update_url = f"{self.base}{policy['id']}/versions/{version_one['id']}/"
        first_save = self.client.patch(update_url, {
            "expected_updated_at": version_one["updated_at"],
            "automatic_classification_enabled": True,
            "full_day_threshold_type": "PERCENTAGE", "full_day_threshold_value": "90",
            "half_day_threshold_type": "PERCENTAGE", "half_day_threshold_value": "50",
        }, format="json")
        self.assertEqual(first_save.status_code, 200, first_save.data)

        second_save = self.client.patch(update_url, {
            "expected_updated_at": first_save.data["data"]["updated_at"],
            "full_day_threshold_value": "92", "below_half_day_status": "ABSENT",
        }, format="json")
        self.assertEqual(second_save.status_code, 200, second_save.data)
        stale = self.client.patch(update_url, {
            "expected_updated_at": first_save.data["data"]["updated_at"],
            "full_day_threshold_value": "95",
        }, format="json")
        self.assertEqual(stale.status_code, 409, stale.data)
        first_version = AttendancePolicyVersion.objects.get(pk=version_one["id"])
        self.assertEqual(str(first_version.full_day_threshold_value), "92.00")

        first_break = self.client.post(f"{self.base}{policy['id']}/versions/{version_one['id']}/breaks/", {
            "name": "Lunch", "break_type": "UNPAID", "start_time": "13:00", "end_time": "14:00",
            "expected_updated_at": second_save.data["data"]["updated_at"],
        }, format="json")
        self.assertEqual(first_break.status_code, 201, first_break.data)
        publish_one = self.client.post(f"{self.base}{policy['id']}/versions/{version_one['id']}/publish/", {}, format="json")
        self.assertEqual(publish_one.status_code, 200, publish_one.data)
        old_values = {
            "effective_from": first_version.effective_from,
            "full_day_threshold_value": first_version.full_day_threshold_value,
            "below_half_day_status": first_version.below_half_day_status,
            "break_name": first_version.breaks.get().name,
        }

        future = self.work_date + dt.timedelta(days=3)
        second_draft = self.client.post(f"{self.base}{policy['id']}/versions/", {
            "effective_from": future.isoformat(),
        }, format="json")
        self.assertEqual(second_draft.status_code, 201, second_draft.data)
        draft_data = second_draft.data["data"]
        self.assertEqual(draft_data["cloned_from_id"], version_one["id"])
        self.assertEqual(str(draft_data["full_day_threshold_value"]), "92.00")
        duplicate = self.client.post(f"{self.base}{policy['id']}/versions/", {
            "effective_from": (future + dt.timedelta(days=1)).isoformat(),
        }, format="json")
        self.assertEqual(duplicate.status_code, 409, duplicate.data)

        break_data = draft_data["breaks"][0]
        break_update = self.client.patch(f"{self.base}{policy['id']}/versions/{draft_data['id']}/breaks/", {
            "id": break_data["id"], "name": "Meal Break",
            "expected_updated_at": draft_data["updated_at"],
        }, format="json")
        self.assertEqual(break_update.status_code, 200, break_update.data)
        version_update = self.client.patch(f"{self.base}{policy['id']}/versions/{draft_data['id']}/", {
            "expected_updated_at": break_update.data["data"]["version_updated_at"],
            "grace_period_enabled": True, "grace_period_minutes": 8,
        }, format="json")
        self.assertEqual(version_update.status_code, 200, version_update.data)
        second_save = self.client.patch(f"{self.base}{policy['id']}/versions/{draft_data['id']}/", {
            "expected_updated_at": version_update.data["data"]["updated_at"],
            "late_duration_display": "HOURS_MINUTES",
        }, format="json")
        self.assertEqual(second_save.status_code, 200, second_save.data)
        publish_two = self.client.post(f"{self.base}{policy['id']}/versions/{draft_data['id']}/publish/", {}, format="json")
        self.assertEqual(publish_two.status_code, 200, publish_two.data)

        first_version.refresh_from_db()
        self.assertEqual(first_version.effective_from, old_values["effective_from"])
        self.assertEqual(first_version.full_day_threshold_value, old_values["full_day_threshold_value"])
        self.assertEqual(first_version.below_half_day_status, old_values["below_half_day_status"])
        self.assertEqual(first_version.breaks.get().name, old_values["break_name"])
        self.assertEqual(AttendancePolicyVersion.objects.filter(policy_id=policy["id"]).count(), 2)

        history_date = self.client.get(f"{self.base}resolve/", {
            "employee_id": self.employee.pk, "work_date": self.work_date.isoformat(),
        })
        future_date = self.client.get(f"{self.base}resolve/", {
            "employee_id": self.employee.pk, "work_date": future.isoformat(),
        })
        self.assertEqual(history_date.data["data"]["version"]["id"], version_one["id"])
        self.assertEqual(future_date.data["data"]["version"]["id"], draft_data["id"])

