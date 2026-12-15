from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):
    dependencies = [
        ("employees", "0004_employee_location_and_auto_punch_permissions"),
        ("payroll", "0001_initial"),
    ]

    operations = [
        # Remove the legacy global UNIQUE constraint on name without dropping the table.
        migrations.SeparateDatabaseAndState(
            database_operations=[migrations.AlterField(
                model_name="payrollgroup", name="name", field=models.CharField(max_length=150),
            )],
            state_operations=[
                migrations.AlterField(
                    model_name="employee", name="payroll_group",
                    field=models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.PROTECT, related_name="employees", to="payroll.payrollgroup"),
                ),
                migrations.DeleteModel(name="PayrollGroup"),
            ],
        ),
    ]
