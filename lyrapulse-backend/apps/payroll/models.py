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
    pf_wage_basis = models.CharField(max_length=20, blank=True, choices=(('MONTHLY_SALARY', 'Monthly salary'), ('BASIC_SALARY', 'Basic salary')))
    esic_wage_basis = models.CharField(max_length=20, blank=True, choices=(('MONTHLY_SALARY', 'Monthly salary'), ('BASIC_SALARY', 'Basic salary')))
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


class PayrollSettings(models.Model):
    """Persisted organization payroll basis. Values are versioned into each calculated run."""
    class PayableDaysBasis(models.TextChoices):
        FIXED_30 = "FIXED_30", "Fixed 30 days"
        CALENDAR = "CALENDAR", "Calendar days in month"

    organization = models.OneToOneField("organizations.Organization", on_delete=models.PROTECT, related_name="payroll_settings")
    payable_days_basis = models.CharField(max_length=16, choices=PayableDaysBasis.choices, default=PayableDaysBasis.FIXED_30)
    rounding_precision = models.PositiveSmallIntegerField(default=2)
    leave_type_mappings = models.JSONField(default=dict, blank=True, help_text="Maps existing LeaveRequest.leave_type labels to PAID or UNPAID.")
    updated_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True)
    updated_at = models.DateTimeField(auto_now=True)


class PayrollRun(models.Model):
    class Status(models.TextChoices):
        DRAFT = "DRAFT", "Draft"
        PROCESSING = "PROCESSING", "Processing"
        CALCULATED = "CALCULATED", "Calculated"
        UNDER_REVIEW = "UNDER_REVIEW", "Under Review"
        FINALIZED = "FINALIZED", "Finalized"
        CANCELLED = "CANCELLED", "Cancelled"

    organization = models.ForeignKey("organizations.Organization", on_delete=models.PROTECT, related_name="payroll_runs")
    branch = models.ForeignKey("branches.Branch", on_delete=models.PROTECT, null=True, blank=True, related_name="payroll_runs")
    payroll_group = models.ForeignKey(PayrollGroup, on_delete=models.PROTECT, related_name="runs")
    month = models.PositiveSmallIntegerField(validators=[MinValueValidator(1), MaxValueValidator(12)])
    year = models.PositiveSmallIntegerField(validators=[MinValueValidator(2000), MaxValueValidator(9999)])
    start_date = models.DateField()
    end_date = models.DateField()
    status = models.CharField(max_length=16, choices=Status.choices, default=Status.DRAFT)
    config_snapshot = models.JSONField(default=dict, blank=True)
    total_employees = models.PositiveIntegerField(default=0)
    total_gross_earnings = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    total_deductions = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    total_to_pay = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    revision = models.PositiveIntegerField(default=0)
    created_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.PROTECT, related_name="created_payroll_runs")
    calculated_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True, related_name="calculated_payroll_runs")
    finalized_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.PROTECT, null=True, blank=True, related_name="finalized_payroll_runs")
    calculated_at = models.DateTimeField(null=True, blank=True)
    finalized_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ("-year", "-month", "-id")
        permissions = [("finalize_payroll", "Can finalize payroll runs")]
        constraints = [
            models.UniqueConstraint(fields=("organization", "branch", "payroll_group", "start_date", "end_date"), name="payroll_run_scope_dates_uniq"),
            models.UniqueConstraint(fields=("organization", "payroll_group", "start_date", "end_date"), condition=Q(branch__isnull=True), name="payroll_run_org_dates_no_branch_uniq"),
            models.CheckConstraint(condition=Q(end_date__gte=models.F("start_date")), name="payroll_run_date_order"),
        ]


class PayrollRecord(models.Model):
    run = models.ForeignKey(PayrollRun, on_delete=models.PROTECT, related_name="records")
    employee = models.ForeignKey("employees.Employee", on_delete=models.PROTECT, related_name="payroll_records")
    employee_code = models.CharField(max_length=30)
    employee_name = models.CharField(max_length=200)
    department = models.CharField(max_length=150, blank=True)
    designation = models.CharField(max_length=150, blank=True)
    attendance_breakdown = models.JSONField(default=dict, blank=True)
    earnings_breakdown = models.JSONField(default=dict, blank=True)
    deductions_breakdown = models.JSONField(default=dict, blank=True)
    warnings = models.JSONField(default=list, blank=True)
    full_days = models.DecimalField(max_digits=7, decimal_places=2, default=Decimal("0"))
    half_days = models.DecimalField(max_digits=7, decimal_places=2, default=Decimal("0"))
    off_days = models.DecimalField(max_digits=7, decimal_places=2, default=Decimal("0"))
    paid_leave = models.DecimalField(max_digits=7, decimal_places=2, default=Decimal("0"))
    unpaid_leave = models.DecimalField(max_digits=7, decimal_places=2, default=Decimal("0"))
    paid_days = models.DecimalField(max_digits=7, decimal_places=2, default=Decimal("0"))
    unpaid_days = models.DecimalField(max_digits=7, decimal_places=2, default=Decimal("0"))
    eligible_hours = models.DecimalField(max_digits=10, decimal_places=2, default=Decimal("0"))
    daily_wage = models.DecimalField(max_digits=14, decimal_places=2, null=True, blank=True)
    gross_wages = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    earned_wages = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    other_earnings = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    overtime = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    extras = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    gross_earnings = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    employee_pf = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    employee_esic = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    employer_pf = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    employer_esic = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    total_employee_compliance = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    total_employer_compliance = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    total_deductions = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    loan_advance = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    arrears = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    round_off = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    to_pay = models.DecimalField(max_digits=14, decimal_places=2, default=Decimal("0"))
    reviewed = models.BooleanField(default=False)
    finalized_snapshot = models.JSONField(default=dict, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [models.UniqueConstraint(fields=("run", "employee"), name="payroll_record_employee_run_uniq")]
        ordering = ("employee_code", "id")


class PayrollAdjustment(models.Model):
    class Kind(models.TextChoices):
        EARNING = "EARNING", "Earning"
        DEDUCTION = "DEDUCTION", "Deduction"
        LOAN_ADVANCE = "LOAN_ADVANCE", "Loan / Advance"
        ARREARS = "ARREARS", "Arrears"
        ROUND_OFF = "ROUND_OFF", "Round Off"

    class Status(models.TextChoices):
        PENDING = "PENDING", "Pending approval"
        APPROVED = "APPROVED", "Approved"
        REJECTED = "REJECTED", "Rejected"

    record = models.ForeignKey(PayrollRecord, on_delete=models.PROTECT, related_name="adjustments")
    kind = models.CharField(max_length=20, choices=Kind.choices)
    component_name = models.CharField(max_length=100, blank=True)
    amount = models.DecimalField(max_digits=14, decimal_places=2)
    reason = models.CharField(max_length=500)
    status = models.CharField(max_length=12, choices=Status.choices, default=Status.PENDING)
    created_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.PROTECT, related_name="payroll_adjustments_created")
    reviewed_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.PROTECT, null=True, blank=True, related_name="payroll_adjustments_reviewed")
    created_at = models.DateTimeField(auto_now_add=True)
    reviewed_at = models.DateTimeField(null=True, blank=True)


class PayrollAudit(models.Model):
    run = models.ForeignKey(PayrollRun, on_delete=models.PROTECT, related_name="audit_entries")
    actor = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.PROTECT)
    action = models.CharField(max_length=32)
    details = models.JSONField(default=dict, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
