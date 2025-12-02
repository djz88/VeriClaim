#!/bin/bash
# This script performs the setup for Phase 3: Backend Development - API and Business Logic.
# It assumes Phase 2 setup is complete.

set -e

echo "--- Starting Phase 3 Setup ---"

# Activate the virtual environment
echo "Activating virtual environment..."
source venv/bin/activate

# 1. Implement Serializers
echo "Creating serializers for DRF..."
cat > claims/serializers.py << EOL
from rest_framework import serializers
from .models import Claim, Evidence
from users.models import User

class UserSerializer(serializers.ModelSerializer):
    class Meta:
        model = User
        fields = ['id', 'username', 'is_editor']

class EvidenceSerializer(serializers.ModelSerializer):
    class Meta:
        model = Evidence
        fields = ['id', 'url', 'description', 'is_primary_source']

class ClaimSerializer(serializers.ModelSerializer):
    author = UserSerializer(read_only=True)
    evidence = EvidenceSerializer(many=True, read_only=True)

    class Meta:
        model = Claim
        fields = ['id', 'title', 'description', 'status', 'author', 'evidence', 'created_at', 'updated_at']
EOL

# 2. Implement Business Logic Service
echo "Creating business logic service..."
cat > claims/services.py << EOL
from .models import VerificationLog

def verify_claim_with_agent(claim, editor, new_status, notes):
    """
    Placeholder service to simulate calling an external agent for verification.
    This function creates a VerificationLog entry.
    """
    VerificationLog.objects.create(
        claim=claim,
        editor=editor,
        previous_status=claim.status,
        new_status=new_status,
        notes=f"Verification triggered by API: {notes}"
    )
    claim.status = new_status
    claim.save()
    return claim
EOL

# 3. Create API Views
echo "Creating API views..."
cat > claims/views.py << EOL
from rest_framework import viewsets, permissions, status
from rest_framework.decorators import action
from rest_framework.response import Response
from .models import Claim, Evidence
from .serializers import ClaimSerializer, EvidenceSerializer
from .services import verify_claim_with_agent

class IsOwnerOrReadOnly(permissions.BasePermission):
    """
    Custom permission to only allow owners of an object to edit it.
    """
    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS:
            return True
        return obj.author == request.user

class ClaimViewSet(viewsets.ModelViewSet):
    """
    API endpoint that allows claims to be viewed or edited.
    """
    queryset = Claim.objects.all().order_by('-created_at')
    serializer_class = ClaimSerializer
    permission_classes = [permissions.IsAuthenticatedOrReadOnly, IsOwnerOrReadOnly]

    def perform_create(self, serializer):
        serializer.save(author=self.request.user)

    @action(detail=True, methods=['post'], permission_classes=[permissions.IsAdminUser])
    def verify(self, request, pk=None):
        claim = self.get_object()
        new_status = request.data.get('status')
        notes = request.data.get('notes', 'No notes provided.')
        
        if not new_status:
            return Response({'error': 'Status is required.'}, status=status.HTTP_400_BAD_REQUEST)
            
        verify_claim_with_agent(claim, request.user, new_status, notes)
        return Response(self.get_serializer(claim).data)

class EvidenceViewSet(viewsets.ModelViewSet):
    """
    API endpoint that allows evidence to be viewed or edited.
    """
    queryset = Evidence.objects.all()
    serializer_class = EvidenceSerializer
    permission_classes = [permissions.IsAuthenticatedOrReadOnly]
EOL

# 4. Set Up API URL Routing
echo "Setting up API URL routing..."
cat > claims/urls.py << EOL
from django.urls import path, include
from rest_framework.routers import DefaultRouter
from .views import ClaimViewSet, EvidenceViewSet

router = DefaultRouter()
router.register(r'claims', ClaimViewSet)
router.register(r'evidence', EvidenceViewSet)

urlpatterns = [
    path('', include(router.urls)),
]
EOL

# Include claims urls in the main config/urls.py
python << END
import re
from pathlib import Path

urls_file = Path('config/urls.py')
if urls_file.exists():
    content = urls_file.read_text()
    if "path('api/', include('claims.urls'))" not in content:
        # Add necessary imports
        if 'from django.urls import path, include' not in content:
            content = 'from django.urls import path, include\n' + content
        else:
             content = re.sub(r'from django.urls import path', r'from django.urls import path, include', content)
        
        # Add the api path
        updated_content = re.sub(
            r"(urlpatterns = \[)",
            r"\1\n    path('api/', include('claims.urls')),",
            content
        )
        urls_file.write_text(updated_content)
        print("API urls included in config/urls.py")
    else:
        print("API urls already included in config/urls.py")
END

# 5. Implement Security & Permissions
echo "Configuring DRF security settings..."

python << END
import re
from pathlib import Path

settings_file = Path('config/settings.py')
if settings_file.exists():
    content = settings_file.read_text()
    
    # Configure REST_FRAMEWORK
    if 'REST_FRAMEWORK' not in content:
        content += """

# REST Framework & API Security
REST_FRAMEWORK = {
    'DEFAULT_AUTHENTICATION_CLASSES': (
        'rest_framework.authentication.SessionAuthentication', # For Browser
        'rest_framework_simplejwt.authentication.JWTAuthentication', # For API Agents
    ),
    'DEFAULT_PERMISSION_CLASSES': (
        'rest_framework.permissions.IsAuthenticated',
    ),
    'DEFAULT_THROTTLE_CLASSES': [
        'rest_framework.throttling.AnonRateThrottle',
        'rest_framework.throttling.UserRateThrottle'
    ],
    'DEFAULT_THROTTLE_RATES': {
        'anon': '100/day',
        'user': '1000/day', # Limit for API agents
    }
}
"""
        print("Added REST_FRAMEWORK settings.")

    # Configure SIMPLE_JWT
    if 'SIMPLE_JWT' not in content:
        content += """

# Integration API Config (JWT)
from datetime import timedelta

SIMPLE_JWT = {
    'ACCESS_TOKEN_LIFETIME': timedelta(minutes=60),
    'REFRESH_TOKEN_LIFETIME': timedelta(days=1),
    'ROTATE_REFRESH_TOKENS': True,
}
"""
        print("Added SIMPLE_JWT settings.")
        
    settings_file.write_text(content)
else:
    print("Warning: config/settings.py not found.")
END

# 6. Create User Groups
echo "--- Debugging Permissions ---"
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
echo "--- End Debugging ---"

echo "Creating user groups..."
python manage.py shell << END
from django.contrib.auth.models import Group, Permission
from django.contrib.contenttypes.models import ContentType
from claims.models import Claim

Group.objects.get_or_create(name='Contributors')
editors, created = Group.objects.get_or_create(name='Editors')

if created:
    content_type = ContentType.objects.get_for_model(Claim)
    permission = Permission.objects.get(
        codename='can_verify_claim',
        content_type=content_type,
    )
    editors.permissions.add(permission)
    print("Editors group created and 'can_verify_claim' permission assigned.")
else:
    print("Editors group already exists.")
END

# 7. Git Commit
echo "Committing Phase 3 changes..."
git add .
git commit -m "Phase 3: Setup API and business logic"

echo "--- Phase 3 Setup Complete ---"
