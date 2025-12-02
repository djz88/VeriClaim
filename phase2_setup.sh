#!/bin/bash
# This script performs the setup for Phase 2: Backend Development - Core Models & Auth.
# It assumes Phase 1 setup is complete.

set -e

echo "--- Starting Phase 2 Setup ---"

# Activate the virtual environment
echo "Activating virtual environment..."
source venv/bin/activate

# 1. Create Custom User and Claims Apps
echo "Creating Django apps: users, claims..."
if [ ! -d "users" ]; then
    python manage.py startapp users
else
    echo "App 'users' already exists."
fi

if [ ! -d "claims" ]; then
    python manage.py startapp claims
else
    echo "App 'claims' already exists."
fi

# 2. Update INSTALLED_APPS in settings.py
echo "Updating INSTALLED_APPS..."
python << END
import re
from pathlib import Path

settings_file = Path('config/settings.py')
if settings_file.exists():
    content = settings_file.read_text()
    updated_content = content

    def add_app(app_name, text):
        app_string = f"'{app_name}'"
        # Check if the app is already present
        if re.search(f"'{app_name}'", text):
            print(f"'{app_name}' already in INSTALLED_APPS.")
            return text
        
        print(f"Adding '{app_name}' to INSTALLED_APPS.")
        # Use a regex to add the new app after the opening bracket of INSTALLED_APPS
        return re.sub(r"(INSTALLED_APPS\s*=\s*\[)", rf"\1\n    {app_string},\n", text, 1)

    updated_content = add_app('claims', updated_content)
    updated_content = add_app('users', updated_content)
    updated_content = add_app('rest_framework', updated_content)
    updated_content = add_app('rest_framework_simplejwt', updated_content)
    updated_content = add_app('allauth', updated_content)
    updated_content = add_app('allauth.account', updated_content)
    updated_content = add_app('allauth.socialaccount', updated_content)
    updated_content = add_app('django.contrib.sites', updated_content)


    settings_file.write_text(updated_content)
else:
    print("Warning: config/settings.py not found. Could not update INSTALLED_APPS.")
END

# Update MIDDLEWARE in settings.py
echo "Updating MIDDLEWARE..."
python << END
import re
from pathlib import Path

settings_file = Path('config/settings.py')
if settings_file.exists():
    content = settings_file.read_text()
    
    middleware_to_add = "    'allauth.account.middleware.AccountMiddleware',"
    
    if middleware_to_add not in content:
        # Find the line after which to insert the middleware
        # This regex looks for 'django.contrib.messages.middleware.MessageMiddleware',
        # and inserts the allauth middleware right after it.
        updated_content = re.sub(
            r"(    'django.contrib.messages.middleware.MessageMiddleware',)",
            r"\\1\n" + middleware_to_add,
            content
        )
        settings_file.write_text(updated_content)
        print("Added allauth.account.middleware.AccountMiddleware to MIDDLEWARE.")
    else:
        print("allauth.account.middleware.AccountMiddleware already in MIDDLEWARE.")
else:
    print("Warning: config/settings.py not found. Could not update MIDDLEWARE.")
END


# 3. Define Models
echo "Defining database models..."
cat > users/models.py << EOL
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

cat > claims/models.py << EOL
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

# 4. Set AUTH_USER_MODEL in settings.py
echo "Setting AUTH_USER_MODEL..."
if ! grep -q "AUTH_USER_MODEL" "config/settings.py"; then
    echo -e "\n# Custom User Model\nAUTH_USER_MODEL = 'users.User'" >> config/settings.py
    echo "AUTH_USER_MODEL set."
else
    echo "AUTH_USER_MODEL already set."
fi

# 5. Set Up Admin Interface
echo "Configuring Django admin..."
cat > users/admin.py << EOL
from django.contrib import admin
from django.contrib.auth.admin import UserAdmin
from .models import User

@admin.register(User)
class CustomUserAdmin(UserAdmin):
    pass
EOL

cat > claims/admin.py << EOL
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

# 6. Update settings.py for Phase 2
echo "Updating settings.py for Phase 2..."
# Add SITE_ID
if ! grep -q "SITE_ID" "config/settings.py"; then
    echo -e "\nSITE_ID = 1" >> config/settings.py
fi

# Add a basic database configuration for now. This can be improved in a later phase.
if ! grep -q "DATABASES" "config/settings.py"; then
    cat >> config/settings.py <<EOL

DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.sqlite3',
        'NAME': BASE_DIR / 'db.sqlite3',
    }
}
EOL
fi


# 7. Create and Apply Migrations
echo "Creating and applying database migrations..."
python manage.py makemigrations users claims
python manage.py migrate

# 8. Create Superuser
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

if python manage.py shell -c "$USER_EXISTS_SCRIPT"; then
    echo "Superuser 'admin' already exists."
else
    python manage.py createsuperuser --noinput
    echo "Superuser 'admin' created with password 'admin'."
fi
unset DJANGO_SUPERUSER_PASSWORD # Remove password from environment

# 9. Git Commit
echo "Committing Phase 2 changes..."
git add .
git commit -m "Phase 2: Setup core models and auth"

echo "--- Phase 2 Setup Complete ---"
echo "You can now log into the admin panel at /admin with username 'admin' and password 'admin'."
