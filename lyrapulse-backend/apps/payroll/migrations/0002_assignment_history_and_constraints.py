import django.db.models.deletion
from django.conf import settings
from django.db import migrations, models
from django.db.models import Q


def backfill_legacy_group_codes(apps, schema_editor):
    PayrollGroup = apps.get_model("payroll", "PayrollGroup")
    Employee = apps.get_model("employees", "Employee")
    db = schema_editor.connection.alias
    for group in PayrollGroup.objects.using(db).all().iterator():
        group.code = f"LEGACY-{group.pk}"
        assigned = list(Employee.objects.using(db).filter(payroll_group_id=group.pk).select_related("branch").only("branch_id", "branch__organization_id", "salary_type"))
        salaries = {employee.salary_type for employee in assigned}
        organization_ids = {employee.branch.organization_id if employee.branch_id else None for employee in assigned}
        branch_ids = {employee.branch_id for employee in assigned}
        # Scope legacy groups when all their current assignments unambiguously point at one company.
        # Mixed-company or unassigned legacy masters stay platform-only for manual review.
        if assigned and len(organization_ids) == 1 and None not in organization_ids:
            group.organization_id = next(iter(organization_ids))
            group.branch_id = next(iter(branch_ids)) if len(branch_ids) == 1 and None not in branch_ids else None
        if salaries and salaries <= {"HOURLY"}:
            group.payroll_type = "HOURLY"
            group.salary_frequency = "HOURLY"
        elif "COMPLIANCE" in salaries:
            group.payroll_type = "MONTHLY_COMPLIANCE"
            group.salary_frequency = "MONTHLY"
        else:
            # No legacy setting asserted legal exemption; it remains an unscoped legacy group.
            group.payroll_type = "MONTHLY_NO_COMPLIANCE"
            group.salary_frequency = "MONTHLY"
        group.save(using=db, update_fields=("code", "payroll_type", "salary_frequency", "organization", "branch"))


def backfill_current_assignments(apps, schema_editor):
    Employee = apps.get_model("employees", "Employee")
    Assignment = apps.get_model("payroll", "PayrollGroupAssignment")
    db = schema_editor.connection.alias
    batch = []
    for employee in Employee.objects.using(db).select_related("branch").exclude(payroll_group_id__isnull=True).iterator():
        organization_id = employee.branch.organization_id if employee.branch_id else None
        batch.append(Assignment(
            organization_id=organization_id,
            branch_id=employee.branch_id,
            employee_id=employee.pk,
            payroll_group_id=employee.payroll_group_id,
        ))
        if len(batch) >= 500:
            Assignment.objects.using(db).bulk_create(batch)
            batch = []
    if batch:
        Assignment.objects.using(db).bulk_create(batch)


class Migration(migrations.Migration):
    dependencies = [
        ("employees", "0005_alter_employee_payroll_group_delete_payrollgroup"),
        ("payroll", "0001_initial"),
        ("organizations", "0001_initial"),
    ]

    operations = [
        migrations.RunPython(backfill_legacy_group_codes, migrations.RunPython.noop),
        migrations.CreateModel(
            name="PayrollGroupAssignment",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("assigned_at", models.DateTimeField(auto_now_add=True)),
                ("ended_at", models.DateTimeField(blank=True, null=True)),
                ("assigned_by", models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.SET_NULL, related_name="payroll_group_assignments_made", to=settings.AUTH_USER_MODEL)),
                ("branch", models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.PROTECT, related_name="payroll_group_assignments", to="branches.branch")),
                ("employee", models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name="payroll_group_assignments", to="employees.employee")),
                ("ended_by", models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.SET_NULL, related_name="payroll_group_assignments_ended", to=settings.AUTH_USER_MODEL)),
                ("organization", models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.PROTECT, related_name="payroll_group_assignments", to="organizations.organization")),
                ("payroll_group", models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name="assignments", to="payroll.payrollgroup")),
            ],
            options={"ordering": ["-assigned_at", "-id"]},
        ),
        migrations.RunPython(backfill_current_assignments, migrations.RunPython.noop),
        migrations.AlterField(model_name="payrollgroup", name="code", field=models.CharField(max_length=30)),
        migrations.AddConstraint(model_name="payrollgroup", constraint=models.CheckConstraint(condition=Q(branch__isnull=True) | Q(organization__isnull=False), name="payroll_group_branch_has_org")),
        migrations.AddConstraint(model_name="payrollgroup", constraint=models.CheckConstraint(condition=Q(payroll_type="HOURLY", salary_frequency="HOURLY") | (~Q(payroll_type="HOURLY") & Q(salary_frequency="MONTHLY")), name="payroll_group_frequency_matches_type")),
        migrations.AddConstraint(model_name="payrollgroup", constraint=models.UniqueConstraint(fields=("branch", "code"), condition=Q(branch__isnull=False), name="payroll_group_branch_code_uniq")),
        migrations.AddConstraint(model_name="payrollgroup", constraint=models.UniqueConstraint(fields=("organization", "code"), condition=Q(organization__isnull=False, branch__isnull=True), name="payroll_group_org_code_uniq")),
        migrations.AddConstraint(model_name="payrollgroup", constraint=models.UniqueConstraint(fields=("code",), condition=Q(organization__isnull=True, branch__isnull=True), name="payroll_group_legacy_code_uniq")),
        migrations.AddConstraint(model_name="payrollgroup", constraint=models.UniqueConstraint(fields=("branch", "name"), condition=Q(branch__isnull=False), name="payroll_group_branch_name_uniq")),
        migrations.AddConstraint(model_name="payrollgroup", constraint=models.UniqueConstraint(fields=("organization", "name"), condition=Q(organization__isnull=False, branch__isnull=True), name="payroll_group_org_name_uniq")),
        migrations.AddConstraint(model_name="payrollgroup", constraint=models.UniqueConstraint(fields=("name",), condition=Q(organization__isnull=True, branch__isnull=True), name="payroll_group_legacy_name_uniq")),
        migrations.AddIndex(model_name="payrollgroupassignment", index=models.Index(fields=["employee", "-assigned_at"], name="payroll_assign_emp_time_idx")),
        migrations.AddIndex(model_name="payrollgroupassignment", index=models.Index(fields=["payroll_group", "-assigned_at"], name="payroll_assign_group_time_idx")),
        migrations.AddConstraint(model_name="payrollgroupassignment", constraint=models.UniqueConstraint(condition=Q(ended_at__isnull=True), fields=("employee",), name="payroll_one_current_group_per_employee")),
        migrations.AddConstraint(model_name="payrollgroupassignment", constraint=models.CheckConstraint(condition=Q(ended_at__isnull=True) | Q(ended_at__gte=models.F("assigned_at")), name="payroll_assignment_end_after_start")),
    ]
