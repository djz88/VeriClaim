#!/bin/bash
# This script performs the setup for Phase 2: Backend Development - Core Models & Auth.
# It assumes Phase 1 setup is complete.

set -e

# This script is sourced by setup.sh, so it inherits PROJECT_DIR and APP_DIR.
# The current working directory is PROJECT_DIR.

echo "--- Starting Phase 2 Setup ---"

# Activate the virtual environment
echo "Activating virtual environment..."
source "$APP_DIR/venv/bin/activate"

# Ensure app directories exist before writing to them
mkdir -p "$APP_DIR/users"
mkdir -p "$APP_DIR/claims"

# 1. Define Models
echo "Defining database models..."
cat > "$APP_DIR/users/models.py" << EOL
from django.db import models
from django.contrib.auth.models import AbstractUser
from django.conf import settings
from django.utils.translation import gettext_lazy as _ # <-- Add import

class User(AbstractUser):
    bio = models.TextField(blank=True, help_text=_("A short user biography.")) # <-- Wrap string
    avatar = models.ImageField(upload_to='avatars/', null=True, blank=True)
    reputation_score = models.IntegerField(default=0, help_text=_("Score based on verified claims.")) # <-- Wrap string
    is_verified_editor = models.BooleanField(
        default=False,
        help_text=_("Designates whether this user can verify claims.") # <-- Wrap string
    )

    class Meta:
        db_table = 'auth_user'

class Notification(models.Model):
    class Severity(models.TextChoices):
        INFO = 'IN', _('Info') # <-- Wrap string
        SUCCESS = 'SU', _('Success') # <-- Wrap string
        WARNING = 'WA', _('Warning') # <-- Wrap string
        DANGER = 'DA', _('Danger') # <-- Wrap string

    recipient = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='notifications'
    )
    verb = models.CharField(max_length=255)
    target_object_id = models.PositiveIntegerField()
    target_content_type = models.ForeignKey(
        'contenttypes.ContentType',
        on_delete=models.CASCADE
    )
    from django.contrib.contenttypes.fields import GenericForeignKey
    target_object = GenericForeignKey('target_content_type', 'target_object_id')

    is_read = models.BooleanField(default=False, db_index=True)
    severity = models.CharField(max_length=2, choices=Severity.choices, default=Severity.INFO)
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return f"Notification for {self.recipient.username}: {self.verb}"
EOL

cat > "$APP_DIR/claims/models.py" << EOL
from django.db import models
from django.conf import settings
from django.utils.translation import gettext_lazy as _

class Tag(models.Model):
    name = models.CharField(max_length=50, unique=True, verbose_name=_("Tag Name"))
    slug = models.SlugField(max_length=50, unique=True)
    color_hex = models.CharField(max_length=7, default='#828282', help_text=_("Hex color for UI badges."))

    def __str__(self):
        return self.name

class Claim(models.Model):
    class ProcessStatus(models.TextChoices):
        DRAFT = 'DR', _('Draft')
        UNVERIFIED = 'UN', _('Unverified')
        VERIFIED_BY_HUMAN = 'VH', _('Verified by Human')
        VERIFIED_BY_AI = 'VA', _('Verified by AI')

    author = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='claims'
    )
    statement = models.TextField(help_text=_("The assertion or statement to be fact-checked."))
    submitter_context = models.TextField(blank=True, help_text=_("Provide any context, reasoning, or background to support your claim."))

    class TruthfulnessStatus(models.TextChoices):
        TRUE = 'TR', _('True')
        FALSE = 'FA', _('False')
        NEEDS_INFO = 'NI', _('Needs More Info')

    process_status = models.CharField(
        max_length=2,
        choices=ProcessStatus.choices,
        default=ProcessStatus.DRAFT,
        db_index=True
    )
    truthfulness_status = models.CharField(
        max_length=2,
        choices=TruthfulnessStatus.choices,
        default=TruthfulnessStatus.NEEDS_INFO,
        db_index=True
    )
    tags = models.ManyToManyField(Tag, blank=True, related_name='claims')
    ai_confidence_score = models.FloatField(null=True, blank=True, help_text=_("Confidence score from AI verification (0.0-1.0)."))
    
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"{self.statement} ({self.truthfulness_status} - {self.process_status})"

    def get_absolute_url(self):
        from django.urls import reverse
        return reverse('claims:claim_detail', kwargs={'pk': self.pk})

    class Meta:
        permissions = [
            ("can_verify_claim", _("Can change verification status")),
        ]

class Evidence(models.Model):
    claim = models.ForeignKey(
        Claim,
        on_delete=models.CASCADE,
        related_name='evidence'
    )
    url = models.URLField(blank=True, null=True, help_text=_("A URL to a source that supports the evidence."))
    description = models.TextField(blank=True, help_text=_("A detailed explanation of the evidence, such as a quote, summary, or observation."))
    is_primary_source = models.BooleanField(default=False, help_text=_("Is this the main source of evidence?"))
    created_at = models.DateTimeField(auto_now_add=True)

class VerificationLog(models.Model):
    claim = models.ForeignKey(
        Claim,
        on_delete=models.CASCADE,
        related_name='logs'
    )
    editor = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True
    )
    previous_truthfulness = models.CharField(max_length=2, choices=Claim.TruthfulnessStatus.choices)
    new_truthfulness = models.CharField(max_length=2, choices=Claim.TruthfulnessStatus.choices)
    previous_process_status = models.CharField(max_length=2, choices=Claim.ProcessStatus.choices, null=True)
    new_process_status = models.CharField(max_length=2, choices=Claim.ProcessStatus.choices, null=True)
    notes = models.TextField(help_text=_("Why was this status changed?"))
    timestamp = models.DateTimeField(auto_now_add=True)
EOL

cp "$(dirname "$SCRIPT_DIR")/src/claims_signals.py" "$APP_DIR/claims/signals.py"
cp "$(dirname "$SCRIPT_DIR")/src/claims_apps.py" "$APP_DIR/claims/apps.py"

# Conditionally copy tasks file for AI integration
if [ "${USE_AI_AGENTS,,}" = "true" ]; then
    echo "AI integration enabled: copying Celery tasks..."
    cp "$(dirname "$SCRIPT_DIR")/src/claims_tasks.py" "$APP_DIR/claims/tasks.py"
else
    echo "AI integration disabled: creating empty tasks file."
    touch "$APP_DIR/claims/tasks.py"
fi

# Create management command for CLI claim checking
echo "Creating management command for CLI claim checking..."
mkdir -p "$APP_DIR/claims/management/commands"
cp "$(dirname "$SCRIPT_DIR")/src/check_claim_command.py" "$APP_DIR/claims/management/commands/check_claim.py"
touch "$APP_DIR/claims/management/__init__.py"
touch "$APP_DIR/claims/management/commands/__init__.py"


# 2. Set Up Admin Interface
echo "Creating context processor for notifications..."
cp "$(dirname "$SCRIPT_DIR")/src/general_context_processors.py" "$APP_DIR/users/context_processors.py"

# Copy the new admin forms
cp "$(dirname "$SCRIPT_DIR")/src/claims_admin_forms.py" "$APP_DIR/claims/admin_forms.py"

echo "Configuring Django admin..."
cat > "$APP_DIR/users/admin.py" << EOL
from django.contrib import admin
from django.contrib.auth.admin import UserAdmin
from django.utils.translation import gettext_lazy as _ # <-- Add import
from .models import User

@admin.register(User)
class CustomUserAdmin(UserAdmin):
    fieldsets = UserAdmin.fieldsets + (
        (_("User Information"), {'fields': ('bio', 'avatar', 'reputation_score', 'is_verified_editor')}), # <-- Wrap title
    )
    add_fieldsets = UserAdmin.add_fieldsets + (
        (_("User Information"), {'fields': ('bio', 'avatar', 'reputation_score', 'is_verified_editor')}), # <-- Wrap title
    )
    list_display = UserAdmin.list_display + ('is_verified_editor',) # The header 'is_verified_editor' will be automatically translated by Django's admin.

EOL

# Check if AI agent is enabled
if [ "${USE_AI_AGENTS,,}" = "true" ]; then
  # AI features enabled in Admin
  cat > "$APP_DIR/claims/admin.py" << EOL
from django.contrib import admin, messages
from django.shortcuts import render
from django.http import HttpResponseRedirect
from django.utils.translation import gettext_lazy as _ # <-- Add import
from .models import Claim, Evidence, VerificationLog
from .admin_forms import VerificationNotesForm, ClaimAdminForm
from .tasks import verify_claim_with_ai

class EvidenceInline(admin.TabularInline):
    model = Evidence
    extra = 1

@admin.register(Claim)
class ClaimAdmin(admin.ModelAdmin):
    form = ClaimAdminForm
    inlines = [EvidenceInline]
    list_display = ('statement', 'truthfulness_status', 'process_status', 'author', 'created_at', 'ai_confidence_score')
    list_filter = ('truthfulness_status', 'process_status', 'tags', 'created_at')
    search_fields = ('statement', 'author__username')
    actions = ['verify_claims', 'reject_claims', 'verify_claims_with_ai'] # Actions will automatically be translated by Django admin
    
    readonly_fields = ('ai_confidence_score',)
    
    fieldsets = (
        (_("General"), { # <-- Wrap title
            'fields': ('statement', 'author', 'tags')
        }),
        (_("Status"), { # <-- Wrap title
            'fields': ('truthfulness_status', 'process_status',),
        }),
        (_("Verification"), { # <-- Wrap title
            'fields': ('submitter_context', 'ai_confidence_score'),
        }),
    )

    @admin.action(description=_('Verify selected claims with AI')) # <-- Wrap description
    def verify_claims_with_ai(self, request, queryset):
        for claim in queryset:
            verify_claim_with_ai.delay(claim.id)
        self.message_user(request, _(f"AI verification has been queued for {queryset.count()} claims."), messages.INFO) # <-- Wrap message
        return HttpResponseRedirect(request.get_full_path())

    def save_model(self, request, obj, form, change):
        previous_truthfulness = None
        previous_process_status = None
        if not obj._state.adding:
            try:
                # Get the old object to compare status
                old_obj = Claim.objects.get(pk=obj.pk)
                previous_truthfulness = old_obj.truthfulness_status
                previous_process_status = old_obj.process_status
            except Claim.DoesNotExist:
                pass  # Should not happen on an edit

        super().save_model(request, obj, form, change)

        # If status has changed, create a log entry
        if (previous_truthfulness and obj.truthfulness_status != previous_truthfulness) or \
           (previous_process_status and obj.process_status != previous_process_status):
            notes = form.cleaned_data.get('change_reason', _('Status changed directly in admin.')) # <-- Wrap string
            VerificationLog.objects.create(
                claim=obj,
                editor=request.user,
                previous_truthfulness=previous_truthfulness,
                new_truthfulness=obj.truthfulness_status,
                previous_process_status=previous_process_status,
                new_process_status=obj.process_status,
                notes=notes
            )

    def update_status(self, request, queryset, new_truthfulness_status, new_process_status):
        # This view is displayed when the action is chosen
        if 'apply' in request.POST:
            # The user has submitted the form
            form = VerificationNotesForm(request.POST)
            if form.is_valid():
                notes = form.cleaned_data['notes']
                for claim in queryset:
                    VerificationLog.objects.create(
                        claim=claim,
                        editor=request.user,
                        previous_truthfulness=claim.truthfulness_status,
                        new_truthfulness=new_truthfulness_status,
                        previous_process_status=new_process_status,
                        new_process_status=new_process_status,
                        notes=notes
                    )
                    claim.truthfulness_status = new_truthfulness_status
                    claim.process_status = new_process_status
                    claim.save()
                
                self.message_user(request, _(f"Successfully updated {queryset.count()} claims."), messages.SUCCESS) # <-- Wrap message
                return HttpResponseRedirect(request.get_full_path())
        else:
            form = VerificationNotesForm()

        return render(request, 'admin/claim_status_intermediate.html', {
            'claims': queryset,
            'form': form,
            'truthfulness_status_to_set': new_truthfulness_status.label,
            'process_status_to_set': new_process_status.label,
        })

    @admin.action(description=_('Verify selected claims')) # <-- Wrap description
    def verify_claims(self, request, queryset):
        return self.update_status(request, queryset, Claim.TruthfulnessStatus.TRUE, Claim.ProcessStatus.VERIFIED_BY_HUMAN)

    @admin.action(description=_('Reject selected claims')) # <-- Wrap description
    def reject_claims(self, request, queryset):
        return self.update_status(request, queryset, Claim.TruthfulnessStatus.FALSE, Claim.ProcessStatus.VERIFIED_BY_HUMAN)

@admin.register(Evidence)
class EvidenceAdmin(admin.ModelAdmin):
    list_display = ('claim', 'url', 'created_at')
    search_fields = ('url', 'description')

@admin.register(VerificationLog)
class VerificationLogAdmin(admin.ModelAdmin):
    list_display = ('claim', 'editor', 'new_truthfulness', 'timestamp')
    list_filter = ('editor', 'new_truthfulness', 'timestamp')
    search_fields = ('claim__statement', 'editor__username', 'notes')
EOL
else
  # Original Admin without AI features
  cat > "$APP_DIR/claims/admin.py" << EOL
from django.contrib import admin, messages
from django.shortcuts import render
from django.http import HttpResponseRedirect
from django.utils.translation import gettext_lazy as _ # <-- Add import
from .models import Claim, Evidence, VerificationLog
from .admin_forms import VerificationNotesForm, ClaimAdminForm

class EvidenceInline(admin.TabularInline):
    model = Evidence
    extra = 1

@admin.register(Claim)
class ClaimAdmin(admin.ModelAdmin):
    form = ClaimAdminForm
    inlines = [EvidenceInline]
    list_display = ('statement', 'truthfulness_status', 'process_status', 'author', 'created_at')
    list_filter = ('truthfulness_status', 'process_status', 'tags', 'created_at')
    search_fields = ('statement', 'author__username')
    actions = ['verify_claims', 'reject_claims'] # Actions will automatically be translated by Django admin
    
    fieldsets = (
        (_("General"), { # <-- Wrap title
            'fields': ('statement', 'author', 'tags')
        }),
        (_("Status"), { # <-- Wrap title
            'fields': ('truthfulness_status', 'process_status',),
        }),
        (_("Verification"), { # <-- Wrap title
            'fields': ('submitter_context', 'ai_confidence_score'),
        }),
    )

    def save_model(self, request, obj, form, change):
        previous_truthfulness = None
        previous_process_status = None
        if not obj._state.adding:
            try:
                # Get the old object to compare status
                old_obj = Claim.objects.get(pk=obj.pk)
                previous_truthfulness = old_obj.truthfulness_status
                previous_process_status = old_obj.process_status
            except Claim.DoesNotExist:
                pass  # Should not happen on an edit

        super().save_model(request, obj, form, change)

        # If status has changed, create a log entry
        if (previous_truthfulness and obj.truthfulness_status != previous_truthfulness) or \
           (previous_process_status and obj.process_status != previous_process_status):
            notes = form.cleaned_data.get('change_reason', _('Status changed directly in admin.')) # <-- Wrap string
            VerificationLog.objects.create(
                claim=obj,
                editor=request.user,
                previous_truthfulness=previous_truthfulness,
                new_truthfulness=obj.truthfulness_status,
                previous_process_status=previous_process_status,
                new_process_status=obj.process_status,
                notes=notes
            )

    def update_status(self, request, queryset, new_truthfulness_status, new_process_status):
        # This view is displayed when the action is chosen
        if 'apply' in request.POST:
            # The user has submitted the form
            form = VerificationNotesForm(request.POST)
            if form.is_valid():
                notes = form.cleaned_data['notes']
                for claim in queryset:
                    VerificationLog.objects.create(
                        claim=claim,
                        editor=request.user,
                        previous_truthfulness=claim.truthfulness_status,
                        new_truthfulness=new_truthfulness_status,
                        previous_process_status=new_process_status,
                        new_process_status=new_process_status,
                        notes=notes
                    )
                    claim.truthfulness_status = new_truthfulness_status
                    claim.process_status = new_process_status
                    claim.save()
                
                self.message_user(request, _(f"Successfully updated {queryset.count()} claims."), messages.SUCCESS) # <-- Wrap message
                return HttpResponseRedirect(request.get_full_path())
        else:
            form = VerificationNotesForm()

        return render(request, 'admin/claim_status_intermediate.html', {
            'claims': queryset,
            'form': form,
            'truthfulness_status_to_set': new_truthfulness_status.label,
            'process_status_to_set': new_process_status.label,
        })

    @admin.action(description=_('Verify selected claims')) # <-- Wrap description
    def verify_claims(self, request, queryset):
        return self.update_status(request, queryset, Claim.TruthfulnessStatus.TRUE, Claim.ProcessStatus.VERIFIED_BY_HUMAN)

    @admin.action(description=_('Reject selected claims')) # <-- Wrap description
    def reject_claims(self, request, queryset):
        return self.update_status(request, queryset, Claim.TruthfulnessStatus.FALSE, Claim.ProcessStatus.VERIFIED_BY_HUMAN)

@admin.register(Evidence)
class EvidenceAdmin(admin.ModelAdmin):
    list_display = ('claim', 'url', 'created_at')
    search_fields = ('url', 'description')

@admin.register(VerificationLog)
class VerificationLogAdmin(admin.ModelAdmin):
    list_display = ('claim', 'editor', 'new_truthfulness', 'timestamp')
    list_filter = ('editor', 'new_truthfulness', 'timestamp')
    search_fields = ('claim__statement', 'editor__username', 'notes')
EOL
fi

# Create the template for the intermediate admin action page
mkdir -p "$APP_DIR/templates/admin"

cat > "$APP_DIR/templates/admin/claim_status_intermediate.html" << EOL
{% extends "admin/base_site.html" %}
{% load i18n %}

{% block content %}
<form method="post">
    {% csrf_token %}
    <p>{% blocktrans %}You have selected the following claims to be updated to '{{ truthfulness_status_to_set }}' (Truthfulness) and '{{ process_status_to_set }}' (Process). Please provide a reason for this change below:{% endblocktrans %}</p>
    
    <ul>
        {% for claim in claims %}
        <li>{{ claim.statement }}</li>
        {% endfor %}
    </ul>

    <fieldset class="module aligned">
        <div class="form-row">
            {{ form.notes.label_tag }}
            {{ form.notes }}
            {% if form.notes.errors %}
                <div class="errors">{{ form.notes.errors }}</div>
            {% endif %}
            <p class="help">{{ form.notes.help_text }}</p>
        </div>
    </fieldset>

    <div>
        {% for claim in claims %}
            <input type="hidden" name="{{ action_checkbox_name }}" value="{{ claim.pk }}">
        {% endfor %}
        <input type="hidden" name="action" value="{{ request.POST.action }}">
        <input type="hidden" name="apply" value="true">
        <input type="submit" value="{% translate "Confirm Status Change" %}">
    </div>
</form>
{% endblock %}
EOL

# 3. Create and Apply Migrations
echo "Creating and applying database migrations..."
(
    cd "$APP_DIR"
    python manage.py makemigrations users claims integrations --noinput --verbosity 3
    if [ $? -ne 0 ]; then
        echo "Error: makemigrations failed."
        exit 1
    fi
    python manage.py migrate --noinput --verbosity 3
    if [ $? -ne 0 ]; then
        echo "Error: migrate failed."
        exit 1
    fi
)
echo "Database migrations applied successfully."

# 4. Create Superuser
echo "Ensuring superuser exists..."
export DJANGO_SUPERUSER_USERNAME=admin
export DJANGO_SUPERUSER_EMAIL=admin@example.com
export DJANGO_SUPERUSER_PASSWORD=admin

USER_EXISTS_SCRIPT="
import sys
from django.contrib.auth import get_user_model
from django.core.exceptions import ObjectDoesNotExist

User = get_user_model()
try:
    User.objects.get(username='${DJANGO_SUPERUSER_USERNAME}')
    sys.exit(0) # User exists
except ObjectDoesNotExist:
    sys.exit(1) # User does not exist
"

(
    cd "$APP_DIR"
    if python manage.py shell -c "$USER_EXISTS_SCRIPT"; then
        echo "Superuser 'admin' already exists."
    else
        python manage.py createsuperuser --noinput
        echo "Superuser 'admin' created with password 'admin'."
    fi
)
unset DJANGO_SUPERUSER_PASSWORD # Remove password from environment

# 5. Git Commit
echo "Committing Phase 2 changes..."
git add .
git commit -m "Phase 2: Setup core models and auth"

echo "--- Phase 2 Setup Complete ---"
echo "You can now log into the admin panel at /admin with username 'admin' and password 'admin'."
