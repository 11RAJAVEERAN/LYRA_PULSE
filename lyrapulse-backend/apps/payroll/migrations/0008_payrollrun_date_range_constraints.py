from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [("payroll", "0007_payrollsettings_leave_type_mappings")]
    operations = [
        migrations.RemoveConstraint(model_name="payrollrun", name="payroll_run_scope_period_uniq"),
        migrations.RemoveConstraint(model_name="payrollrun", name="payroll_run_org_period_no_branch_uniq"),
        migrations.AddConstraint(model_name="payrollrun", constraint=models.UniqueConstraint(
            fields=("organization", "branch", "payroll_group", "start_date", "end_date"), name="payroll_run_scope_dates_uniq")),
        migrations.AddConstraint(model_name="payrollrun", constraint=models.UniqueConstraint(
            fields=("organization", "payroll_group", "start_date", "end_date"), condition=models.Q(branch__isnull=True),
            name="payroll_run_org_dates_no_branch_uniq")),
    ]
