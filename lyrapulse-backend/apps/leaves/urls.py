from django.urls import path

from .views import (
    AdminLeaveMarkView,
    ApproveLeaveView,
    ApprovalListView,
    MyLeavesView,
    RejectLeaveView,
    WithdrawLeaveView,
)

urlpatterns = [
    path("my/", MyLeavesView.as_view(), name="my-leaves"),
    path("my/<int:pk>/withdraw/", WithdrawLeaveView.as_view(), name="withdraw-leave"),
    path("admin/mark/", AdminLeaveMarkView.as_view(), name="admin-mark-leave"),
    path("approvals/", ApprovalListView.as_view(), name="leave-approvals"),
    path("approvals/<int:pk>/approve/", ApproveLeaveView.as_view(), name="approve-leave"),
    path("approvals/<int:pk>/reject/", RejectLeaveView.as_view(), name="reject-leave"),
]
