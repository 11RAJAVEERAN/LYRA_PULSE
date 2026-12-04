import django.db.models.deletion
from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [("attendance", "0008_attendancepolicy_attendancepolicyversion_and_more"), ("shifts", "0001_initial")]

    operations = [
        migrations.AddField("attendancepolicyversion", "automatic_classification_enabled", models.BooleanField(default=False)),
        migrations.AddField("attendancepolicyversion", "full_day_threshold_type", models.CharField(blank=True, choices=[("FIXED_HOURS", "Fixed hours"), ("PERCENTAGE", "Percentage")], max_length=12, null=True)),
        migrations.AddField("attendancepolicyversion", "full_day_threshold_value", models.DecimalField(blank=True, decimal_places=2, max_digits=7, null=True)),
        migrations.AddField("attendancepolicyversion", "half_day_threshold_type", models.CharField(blank=True, choices=[("FIXED_HOURS", "Fixed hours"), ("PERCENTAGE", "Percentage")], max_length=12, null=True)),
        migrations.AddField("attendancepolicyversion", "half_day_threshold_value", models.DecimalField(blank=True, decimal_places=2, max_digits=7, null=True)),
        migrations.AddField("attendancepolicyversion", "below_half_day_status", models.CharField(choices=[("ABSENT", "Absent"), ("REVIEW", "Review")], default="REVIEW", max_length=8)),
        migrations.AddField("attendancepolicyversion", "minimum_working_minutes", models.PositiveIntegerField(blank=True, null=True)),
        migrations.AddField("attendancepolicyversion", "grace_period_enabled", models.BooleanField(default=False)),
        migrations.AddField("attendancepolicyversion", "grace_period_minutes", models.PositiveIntegerField(blank=True, null=True)),
        migrations.AddField("attendancepolicyversion", "late_calculation_method", models.CharField(default="SHIFT_START_TO_FIRST_CHECK_IN", max_length=32)),
        migrations.AddField("attendancepolicyversion", "late_duration_display", models.CharField(choices=[("MINUTES", "Minutes"), ("HOURS_MINUTES", "Hours and minutes")], default="MINUTES", max_length=12)),
        migrations.CreateModel(
            name="AttendancePolicyBreak",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("name", models.CharField(max_length=80)),
                ("break_type", models.CharField(choices=[("PAID", "Paid"), ("UNPAID", "Unpaid")], max_length=8)),
                ("start_time", models.TimeField()),
                ("end_time", models.TimeField()),
                ("is_active", models.BooleanField(default=True)),
                ("created_at", models.DateTimeField(auto_now_add=True)),
                ("updated_at", models.DateTimeField(auto_now=True)),
                ("shift", models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.PROTECT, related_name="attendance_policy_breaks", to="shifts.shift")),
                ("version", models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name="breaks", to="attendance.attendancepolicyversion")),
            ],
            options={"ordering": ("start_time", "pk")},
        ),
        migrations.AddConstraint("attendancepolicybreak", models.CheckConstraint(condition=models.Q(("start_time__lt", models.F("end_time"))), name="attendance_policy_break_valid_time")),
    ]
