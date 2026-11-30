from django.conf import settings
from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):
    dependencies = [
        ("attendance", "0006_alter_attendance_check_in_photo_and_more"),
        migrations.swappable_dependency(settings.AUTH_USER_MODEL),
    ]

    operations = [
        migrations.CreateModel(
            name="AttendancePunchAudit",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("attendance_date", models.DateField()),
                ("punch_action", models.CharField(choices=[("CHECK_IN", "Check-in"), ("CHECK_OUT", "Check-out")], max_length=12)),
                ("operation", models.CharField(choices=[("ADD", "Add punch"), ("UPDATE", "Update punch")], max_length=8)),
                ("previous_at", models.DateTimeField(blank=True, null=True)),
                ("new_at", models.DateTimeField()),
                ("reason", models.CharField(blank=True, max_length=500)),
                ("changed_at", models.DateTimeField(auto_now_add=True)),
                ("actor", models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name="attendance_punch_audits", to=settings.AUTH_USER_MODEL)),
                ("attendance", models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name="punch_audits", to="attendance.attendance")),
                ("branch", models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name="attendance_punch_audits", to="branches.branch")),
                ("employee", models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name="attendance_punch_audits", to="employees.employee")),
            ],
            options={"ordering": ["-changed_at", "-id"]},
        ),
        migrations.AddIndex(
            model_name="attendancepunchaudit",
            index=models.Index(fields=["employee", "attendance_date"], name="att_punch_audit_emp_day_idx"),
        ),
    ]
