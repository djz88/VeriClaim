from claims.models import Tag

def global_context(request):
    """
    Makes the count of unread notifications and a list of all tags available globally in templates.
    """
    context = {}

    # Unread notifications count
    if request.user.is_authenticated:
        context['unread_notifications_count'] = request.user.notifications.filter(is_read=False).count()
    else:
        context['unread_notifications_count'] = 0

    # All tags for filtering
    context['all_tags'] = Tag.objects.all().order_by('name')
    
    return context
