#!/bin/bash
# This script performs the setup for Phase 3: Backend Development - API and Business Logic.
# It assumes Phase 2 setup is complete.

set -e

# This script is sourced by setup.sh, so it inherits PROJECT_DIR and APP_DIR.
# The current working directory is PROJECT_DIR.

echo "--- Starting Phase 3 Setup ---"

# Activate the virtual environment
echo "Activating virtual environment..."
source "$APP_DIR/venv/bin/activate"

# 1. Implement Serializers
echo "Creating serializers for DRF..."
cat > "$APP_DIR/claims/serializers.py" << EOL
from rest_framework import serializers
from .models import Claim, Evidence
from users.models import User

class UserSerializer(serializers.ModelSerializer):
    class Meta:
        model = User
        fields = ['id', 'username', 'is_verified_editor']

class EvidenceSerializer(serializers.ModelSerializer):
    class Meta:
        model = Evidence
        fields = ['id', 'claim', 'url', 'description', 'is_primary_source']

class ClaimSerializer(serializers.ModelSerializer):
    author = UserSerializer(read_only=True)
    evidence = EvidenceSerializer(many=True, read_only=True)
    truthfulness_status = serializers.CharField(source='get_truthfulness_status_display', read_only=True)
    process_status = serializers.CharField(source='get_process_status_display', read_only=True)

    class Meta:
        model = Claim
        fields = ['id', 'statement', 'submitter_context', 'truthfulness_status', 'process_status', 'author', 'evidence', 'created_at', 'updated_at']

class VerificationActionSerializer(serializers.Serializer):
    truthfulness = serializers.ChoiceField(choices=Claim.TruthfulnessStatus.choices)
    notes = serializers.CharField(required=True)
EOL

# 2. Implement Business Logic Service
echo "Creating business logic service..."
cat > "$APP_DIR/claims/services.py" << EOL
from .models import VerificationLog
from django.utils.translation import gettext_lazy as _ # <-- Add import

def verify_claim_with_agent(claim, editor, new_status, notes):
    """
    Placeholder service to simulate calling an external agent for verification.
    This function creates a VerificationLog entry.
    """
    VerificationLog.objects.create(
        claim=claim,
        editor=editor,
        previous_status=claim.truthfulness_status,
        new_status=new_status,
        notes=_(f"Verification triggered by API: {notes}") # <-- Wrap string
    )
    claim.truthfulness_status = new_status
    claim.save()
    return claim
EOL

cp "$(dirname "$SCRIPT_DIR")/src/gemini_service.py" "$APP_DIR/claims/gemini_service.py"


# 3. Create API Views
# This is now handled in phase4_setup.sh

# 4. Set Up API URL Routing
echo "Setting up API URL routing..."
cat > "$APP_DIR/claims/api_urls.py" << EOL
from django.urls import path, include
from rest_framework.routers import DefaultRouter
from .views import ClaimViewSet, EvidenceViewSet

router = DefaultRouter()
router.register(r'claims', ClaimViewSet, basename='claim')
router.register(r'evidence', EvidenceViewSet, basename='evidence')

urlpatterns = [
    path('', include(router.urls)),
]
EOL

# 5. Create User Groups
echo "--- Debugging Permissions ---"
(
    cd "$APP_DIR"
    python manage.py shell << END
from django.contrib.auth.models import Permission
from django.contrib.contenttypes.models import ContentType
from claims.models import Claim
content_type = ContentType.objects.get_for_model(Claim)
permissions = Permission.objects.filter(content_type=content_type)
print(f"Permissions for {content_type.app_label}.{content_type.model}:")
for p in permissions:
    print(f"- {p.codename}")
END
)
echo "--- End Debugging ---"

echo "Creating user groups..."
(
    cd "$APP_DIR"
    python manage.py shell << END
from django.contrib.auth.models import Group, Permission
from django.contrib.contenttypes.models import ContentType
from claims.models import Claim
from django.utils.translation import gettext_lazy as _

Group.objects.get_or_create(name=_('Contributors'))
editors, created = Group.objects.get_or_create(name=_('Editors'))

if created:
    content_type = ContentType.objects.get_for_model(Claim)
    permission = Permission.objects.get(
        codename='can_verify_claim',
        content_type=content_type,
    )
    editors.permissions.add(permission)
    print(_("Editors group created and 'can_verify_claim' permission assigned."))
else:
    print(_("Editors group already exists."))
END
)

# 7. Git Commit
echo "Committing Phase 3 changes..."
git add .
git commit -m "Phase 3: Setup API and business logic"

echo "--- Phase 3 Setup Complete ---"
