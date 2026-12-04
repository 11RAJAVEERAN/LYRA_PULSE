from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [("attendance", "0009_attendancepolicy_rules_and_breaks")]

    operations = [
        migrations.AlterField(
            model_name="attendancepolicyversion",
            name="late_duration_display",
            field=models.CharField(
                choices=[("MINUTES", "Minutes"), ("HOURS_MINUTES", "Hours and minutes")],
                default="MINUTES",
                max_length=16,
            ),
        ),
    ]
