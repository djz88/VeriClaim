#!/bin/bash
# This script performs the setup for Phase 2: Backend Development - Core Models & Auth.
# It assumes Phase 1 setup is complete.

set -e

echo "--- Starting Phase 2 Setup ---"

# Activate the virtual environment
echo "Activating virtual environment..."
source factchecking_tool/venv/bin/activate

# Ensure app directories exist before writing to them
mkdir -p factchecking_tool/users
mkdir -p factchecking_tool/claims

# 1. Define Models
echo "Defining database models..."
cat > factchecking_tool/users/models.py << EOL
from django.db import models
from django.contrib.auth.models import AbstractUser
from django.conf import settings

class User(AbstractUser):
    bio = models.TextField(blank=True, help_text="A short user biography.")
    avatar = models.ImageField(upload_to='avatars/', null=True, blank=True)
    reputation_score = models.IntegerField(default=0, help_text="Score based on verified claims.")
    is_verified_editor = models.BooleanField(
        default=False,
        help_text="Designates whether this user can verify claims."
    )

    class Meta:
        db_table = 'auth_user'

class Notification(models.Model):
    class Severity(models.TextChoices):
        INFO = 'IN', 'Info'
        SUCCESS = 'SU', 'Success'
        WARNING = 'WA', 'Warning'
        DANGER = 'DA', 'Danger'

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

cat > factchecking_tool/claims/models.py << EOL
from django.db import models
from django.conf import settings
from django.utils.translation import gettext_lazy as _

class Tag(models.Model):
    name = models.CharField(max_length=50, unique=True)
    slug = models.SlugField(max_length=50, unique=True)
    color_hex = models.CharField(max_length=7, default='#828282', help_text="Hex color for UI badges.")

    def __str__(self):
        return self.name

class Claim(models.Model):
    class VerificationStatus(models.TextChoices):
        DRAFT = 'DR', _('Draft')
        UNVERIFIED = 'UN', _('Unverified')
        VERIFIED = 'VE', _('Verified')
        REJECTED = 'RE', _('Rejected/False')
        NEEDS_INFO = 'NI', _('Needs More Info')

    author = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='claims'
    )
    title = models.CharField(max_length=255)
    description = models.TextField(help_text="Detailed explanation of the claim.")
    verification_context = models.TextField(help_text="Author's explanation of why the claim is true.")

    status = models.CharField(
        max_length=2,
        choices=VerificationStatus.choices,
        default=VerificationStatus.DRAFT,
        db_index=True
    )
    tags = models.ManyToManyField(Tag, blank=True, related_name='claims')
    ai_confidence_score = models.FloatField(null=True, blank=True, help_text="Confidence score from AI verification (0.0-1.0).")
    
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"{self.title} ({self.status})"

    def get_absolute_url(self):
        from django.urls import reverse
        return reverse('claims:claim_detail', kwargs={'pk': self.pk})

    class Meta:
        permissions = [
            ("can_verify_claim", "Can change verification status"),
        ]

class Evidence(models.Model):
    claim = models.ForeignKey(
        Claim,
        on_delete=models.CASCADE,
        related_name='evidence'
    )
    url = models.URLField()
    description = models.CharField(max_length=500, blank=True, help_text="What this link proves.")
    is_primary = models.BooleanField(default=False, help_text="Is this the main source of evidence?")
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
    previous_status = models.CharField(max_length=2, choices=Claim.VerificationStatus.choices)
    new_status = models.CharField(max_length=2, choices=Claim.VerificationStatus.choices)
    notes = models.TextField(help_text="Why was this status changed?")
    timestamp = models.DateTimeField(auto_now_add=True)
EOL

cp "$(dirname "$SCRIPT_DIR")/src/claims_signals.py" factchecking_tool/claims/signals.py

cp "$(dirname "$SCRIPT_DIR")/src/claims_apps.py" factchecking_tool/claims/apps.py

# 2. Set Up Admin Interface
echo "Creating context processor for notifications..."
cp "$(dirname "$SCRIPT_DIR")/src/general_context_processors.py" factchecking_tool/users/context_processors.py

echo "Configuring Django admin..."
cat > factchecking_tool/users/admin.py << EOL
from django.contrib import admin
from django.contrib.auth.admin import UserAdmin
from .models import User

@admin.register(User)
class CustomUserAdmin(UserAdmin):
    fieldsets = UserAdmin.fieldsets + (
        (None, {'fields': ('bio', 'avatar', 'reputation_score', 'is_verified_editor')}),
    )
    add_fieldsets = UserAdmin.add_fieldsets + (
        (None, {'fields': ('bio', 'avatar', 'reputation_score', 'is_verified_editor')}),
    )
    list_display = UserAdmin.list_display + ('is_verified_editor',)

EOL

cat > factchecking_tool/claims/admin.py << EOL
from django.contrib import admin
from .models import Claim, Evidence, VerificationLog

class EvidenceInline(admin.TabularInline):
    model = Evidence
    extra = 1

@admin.register(Claim)
class ClaimAdmin(admin.ModelAdmin):
    inlines = [EvidenceInline]
    list_display = ('title', 'status', 'author', 'created_at')
    list_filter = ('status', 'tags', 'created_at')
    search_fields = ('title', 'author__username')

@admin.register(Evidence)
class EvidenceAdmin(admin.ModelAdmin):
    list_display = ('claim', 'url', 'created_at')
    search_fields = ('url', 'description')

@admin.register(VerificationLog)
class VerificationLogAdmin(admin.ModelAdmin):
    list_display = ('claim', 'editor', 'timestamp')
EOL

# 3. Create and Apply Migrations
echo "Creating and applying database migrations..."
(
    cd factchecking_tool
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
    cd factchecking_tool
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