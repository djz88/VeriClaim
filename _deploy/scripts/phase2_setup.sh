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

class User(AbstractUser):
    is_editor = models.BooleanField(
        default=False,
        help_text="Designates whether this user can verify claims."
    )

    class Meta:
        db_table = 'auth_user'
EOL

cat > factchecking_tool/claims/models.py << EOL
from django.db import models
from django.conf import settings
from django.utils.translation import gettext_lazy as _

class Claim(models.Model):
    class VerificationStatus(models.TextChoices):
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

    status = models.CharField(
        max_length=2,
        choices=VerificationStatus.choices,
        default=VerificationStatus.UNVERIFIED,
        db_index=True
    )
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"{self.title} ({self.status})"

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
    url = models.URLField(blank=True, null=True)
    description = models.CharField(max_length=500, blank=True)
    is_primary_source = models.BooleanField(default=False)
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

# 2. Set Up Admin Interface
echo "Configuring Django admin..."
cat > factchecking_tool/users/admin.py << EOL
from django.contrib import admin
from django.contrib.auth.admin import UserAdmin
from .models import User

@admin.register(User)
class CustomUserAdmin(UserAdmin):
    pass
EOL

cat > factchecking_tool/claims/admin.py << EOL
from django.contrib import admin
from .models import Claim, Evidence, VerificationLog

@admin.register(Claim)
class ClaimAdmin(admin.ModelAdmin):
    list_display = ('title', 'status', 'author', 'created_at')
    list_filter = ('status', 'created_at')
    search_fields = ('title',)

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
python factchecking_tool/manage.py makemigrations users claims --noinput --verbosity 3
if [ $? -ne 0 ]; then
    echo "Error: makemigrations failed."
    exit 1
fi
python factchecking_tool/manage.py migrate --noinput --verbosity 3
if [ $? -ne 0 ]; then
    echo "Error: migrate failed."
    exit 1
fi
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

if python factchecking_tool/manage.py shell -c "$USER_EXISTS_SCRIPT"; then
    echo "Superuser 'admin' already exists."
else
    python factchecking_tool/manage.py createsuperuser --noinput
    echo "Superuser 'admin' created with password 'admin'."
fi
unset DJANGO_SUPERUSER_PASSWORD # Remove password from environment

# 5. Git Commit
echo "Committing Phase 2 changes..."
git add .
git commit -m "Phase 2: Setup core models and auth"

echo "--- Phase 2 Setup Complete ---"
echo "You can now log into the admin panel at /admin with username 'admin' and password 'admin'."