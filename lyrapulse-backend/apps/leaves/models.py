from decimal import Decimal

from django.conf import settings
from django.core.exceptions import ValidationError
from django.db import models


class LeaveRequest(models.Model):
    class Status(models.TextChoices):
        PENDING = "PENDING", "Pending"
        APPROVED = "APPROVED", "Approved"
        REJECTED = "REJECTED", "Rejected"
        WITHDRAWN = "WITHDRAWN", "Withdrawn"

    employee = models.ForeignKey("employees.Employee", on_delete=models.PROTECT, related_name="leave_requests")
    branch = models.ForeignKey("branches.Branch", on_delete=models.PROTECT, related_name="leave_requests")
    leave_type = models.CharField(max_length=40)
    start_date = models.DateField()
    end_date = models.DateField()
    duration = models.CharField(max_length=20, choices=(("FULL_DAY", "Full Day"), ("HALF_DAY", "Half Day")))
    total_days = models.DecimalField(max_digits=6, decimal_places=1, default=Decimal("1.0"))
    reason = models.TextField()
    status = models.CharField(max_length=12, choices=Status.choices, default=Status.PENDING)
    applied_at = models.DateTimeField(auto_now_add=True)
    reviewed_by = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.PROTECT, related_name="reviewed_leave_requests")
    reviewed_at = models.DateTimeField(null=True, blank=True)
    review_note = models.TextField(blank=True)
    withdrawn_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ["-applied_at", "-pk"]

    def clean(self):
        if self.end_date < self.start_date:
            raise ValidationError({"end_date": "End date must be on or after start date."})
        days = (self.end_date - self.start_date).days + 1
        if self.duration == "HALF_DAY" and days != 1:
            raise ValidationError({"duration": "Half-day leave must cover exactly one date."})
        self.total_days = Decimal("0.5") if self.duration == "HALF_DAY" else Decimal(days)

    def __str__(self):
        return f"{self.employee.employee_code} {self.start_date} {self.status}"
