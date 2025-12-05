from claims.models import Tag
from decouple import config

def global_context(request):
    """
    Makes the count of unread notifications, a list of all tags, and the AI agent status
    available globally in templates.
    """
    context = {}

    # Unread notifications count
    if request.user.is_authenticated:
        context['unread_notifications_count'] = request.user.notifications.filter(is_read=False).count()
    else:
        context['unread_notifications_count'] = 0

    # All tags for filtering
    context['all_tags'] = Tag.objects.all().order_by('name')

    # AI Integration Flag and Provider Configuration
    context['USE_AI_AGENTS'] = config('USE_AI_AGENTS', default=False, cast=bool)
    if context['USE_AI_AGENTS']:
        ai_provider = config('AI_PROVIDER', default='ollama')
        context['AI_PROVIDER'] = ai_provider
        
        if ai_provider == 'gemini':
            context['GEMINI_MODEL_NAME'] = config('GEMINI_MODEL_NAME', default='gemini-pro')
        else: # ollama
            context['OLLAMA_API_URL'] = config('OLLAMA_API_URL', default='http://localhost:11434/api/generate')
            context['OLLAMA_MODEL_NAME'] = config('OLLAMA_MODEL_NAME', default='mistral')
    
    return context
