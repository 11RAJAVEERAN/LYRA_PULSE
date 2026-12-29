import uuid

from django.db import models
from django.db.models import Q
from django.utils import timezone

from apps.branches.models import Branch
from apps.employees.models import Employee
from apps.organizations.models import Organization
from apps.shifts.models import Shift
from .storage import private_attendance_storage


def _photo_path(kind, instance, filename):
    # Random name: neither the client filename nor any employee identifier is ever used on disk.
    extension = "png" if str(filename).lower().endswith(".png") else "jpg"
    day = instance.attendance_date or timezone.localdate()
    return f"attendance/{kind}/{day:%Y/%m/%d}/{uuid.uuid4()}.{extension}"


def check_in_photo_path(instance, filename):
    return _photo_path("checkin", instance, filename)


def check_out_photo_path(instance, filename):
    return _photo_path("checkout", instance, filename)


class Attendance(models.Model):
    """One employee's attendance for one day. Created by check-in, completed (same row) by check-out."""

    class State(models.TextChoices):
        NOT_CHECKED_IN = "NOT_CHECKED_IN", "Not checked in"
        CHECKED_IN = "CHECKED_IN", "Checked in"
        CHECKED_OUT = "CHECKED_OUT", "Checked out"

    employee = models.ForeignKey(Employee, on_delete=models.PROTECT, related_name="attendance_records")
    device = models.ForeignKey("devices.Device", on_delete=models.PROTECT, related_name="attendance_records", null=True, blank=True)
    created_by = models.ForeignKey("accounts.User", on_delete=models.PROTECT, related_name="manual_attendance_records", null=True, blank=True)
    source = models.CharField(max_length=20, choices=[("MOBILE_GPS", "Mobile GPS"), ("BIOMETRIC", "Biometric"), ("MANUAL", "Admin manual")], default="MOBILE_GPS")
    branch = models.ForeignKey(
        Branch, on_delete=models.PROTECT, related_name="attendance_records",
        help_text="Branch the employee was verified against at check-in (decided by the server).",
    )
    attendance_date = models.DateField(help_text="Calendar date in the application time zone.")

    # --- Check-in (a row only exists once the employee has checked in) ---
    check_in_at = models.DateTimeField()
    check_in_latitude = models.DecimalField(max_digits=10, decimal_places=7, null=True, blank=True)
    check_in_longitude = models.DecimalField(max_digits=10, decimal_places=7, null=True, blank=True)
    check_in_accuracy = models.FloatField(null=True, blank=True, help_text="GPS accuracy reported by the device, in meters.")
    check_in_distance_meters = models.FloatField(null=True, blank=True, help_text="Distance from the branch attendance location, in meters.")
    check_in_location_verified = models.BooleanField(null=True, blank=True)
    check_in_photo = models.ImageField(upload_to=check_in_photo_path, storage=private_attendance_storage, blank=True)

    # --- Check-out (empty until the employee checks out) ---
    check_out_at = models.DateTimeField(null=True, blank=True)
    check_out_latitude = models.DecimalField(max_digits=10, decimal_places=7, null=True, blank=True)
    check_out_longitude = models.DecimalField(max_digits=10, decimal_places=7, null=True, blank=True)
    check_out_accuracy = models.FloatField(null=True, blank=True, help_text="GPS accuracy reported by the device, in meters.")
    check_out_distance_meters = models.FloatField(null=True, blank=True, help_text="Distance from the branch attendance location, in meters.")
    check_out_location_verified = models.BooleanField(null=True, blank=True)
    check_out_photo = models.ImageField(upload_to=check_out_photo_path, storage=private_attendance_storage, blank=True)

    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["-attendance_date", "-check_in_at"]
        constraints = [models.UniqueConstraint(
            fields=("employee", "attendance_date"),
            condition=Q(check_out_at__isnull=True),
            name="one_open_attendance_per_employee_day",
        )]
        indexes = [
            models.Index(fields=["branch", "attendance_date"], name="attendance_branch_date_idx"),
        ]

    def __str__(self):
        return f"{self.employee.employee_code} {self.attendance_date}"

    @property
    def state(self):
        return self.State.CHECKED_OUT if self.check_out_at else self.State.CHECKED_IN


class DeviceAttendanceEvent(models.Model):
    """Idempotency ledger for fingerprint events, including accepted and rejected acknowledgements."""
    device = models.ForeignKey("devices.Device", on_delete=models.PROTECT, related_name="attendance_events")
    event_id = models.UUIDField()
    fingerprint_slot = models.PositiveIntegerField()
    occurred_at = models.DateTimeField()
    outcome = models.CharField(max_length=24, default="RECEIVED")
    response = models.JSONField(default=dict, blank=True)
    attendance = models.ForeignKey(Attendance, on_delete=models.PROTECT, null=True, blank=True, related_name="device_events")
    received_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [models.UniqueConstraint(fields=("device", "event_id"), name="unique_device_attendance_event")]
        indexes = [models.Index(fields=("device", "received_at"), name="device_event_received_idx")]


class AttendanceEvent(models.Model):
    class Action(models.TextChoices):
        CHECK_IN = "CHECK_IN", "Check-in"
        CHECK_OUT = "CHECK_OUT", "Check-out"

    class Method(models.TextChoices):
        MOBILE_GPS = "MOBILE_GPS", "Mobile GPS"
        BIOMETRIC = "BIOMETRIC", "Biometric"
        MANUAL = "MANUAL", "Admin manual"

    attendance = models.ForeignKey(Attendance, on_delete=models.PROTECT, related_name="actions")
    action = models.CharField(max_length=12, choices=Action.choices)
    method = models.CharField(max_length=16, choices=Method.choices)
    actor = models.ForeignKey("accounts.User", on_delete=models.PROTECT, related_name="attendance_actions", null=True, blank=True)
    device = models.ForeignKey("devices.Device", on_delete=models.PROTECT, related_name="attendance_actions", null=True, blank=True)
    device_event = models.ForeignKey(DeviceAttendanceEvent, on_delete=models.PROTECT, related_name="actions", null=True, blank=True)
    occurred_at = models.DateTimeField()

    class Meta:
        ordering = ["occurred_at", "id"]


class MobileAttendanceRequest(models.Model):
    """Durable idempotency record for optional mobile punch request keys."""

    class Outcome(models.TextChoices):
        PENDING = "PENDING", "Pending"
        SUCCEEDED = "SUCCEEDED", "Succeeded"
        REJECTED = "REJECTED", "Rejected"

    key = models.CharField(max_length=128, unique=True)
    employee = models.ForeignKey(Employee, on_delete=models.PROTECT, related_name="mobile_attendance_requests")
    action = models.CharField(max_length=12, choices=AttendanceEvent.Action.choices)
    payload_fingerprint = models.CharField(max_length=64)
    outcome = models.CharField(max_length=12, choices=Outcome.choices, default=Outcome.PENDING)
    response = models.JSONField(default=dict, blank=True)
    http_status = models.PositiveSmallIntegerField(null=True, blank=True)
    attendance = models.ForeignKey(
        Attendance, on_delete=models.PROTECT, null=True, blank=True,
        related_name="mobile_requests",
    )
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["created_at", "id"]


class AttendanceAdjustment(models.Model):
    """Audited payroll-facing day classification; does not rewrite check-in evidence."""

    class Code(models.TextChoices):
        FULL_DAY = "FD", "Full Day"
        ABSENT = "A", "Absent"
        HALF_DAY = "HD", "Half Day"
        WEEK_OFF = "WO", "Week Off"

    employee = models.ForeignKey(Employee, on_delete=models.PROTECT, related_name="attendance_adjustments")
    attendance_date = models.DateField()
    code = models.CharField(max_length=2, choices=Code.choices)
    credited_working_seconds = models.PositiveIntegerField(null=True, blank=True)
    updated_by = models.ForeignKey("accounts.User", on_delete=models.PROTECT, related_name="attendance_adjustments")
    reason = models.CharField(max_length=500, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["attendance_date", "employee__employee_code"]
        constraints = [models.UniqueConstraint(fields=("employee", "attendance_date"), name="unique_attendance_adjustment_day")]
        indexes = [models.Index(fields=("attendance_date", "employee"), name="att_adjustment_date_emp_idx")]


class AttendanceAdjustmentAudit(models.Model):
    adjustment = models.ForeignKey(
        AttendanceAdjustment,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="audit_entries",
    )
    employee = models.ForeignKey(Employee, on_delete=models.PROTECT, related_name="attendance_adjustment_audits")
    attendance_date = models.DateField()
    state_choices = (*AttendanceAdjustment.Code.choices, ("LV", "Leave"))
    previous_code = models.CharField(max_length=2, choices=state_choices, null=True, blank=True)
    new_code = models.CharField(max_length=2, choices=state_choices)
    actor = models.ForeignKey("accounts.User", on_delete=models.PROTECT, related_name="attendance_adjustment_audits")
    reason = models.CharField(max_length=500, blank=True)
    changed_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-changed_at", "-id"]
        indexes = [models.Index(fields=("employee", "attendance_date"), name="att_adjust_audit_emp_day_idx")]


class AttendancePunchAudit(models.Model):
    """Append-only audit for administrator edits/additions to effective attendance punches."""

    class Operation(models.TextChoices):
        ADD = "ADD", "Add punch"
        UPDATE = "UPDATE", "Update punch"

    attendance = models.ForeignKey(Attendance, on_delete=models.PROTECT, related_name="punch_audits")
    employee = models.ForeignKey(Employee, on_delete=models.PROTECT, related_name="attendance_punch_audits")
    branch = models.ForeignKey(Branch, on_delete=models.PROTECT, related_name="attendance_punch_audits")
    attendance_date = models.DateField()
    punch_action = models.CharField(max_length=12, choices=AttendanceEvent.Action.choices)
    operation = models.CharField(max_length=8, choices=Operation.choices)
    previous_at = models.DateTimeField(null=True, blank=True)
    new_at = models.DateTimeField()
    actor = models.ForeignKey("accounts.User", on_delete=models.PROTECT, related_name="attendance_punch_audits")
    reason = models.CharField(max_length=500, blank=True)
    changed_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-changed_at", "-id"]
        indexes = [models.Index(fields=("employee", "attendance_date"), name="att_punch_audit_emp_day_idx")]


class AttendancePolicy(models.Model):
    """A policy identity assigned to exactly one organization/branch/shift/employee scope."""

    class Scope(models.TextChoices):
        ORGANIZATION = "ORGANIZATION", "Organization"
        BRANCH = "BRANCH", "Branch"
        SHIFT = "SHIFT", "Shift"
        EMPLOYEE = "EMPLOYEE", "Employee"

    class Status(models.TextChoices):
        DRAFT = "DRAFT", "Draft"
        PUBLISHED = "PUBLISHED", "Published"
        ARCHIVED = "ARCHIVED", "Archived"

    organization = models.ForeignKey(Organization, on_delete=models.PROTECT, related_name="attendance_policies")
    name = models.CharField(max_length=120)
    description = models.CharField(max_length=500, blank=True)
    status = models.CharField(max_length=12, choices=Status.choices, default=Status.DRAFT)
    archived_at = models.DateField(null=True, blank=True)
    scope = models.CharField(max_length=16, choices=Scope.choices)
    branch = models.ForeignKey(Branch, on_delete=models.PROTECT, null=True, blank=True, related_name="attendance_policies")
    shift = models.ForeignKey(Shift, on_delete=models.PROTECT, null=True, blank=True, related_name="attendance_policies")
    employee = models.ForeignKey(Employee, on_delete=models.PROTECT, null=True, blank=True, related_name="attendance_policies")
    cloned_from = models.ForeignKey("self", on_delete=models.PROTECT, null=True, blank=True, related_name="clones")
    created_by = models.ForeignKey("accounts.User", on_delete=models.PROTECT, related_name="created_attendance_policies")
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ("name", "pk")
        permissions = [
            ("manage_attendancepolicy", "Can create and edit attendance policies"),
            ("publish_attendancepolicy", "Can publish attendance policy versions"),
            ("assign_attendancepolicy", "Can assign attendance policies"),
        ]
        constraints = [
            models.CheckConstraint(
                condition=(
                    Q(scope="ORGANIZATION", branch__isnull=True, shift__isnull=True, employee__isnull=True)
                    | Q(scope="BRANCH", branch__isnull=False, shift__isnull=True, employee__isnull=True)
                    | Q(scope="SHIFT", branch__isnull=True, shift__isnull=False, employee__isnull=True)
                    | Q(scope="EMPLOYEE", branch__isnull=True, shift__isnull=True, employee__isnull=False)
                ),
                name="attendance_policy_one_scope_target",
            ),
            models.UniqueConstraint(
                fields=("organization", "name"), name="attendance_policy_name_per_org",
            ),
        ]

    def __str__(self):
        return f"{self.name} ({self.get_scope_display()})"


class AttendancePolicyVersion(models.Model):
    class Status(models.TextChoices):
        DRAFT = "DRAFT", "Draft"
        PUBLISHED = "PUBLISHED", "Published"
        ARCHIVED = "ARCHIVED", "Archived"

    policy = models.ForeignKey(AttendancePolicy, on_delete=models.PROTECT, related_name="versions")
    version = models.PositiveIntegerField()
    status = models.CharField(max_length=12, choices=Status.choices, default=Status.DRAFT)
    effective_from = models.DateField()
    effective_to = models.DateField(null=True, blank=True)
    cloned_from = models.ForeignKey("self", on_delete=models.PROTECT, null=True, blank=True, related_name="cloned_versions")
    created_by = models.ForeignKey("accounts.User", on_delete=models.PROTECT, related_name="created_attendance_policy_versions")
    published_by = models.ForeignKey("accounts.User", on_delete=models.PROTECT, null=True, blank=True, related_name="published_attendance_policy_versions")
    published_at = models.DateTimeField(null=True, blank=True)
    automatic_classification_enabled = models.BooleanField(default=False)
    full_day_threshold_type = models.CharField(max_length=12, choices=(("FIXED_HOURS", "Fixed hours"), ("PERCENTAGE", "Percentage")), null=True, blank=True)
    full_day_threshold_value = models.DecimalField(max_digits=7, decimal_places=2, null=True, blank=True)
    half_day_threshold_type = models.CharField(max_length=12, choices=(("FIXED_HOURS", "Fixed hours"), ("PERCENTAGE", "Percentage")), null=True, blank=True)
    half_day_threshold_value = models.DecimalField(max_digits=7, decimal_places=2, null=True, blank=True)
    below_half_day_status = models.CharField(max_length=8, choices=(("ABSENT", "Absent"), ("REVIEW", "Review")), default="REVIEW")
    minimum_working_minutes = models.PositiveIntegerField(null=True, blank=True)
    grace_period_enabled = models.BooleanField(default=False)
    grace_period_minutes = models.PositiveIntegerField(null=True, blank=True)
    late_calculation_method = models.CharField(max_length=32, default="SHIFT_START_TO_FIRST_CHECK_IN")
    late_duration_display = models.CharField(max_length=16, choices=(("MINUTES", "Minutes"), ("HOURS_MINUTES", "Hours and minutes")), default="MINUTES")
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ("-version", "-pk")
        constraints = [
            models.UniqueConstraint(fields=("policy", "version"), name="attendance_policy_version_unique"),
            models.CheckConstraint(
                condition=Q(effective_to__isnull=True) | Q(effective_to__gte=models.F("effective_from")),
                name="attendance_policy_version_valid_dates",
            ),
        ]

    def save(self, *args, **kwargs):
        if self.pk:
            previous = type(self).objects.filter(pk=self.pk).values(
                "status", "policy_id", "version", "effective_from", "effective_to", "created_by_id",
                "cloned_from_id", "published_by_id", "published_at",
                "automatic_classification_enabled", "full_day_threshold_type", "full_day_threshold_value",
                "half_day_threshold_type", "half_day_threshold_value", "below_half_day_status",
                "minimum_working_minutes", "grace_period_enabled", "grace_period_minutes",
                "late_calculation_method", "late_duration_display",
            ).first()
            if previous and previous["status"] != self.Status.DRAFT:
                allowed_archive = previous["status"] == self.Status.PUBLISHED and self.status == self.Status.ARCHIVED
                if not allowed_archive or any(previous[key] != getattr(self, key) for key in previous if key != "status"):
                    raise ValueError("Published attendance policy versions are immutable; create a new draft version.")
        super().save(*args, **kwargs)

    def delete(self, *args, **kwargs):
        if self.status != self.Status.DRAFT:
            raise ValueError("Published or archived attendance policy versions cannot be deleted.")
        return super().delete(*args, **kwargs)

    def __str__(self):
        return f"{self.policy.name} v{self.version}"


class AttendancePolicyAudit(models.Model):
    policy = models.ForeignKey(AttendancePolicy, on_delete=models.PROTECT, related_name="audit_entries")
    version = models.ForeignKey(AttendancePolicyVersion, on_delete=models.PROTECT, null=True, blank=True, related_name="audit_entries")
    actor = models.ForeignKey("accounts.User", on_delete=models.PROTECT, related_name="attendance_policy_audits")
    action = models.CharField(max_length=32)
    before = models.JSONField(default=dict, blank=True)
    after = models.JSONField(default=dict, blank=True)
    reason = models.CharField(max_length=500, blank=True)
    changed_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ("-changed_at", "-pk")
        indexes = [models.Index(fields=("policy", "changed_at"), name="att_policy_audit_idx")]


class AttendancePolicyBreak(models.Model):
    class BreakType(models.TextChoices):
        PAID = "PAID", "Paid"
        UNPAID = "UNPAID", "Unpaid"

    version = models.ForeignKey(AttendancePolicyVersion, on_delete=models.CASCADE, related_name="breaks")
    shift = models.ForeignKey(Shift, on_delete=models.PROTECT, null=True, blank=True, related_name="attendance_policy_breaks")
    name = models.CharField(max_length=80)
    break_type = models.CharField(max_length=8, choices=BreakType.choices)
    start_time = models.TimeField()
    end_time = models.TimeField()
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ("start_time", "pk")
        constraints = [models.CheckConstraint(condition=Q(start_time__lt=models.F("end_time")), name="attendance_policy_break_valid_time")]

    def save(self, *args, **kwargs):
        if self.version_id and self.version.status != AttendancePolicyVersion.Status.DRAFT:
            raise ValueError("Breaks on published or archived policy versions are immutable.")
        return super().save(*args, **kwargs)

    def delete(self, *args, **kwargs):
        if self.version.status != AttendancePolicyVersion.Status.DRAFT:
            raise ValueError("Breaks on published or archived policy versions are immutable.")
        return super().delete(*args, **kwargs)


class Holiday(models.Model):
    class Kind(models.TextChoices):
        PUBLIC = "PUBLIC", "Public holiday"
        FESTIVAL = "FESTIVAL", "Festival"
        OPTIONAL = "OPTIONAL", "Optional"

    organization = models.ForeignKey(Organization, on_delete=models.PROTECT, related_name="attendance_holidays")
    branch = models.ForeignKey(Branch, null=True, blank=True, on_delete=models.PROTECT, related_name="attendance_holidays")
    holiday_date = models.DateField()
    name = models.CharField(max_length=120)
    kind = models.CharField(max_length=12, choices=Kind.choices, default=Kind.PUBLIC)
    is_optional = models.BooleanField(default=False)
    work_allowed = models.BooleanField(default=True)
    overtime_eligible = models.BooleanField(default=False)
    comp_off_eligible = models.BooleanField(default=False)
    comp_off_expiry_days = models.PositiveSmallIntegerField(default=90)
    created_by = models.ForeignKey("accounts.User", on_delete=models.PROTECT, related_name="created_attendance_holidays")
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ("holiday_date", "name", "pk")
        constraints = [
            models.UniqueConstraint(fields=("organization", "holiday_date", "name"), condition=Q(branch__isnull=True), name="holiday_org_date_name_unique"),
            models.UniqueConstraint(fields=("branch", "holiday_date", "name"), condition=Q(branch__isnull=False), name="holiday_branch_date_name_unique"),
        ]
        indexes = [models.Index(fields=("organization", "holiday_date"), name="holiday_org_date_idx")]


class CompOffCredit(models.Model):
    class Status(models.TextChoices):
        PENDING = "PENDING", "Pending approval"
        APPROVED = "APPROVED", "Approved"
        REJECTED = "REJECTED", "Rejected"
        EXPIRED = "EXPIRED", "Expired"

    employee = models.ForeignKey(Employee, on_delete=models.PROTECT, related_name="comp_off_credits")
    holiday = models.ForeignKey(Holiday, on_delete=models.PROTECT, related_name="comp_off_credits")
    worked_date = models.DateField()
    expires_on = models.DateField()
    status = models.CharField(max_length=10, choices=Status.choices, default=Status.PENDING)
    reviewed_by = models.ForeignKey("accounts.User", null=True, blank=True, on_delete=models.PROTECT, related_name="reviewed_comp_off_credits")
    reviewed_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [models.UniqueConstraint(fields=("employee", "holiday", "worked_date"), name="comp_off_credit_idempotency")]
        indexes = [models.Index(fields=("employee", "status", "expires_on"), name="comp_off_credit_status_idx")]


class HistoricalRecalculation(models.Model):
    class Status(models.TextChoices):
        PREVIEWED = "PREVIEWED", "Previewed"
        APPROVED = "APPROVED", "Approved"
        BLOCKED = "BLOCKED", "Blocked by payroll integration"

    requested_by = models.ForeignKey("accounts.User", on_delete=models.PROTECT, related_name="attendance_recalculations")
    organization = models.ForeignKey(Organization, on_delete=models.PROTECT, related_name="attendance_recalculations")
    branch = models.ForeignKey(Branch, null=True, blank=True, on_delete=models.PROTECT, related_name="attendance_recalculations")
    employee = models.ForeignKey(Employee, null=True, blank=True, on_delete=models.PROTECT, related_name="attendance_recalculations")
    start_date = models.DateField()
    end_date = models.DateField()
    reason = models.CharField(max_length=500)
    status = models.CharField(max_length=40, choices=Status.choices, default=Status.PREVIEWED)
    preview = models.JSONField(default=list)
    approved_by = models.ForeignKey("accounts.User", null=True, blank=True, on_delete=models.PROTECT, related_name="approved_attendance_recalculations")
    approved_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ("-created_at", "-pk")


class HistoricalRecalculationAudit(models.Model):
    recalculation = models.ForeignKey(HistoricalRecalculation, on_delete=models.PROTECT, related_name="audit_entries")
    actor = models.ForeignKey("accounts.User", on_delete=models.PROTECT, related_name="attendance_recalculation_audits")
    action = models.CharField(max_length=24)
    details = models.JSONField(default=dict, blank=True)
    changed_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ("-changed_at", "-pk")
