from decimal import Decimal

from django.conf import settings
from django.core.exceptions import ValidationError
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models
from django.db.models import Q


class PayrollGroup(models.Model):
    class Type(models.TextChoices):
        MONTHLY_COMPLIANCE = "MONTHLY_COMPLIANCE", "Monthly Payroll (With Compliance)"
        MONTHLY_NO_COMPLIANCE = "MONTHLY_NO_COMPLIANCE", "Monthly Payroll (No Compliance)"
        HOURLY = "HOURLY", "Hourly Payroll"

    class SalaryFrequency(models.TextChoices):
        MONTHLY = "MONTHLY", "Monthly"
        HOURLY = "HOURLY", "Hourly"

    # organization is nullable only for legacy groups imported from the old employee master.
    # API-created groups always require an organization; unscoped legacy groups are platform-only.
    organization = models.ForeignKey(
        "organizations.Organization", on_delete=models.PROTECT, related_name="payroll_groups",
        null=True, blank=True,
    )
    branch = models.ForeignKey(
        "branches.Branch", on_delete=models.PROTECT, related_name="payroll_groups",
        null=True, blank=True, help_text="Leave empty to make this group available across the organization.",
    )
    name = models.CharField(max_length=150)
    code = models.CharField(max_length=30)
    payroll_type = models.CharField(max_length=32, choices=Type.choices, default=Type.MONTHLY_NO_COMPLIANCE)
    description = models.TextField(blank=True)
    salary_frequency = models.CharField(max_length=10, choices=SalaryFrequency.choices, default=SalaryFrequency.MONTHLY)
    attendance_based_salary = models.BooleanField(default=True)
    pf_applicable = models.BooleanField(default=False)
    esic_applicable = models.BooleanField(default=False)
    pf_employee_rate = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True, validators=[MinValueValidator(Decimal("0.01")), MaxValueValidator(Decimal("100"))])
    pf_employer_rate = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True, validators=[MinValueValidator(Decimal("0.01")), MaxValueValidator(Decimal("100"))])
    esic_employee_rate = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True, validators=[MinValueValidator(Decimal("0.01")), MaxValueValidator(Decimal("100"))])
    esic_employer_rate = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True, validators=[MinValueValidator(Decimal("0.01")), MaxValueValidator(Decimal("100"))])
    hourly_rate = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True, validators=[MinValueValidator(Decimal("0.01"))])
    overtime_enabled = models.BooleanField(default=False)
    overtime_multiplier = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True, validators=[MinValueValidator(Decimal("0.01"))])
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, related_name="created_payroll_groups",
        null=True, blank=True,
    )
    updated_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, related_name="updated_payroll_groups",
        null=True, blank=True,
    )

    class Meta:
        db_table = "employees_payrollgroup"  # preserve the existing payroll group table and employee FK
        ordering = ["name", "id"]
        permissions = [("assign_payrollgroup", "Can assign employees to payroll groups")]
        constraints = [
            models.CheckConstraint(condition=Q(branch__isnull=True) | Q(organization__isnull=False), name="payroll_group_branch_has_org"),
            models.CheckConstraint(
                condition=(Q(payroll_type="HOURLY", salary_frequency="HOURLY")
                           | (~Q(payroll_type="HOURLY") & Q(salary_frequency="MONTHLY"))),
                name="payroll_group_frequency_matches_type",
            ),
            models.UniqueConstraint(fields=("branch", "code"), condition=Q(branch__isnull=False), name="payroll_group_branch_code_uniq"),
            models.UniqueConstraint(fields=("organization", "code"), condition=Q(organization__isnull=False, branch__isnull=True), name="payroll_group_org_code_uniq"),
            models.UniqueConstraint(fields=("code",), condition=Q(organization__isnull=True, branch__isnull=True), name="payroll_group_legacy_code_uniq"),
            models.UniqueConstraint(fields=("branch", "name"), condition=Q(branch__isnull=False), name="payroll_group_branch_name_uniq"),
            models.UniqueConstraint(fields=("organization", "name"), condition=Q(organization__isnull=False, branch__isnull=True), name="payroll_group_org_name_uniq"),
            models.UniqueConstraint(fields=("name",), condition=Q(organization__isnull=True, branch__isnull=True), name="payroll_group_legacy_name_uniq"),
        ]

    def clean(self):
        super().clean()
        if self.branch_id and self.organization_id != self.branch.organization_id:
            raise ValidationError({"branch": "The selected branch must belong to the selected organization."})
        if self.payroll_type == self.Type.HOURLY and self.hourly_rate is not None and self.hourly_rate <= 0:
            raise ValidationError({"hourly_rate": "Hourly rate must be greater than zero."})

    def __str__(self):
        return f"{self.name} ({self.code})"


class PayrollGroupAssignment(models.Model):
    """Append-only employee assignment history; a null ended_at marks the current assignment."""
    organization = models.ForeignKey(
        "organizations.Organization", on_delete=models.PROTECT, related_name="payroll_group_assignments",
        null=True, blank=True,
    )
    branch = models.ForeignKey(
        "branches.Branch", on_delete=models.PROTECT, related_name="payroll_group_assignments",
        null=True, blank=True,
    )
    employee = models.ForeignKey("employees.Employee", on_delete=models.PROTECT, related_name="payroll_group_assignments")
    payroll_group = models.ForeignKey(PayrollGroup, on_delete=models.PROTECT, related_name="assignments")
    assigned_at = models.DateTimeField(auto_now_add=True)
    ended_at = models.DateTimeField(null=True, blank=True)
    assigned_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, related_name="payroll_group_assignments_made",
        null=True, blank=True,
    )
    ended_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, related_name="payroll_group_assignments_ended",
        null=True, blank=True,
    )

    class Meta:
        ordering = ["-assigned_at", "-id"]
        indexes = [
            models.Index(fields=("employee", "-assigned_at"), name="payroll_assign_emp_time_idx"),
            models.Index(fields=("payroll_group", "-assigned_at"), name="payroll_assign_group_time_idx"),
        ]
        constraints = [
            models.UniqueConstraint(fields=("employee",), condition=Q(ended_at__isnull=True), name="payroll_one_current_group_per_employee"),
            models.CheckConstraint(condition=Q(ended_at__isnull=True) | Q(ended_at__gte=models.F("assigned_at")), name="payroll_assignment_end_after_start"),
        ]

    def __str__(self):
        return f"{self.employee_id} → {self.payroll_group_id}"
