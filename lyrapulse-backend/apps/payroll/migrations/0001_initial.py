from django.conf import settings
import django.db.models.deletion
from django.db import migrations, models
from django.utils import timezone


class Migration(migrations.Migration):
    initial = True

    dependencies = [
        ("branches", "0003_branch_attendance_location_validation"),
        ("employees", "0004_employee_location_and_auto_punch_permissions"),
        ("organizations", "0001_initial"),
        migrations.swappable_dependency(settings.AUTH_USER_MODEL),
    ]

    operations = [
        # The former employees.PayrollGroup table already exists; take ownership of its
        # model state without dropping/recreating the table or losing its assignments.
        migrations.SeparateDatabaseAndState(
            database_operations=[],
            state_operations=[migrations.CreateModel(
                name="PayrollGroup",
                fields=[
                    ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                    ("name", models.CharField(max_length=150)),
                    ("is_active", models.BooleanField(default=True)),
                ],
                options={"db_table": "employees_payrollgroup", "ordering": ["name", "id"], "permissions": [("assign_payrollgroup", "Can assign employees to payroll groups")]},
            )],
        ),
        migrations.AddField(model_name="payrollgroup", name="organization", field=models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.PROTECT, related_name="payroll_groups", to="organizations.organization")),
        migrations.AddField(model_name="payrollgroup", name="branch", field=models.ForeignKey(blank=True, help_text="Leave empty to make this group available across the organization.", null=True, on_delete=django.db.models.deletion.PROTECT, related_name="payroll_groups", to="branches.branch")),
        migrations.AddField(model_name="payrollgroup", name="code", field=models.CharField(blank=True, default="", max_length=30)),
        migrations.AddField(model_name="payrollgroup", name="payroll_type", field=models.CharField(choices=[("MONTHLY_COMPLIANCE", "Monthly Payroll (With Compliance)"), ("MONTHLY_NO_COMPLIANCE", "Monthly Payroll (No Compliance)"), ("HOURLY", "Hourly Payroll")], default="MONTHLY_NO_COMPLIANCE", max_length=32)),
        migrations.AddField(model_name="payrollgroup", name="description", field=models.TextField(blank=True)),
        migrations.AddField(model_name="payrollgroup", name="salary_frequency", field=models.CharField(choices=[("MONTHLY", "Monthly"), ("HOURLY", "Hourly")], default="MONTHLY", max_length=10)),
        migrations.AddField(model_name="payrollgroup", name="attendance_based_salary", field=models.BooleanField(default=True)),
        migrations.AddField(model_name="payrollgroup", name="pf_applicable", field=models.BooleanField(default=False)),
        migrations.AddField(model_name="payrollgroup", name="esic_applicable", field=models.BooleanField(default=False)),
        migrations.AddField(model_name="payrollgroup", name="pf_employee_rate", field=models.DecimalField(blank=True, decimal_places=2, max_digits=5, null=True)),
        migrations.AddField(model_name="payrollgroup", name="pf_employer_rate", field=models.DecimalField(blank=True, decimal_places=2, max_digits=5, null=True)),
        migrations.AddField(model_name="payrollgroup", name="esic_employee_rate", field=models.DecimalField(blank=True, decimal_places=2, max_digits=5, null=True)),
        migrations.AddField(model_name="payrollgroup", name="esic_employer_rate", field=models.DecimalField(blank=True, decimal_places=2, max_digits=5, null=True)),
        migrations.AddField(model_name="payrollgroup", name="hourly_rate", field=models.DecimalField(blank=True, decimal_places=2, max_digits=12, null=True)),
        migrations.AddField(model_name="payrollgroup", name="overtime_enabled", field=models.BooleanField(default=False)),
        migrations.AddField(model_name="payrollgroup", name="overtime_multiplier", field=models.DecimalField(blank=True, decimal_places=2, max_digits=5, null=True)),
        migrations.AddField(model_name="payrollgroup", name="created_at", field=models.DateTimeField(auto_now_add=True, default=timezone.now), preserve_default=False),
        migrations.AddField(model_name="payrollgroup", name="updated_at", field=models.DateTimeField(auto_now=True, default=timezone.now), preserve_default=False),
        migrations.AddField(model_name="payrollgroup", name="created_by", field=models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.SET_NULL, related_name="created_payroll_groups", to=settings.AUTH_USER_MODEL)),
        migrations.AddField(model_name="payrollgroup", name="updated_by", field=models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.SET_NULL, related_name="updated_payroll_groups", to=settings.AUTH_USER_MODEL)),
    ]
