from django.apps import AppConfig


class AttendanceConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.attendance"

    def ready(self):
        from django.db.models.signals import post_migrate

        def sync_policy_role_permissions(**kwargs):
            from apps.accounts.services.role_permissions import sync_existing_role_groups

            sync_existing_role_groups()

        post_migrate.connect(
            sync_policy_role_permissions,
            sender=self,
            dispatch_uid="attendance.sync_policy_role_permissions",
        )
