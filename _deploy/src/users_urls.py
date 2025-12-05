from django.urls import path
from .views import UserProfileView, NotificationListView, MarkNotificationAsReadView

app_name = 'users'

urlpatterns = [
    path('notifications/', NotificationListView.as_view(), name='notifications'),
    path('notifications/<int:pk>/read/', MarkNotificationAsReadView.as_view(), name='mark_notification_read'),
    path('<str:username>/', UserProfileView.as_view(), name='profile'),
]
