from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [("employees", "0005_alter_employee_payroll_group_delete_payrollgroup")]
    operations = [migrations.AddField(
        model_name="employee", name="relieving_date",
        field=models.DateField(blank=True, null=True, help_text="Last employed date, inclusive."),
    )]
