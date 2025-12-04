#!/bin/bash
# This script performs the setup for Phase 4: Frontend Development & Routing.
# It assumes Phase 3 setup is complete.

set -e

echo "--- Starting Phase 4 Setup ---"

# Activate the virtual environment
echo "Activating virtual environment..."
source factchecking_tool/venv/bin/activate

# 1. Create Filter Definition
echo "Creating claims/filters.py..."
cat > factchecking_tool/claims/filters.py << 'EOL'
import django_filters
from .models import Claim

class ClaimFilter(django_filters.FilterSet):
    title = django_filters.CharFilter(lookup_expr='icontains', label='Search by Title')

    class Meta:
        model = Claim
        fields = ['title']
EOL

# 2. Create Forms for Claim Submission
echo "Creating claims/forms.py..."
cat > factchecking_tool/claims/forms.py << 'EOL'
from django import forms
from .models import Claim, Evidence

class ClaimForm(forms.ModelForm):
    evidence_url = forms.URLField(required=False, label="Source URL")
    evidence_description = forms.CharField(widget=forms.Textarea, required=False, label="Explanation")

    class Meta:
        model = Claim
        fields = ['title', 'description']
EOL

# 3. Create/Overwrite Frontend Views
echo "Creating/updating frontend views in claims/views.py..."
# This overwrites the file to ensure it has the correct consolidated content
cat > factchecking_tool/claims/views.py << 'EOL'
from django.shortcuts import render, get_object_or_404, redirect
from django.contrib.auth.decorators import login_required, permission_required
from django.http import JsonResponse, HttpResponseForbidden
from django.views.decorators.csrf import csrf_exempt

# DRF Imports for the Integration API
from rest_framework import viewsets, permissions, serializers, status
from rest_framework.decorators import action
from rest_framework.response import Response

from .models import Claim, Evidence, VerificationLog
from .filters import ClaimFilter
from .forms import ClaimForm

# ==========================================
# 2. DJANGO FRONTEND VIEWS (HTML)
# ==========================================

def claim_list_view(request):
    """
    Dashboard view that lists claims and allows filtering.
    """
    f = ClaimFilter(request.GET, queryset=Claim.objects.all().order_by('-created_at'))
    return render(request, 'claims/claim_list.html', {'filter': f})

@login_required
def create_claim_view(request):
    """
    Standard Django Template view for humans to create a claim and its initial evidence.
    """
    if request.method == "POST":
        form = ClaimForm(request.POST)
        if form.is_valid():
            # Create the claim object but don't save to DB yet
            claim = form.save(commit=False)
            claim.author = request.user
            claim.save() # Now save the claim

            # Create the associated evidence if provided
            evidence_url = form.cleaned_data.get('evidence_url')
            evidence_description = form.cleaned_data.get('evidence_description')
            if evidence_url or evidence_description:
                Evidence.objects.create(
                    claim=claim,
                    url=evidence_url,
                    description=evidence_description
                )

            return redirect('claim_detail', claim_id=claim.id)
    else:
        form = ClaimForm()

    return render(request, 'claims/create_claim.html', {'form': form})

def claim_detail_view(request, claim_id):
    claim = get_object_or_404(Claim, pk=claim_id)
    # This template needs to be created.
    return render(request, 'claims/detail.html', {'claim': claim})

@login_required
@permission_required('claims.can_verify_claim', raise_exception=True)
def verify_claim_view(request, claim_id):
    """ View specifically for Editors to verify claims """
    claim = get_object_or_404(Claim, pk=claim_id)

    if request.method == "POST":
        new_status = request.POST.get('status')
        notes = request.POST.get('notes')

        # Log the change
        VerificationLog.objects.create(
            claim=claim,
            editor=request.user,
            previous_status=claim.status,
            new_status=new_status,
            notes=notes
        )

        claim.status = new_status
        claim.save()
        return redirect('claim_detail', claim_id=claim.id)

    # This template needs to be created.
    return render(request, 'claims/verify_tool.html', {'claim': claim})

# ==========================================
# 3. INTEGRATION API (For LLM Agents)
# ==========================================

class IsEditorOrReadOnly(permissions.BasePermission):
    """ Custom permission: only editors can change status via API """
    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS:
            return True
        return request.user.is_editor or request.user.has_perm('claims.can_verify_claim')

class ClaimViewSet(viewsets.ModelViewSet):
    """
    API Endpoint: /api/claims/
    External tools can GET lists or POST new claims.
    Only Editors can PATCH/PUT specific fields.
    """
    queryset = Claim.objects.all().order_by('-created_at')
    # We need to re-import this for the viewset to work
    from .serializers import ClaimSerializer, VerificationActionSerializer
    serializer_class = ClaimSerializer
    permission_classes = [permissions.IsAuthenticatedOrReadOnly]

    def perform_create(self, serializer):
        serializer.save(author=self.request.user)

    @action(detail=True, methods=['post'], permission_classes=[IsEditorOrReadOnly])
    def verify(self, request, pk=None):
        claim = self.get_object()
        serializer = self.VerificationActionSerializer(data=request.data)

        if serializer.is_valid():
            new_status = serializer.validated_data['status']
            notes = serializer.validated_data['notes']

            VerificationLog.objects.create(
                claim=claim,
                editor=request.user,
                previous_status=claim.status,
                new_status=new_status,
                notes=f"API Verification: {notes}"
            )

            claim.status = new_status
            claim.save()
            return Response({'status': 'status updated'})

        return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)
EOL

# 4. Create/Overwrite Templates
echo "Creating/updating Tailwind CSS templates..."
# Main layout
mkdir -p factchecking_tool/templates
cat > factchecking_tool/templates/base.html << 'EOL'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{% block title %}Claim Verifier{% endblock %}</title>
    <script src="https://cdn.tailwindcss.com"></script>
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;600;700&display=swap" rel="stylesheet">
    <style>
        body { font-family: 'Inter', sans-serif; }
    </style>
</head>
<body class="bg-gray-50 text-gray-900 min-h-screen flex flex-col">
    <!-- Navigation -->
    <nav class="bg-white border-b border-gray-200 shadow-sm">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
            <div class="flex justify-between h-16">
                <div class="flex">
                    <div class="flex-shrink-0 flex items-center">
                        <a href="{% url 'home' %}" class="text-xl font-bold text-indigo-600">VeriClaim</a>
                    </div>
                    <div class="hidden sm:ml-6 sm:flex sm:space-x-8">
                        <a href="{% url 'home' %}" class="border-indigo-500 text-gray-900 inline-flex items-center px-1 pt-1 border-b-2 text-sm font-medium">Dashboard</a>
                        {% if user.is_authenticated %}
                        <a href="{% url 'create_claim' %}" class="border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 inline-flex items-center px-1 pt-1 border-b-2 text-sm font-medium">Submit Claim</a>
                        {% endif %}
                    </div>
                </div>
                <div class="flex items-center">
                    {% if user.is_authenticated %}
                        <span class="text-sm text-gray-500 mr-4">
                            {{ user.username }}
                            {% if user.is_editor %}<span class="bg-purple-100 text-purple-800 text-xs px-2 py-0.5 rounded-full ml-1">Editor</span>{% endif %}
                        </span>
                        <form method="post" action="{% url 'logout' %}"><button type="submit" class="text-sm text-gray-500 hover:text-gray-900">Log out</button>{% csrf_token %}</form>
                    {% else %}
                        <a href="{% url 'login' %}" class="text-indigo-600 hover:text-indigo-900 text-sm font-medium">Log in</a>
                    {% endif %}
                </div>
            </div>
        </div>
    </nav>
    <main class="flex-grow max-w-7xl w-full mx-auto py-6 sm:px-6 lg:px-8">
        {% block content %}{% endblock %}
    </main>
    <footer class="bg-white border-t border-gray-200 mt-auto">
        <div class="max-w-7xl mx-auto py-6 px-4 overflow-hidden sm:px-6 lg:px-8">
            <p class="mt-1 text-center text-sm text-gray-500">&copy; 2024 Verification System.</p>
        </div>
    </footer>
</body>
</html>
EOL

# Dashboard/Claim List Template
mkdir -p factchecking_tool/claims/templates/claims
cat > factchecking_tool/claims/templates/claims/claim_list.html << 'EOL'
{% extends "base.html" %}

{% block title %}Claims Dashboard{% endblock %}

{% block content %}
<div class="bg-gray-50 min-h-screen">
    <div class="max-w-7xl mx-auto py-10 px-4 sm:px-6 lg:px-8">

        <!-- Header -->
        <div class="flex flex-col sm:flex-row justify-between items-center pb-6 border-b border-gray-200">
            <h1 class="text-3xl font-bold text-gray-900 mb-4 sm:mb-0">Claims Dashboard</h1>
            <a href="{% url 'create_claim' %}" class="w-full sm:w-auto inline-flex items-center justify-center px-6 py-3 border border-transparent text-base font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-transform transform hover:scale-105">
                <svg class="h-5 w-5 mr-2" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="currentColor">
                    <path fill-rule="evenodd" d="M10 3a1 1 0 011 1v5h5a1 1 0 110 2h-5v5a1 1 0 11-2 0v-5H4a1 1 0 110-2h5V4a1 1 0 011-1z" clip-rule="evenodd" />
                </svg>
                Submit New Claim
            </a>
        </div>

        <!-- Search Form -->
        <form method="get" class="bg-white p-4 my-6 rounded-lg shadow-sm border border-gray-200">
            <label for="id_title" class="sr-only">Search by Title</label>
            <div class="flex rounded-md shadow-sm">
                <input type="text" name="title" id="id_title" class="flex-1 block w-full rounded-none rounded-l-md sm:text-sm border-gray-300 focus:ring-indigo-500 focus:border-indigo-500" placeholder="Search by claim title..." value="{{ filter.form.title.value|default_if_none:'' }}">
                <button type="submit" class="inline-flex items-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-r-md text-gray-700 bg-gray-50 hover:bg-gray-100 focus:outline-none focus:ring-1 focus:ring-indigo-500 focus:border-indigo-500">
                    <svg class="h-5 w-5 text-gray-400" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="currentColor">
                        <path fill-rule="evenodd" d="M9 3.5a5.5 5.5 0 100 11 5.5 5.5 0 000-11zM2 9a7 7 0 1112.452 4.391l3.328 3.329a.75.75 0 11-1.06 1.06l-3.329-3.328A7 7 0 012 9z" clip-rule="evenodd" />
                    </svg>
                </button>
            </div>
        </form>

        <!-- Claims Grid -->
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            {% for claim in filter.qs %}
            <div class="bg-white rounded-lg shadow-md border border-gray-200 overflow-hidden hover:shadow-xl transition-shadow duration-300">
                <a href="{% url 'claim_detail' claim.id %}" class="block h-full">
                    <div class="p-6 flex flex-col justify-between h-full">
                        <div>
                            <div class="flex items-start justify-between mb-2">
                                <h2 class="text-lg font-semibold text-gray-800 leading-tight truncate pr-4">{{ claim.title }}</h2>
                                {% if claim.status == 'VE' %}
                                    <span class="flex-shrink-0 px-2.5 py-0.5 inline-flex text-xs leading-5 font-semibold rounded-full bg-green-100 text-green-800">Verified</span>
                                {% elif claim.status == 'RE' %}
                                    <span class="flex-shrink-0 px-2.5 py-0.5 inline-flex text-xs leading-5 font-semibold rounded-full bg-red-100 text-red-800">False</span>
                                {% elif claim.status == 'NI' %}
                                    <span class="flex-shrink-0 px-2.5 py-0.5 inline-flex text-xs leading-5 font-semibold rounded-full bg-yellow-100 text-yellow-800">Needs Info</span>
                                {% else %}
                                    <span class="flex-shrink-0 px-2.5 py-0.5 inline-flex text-xs leading-5 font-semibold rounded-full bg-gray-100 text-gray-800">Unverified</span>
                                {% endif %}
                            </div>
                            <p class="text-sm text-gray-600 line-clamp-3">{{ claim.description }}</p>
                        </div>
                        <div class="mt-4 pt-4 border-t border-gray-200">
                            <p class="text-xs text-gray-500">Submitted by <span class="font-medium text-gray-700">{{ claim.author.username }}</span> on {{ claim.created_at|date:"M d, Y" }}</p>
                        </div>
                    </div>
                </a>
            </div>
            {% empty %}
            <div class="col-span-1 md:col-span-2 lg:col-span-3 text-center py-12">
                <div class="bg-white p-8 rounded-lg shadow-sm border border-gray-200">
                    <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" viewBox="0 0 24 24" stroke="currentColor" aria-hidden="true">
                        <path vector-effect="non-scaling-stroke" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
                    </svg>
                    <h3 class="mt-2 text-sm font-medium text-gray-900">No Claims Found</h3>
                    <p class="mt-1 text-sm text-gray-500">
                        {% if filter.form.title.value %}
                            No claims match your search for "{{ filter.form.title.value }}".
                        {% else %}
                            Get started by submitting a new claim.
                        {% endif %}
                    </p>
                </div>
            </div>
            {% endfor %}
        </div>
    </div>
</div>
{% endblock %}
EOL

# Create Claim Form Template
mkdir -p factchecking_tool/claims/templates/claims
cat > factchecking_tool/claims/templates/claims/create_claim.html << 'EOL'
{% extends "base.html" %}

{% block content %}
<div class="bg-white py-8 px-4 shadow sm:rounded-lg sm:px-10">
    <h2 class="mb-6 text-center text-3xl font-extrabold text-gray-900">Submit a New Claim</h2>
    <form class="space-y-6" method="POST">
        {% csrf_token %}
        <div>
            <label for="{{ form.title.id_for_label }}" class="block text-sm font-medium text-gray-700">{{ form.title.label }}</label>
            <div class="mt-1">
                {{ form.title }}
            </div>
            {% if form.title.errors %}<div class="text-red-500 text-sm mt-1">{{ form.title.errors }}</div>{% endif %}
        </div>
        <div>
            <label for="{{ form.description.id_for_label }}" class="block text-sm font-medium text-gray-700">{{ form.description.label }}</label>
            <div class="mt-1">
                {{ form.description }}
            </div>
            {% if form.description.errors %}<div class="text-red-500 text-sm mt-1">{{ form.description.errors }}</div>{% endif %}
        </div>
        <hr/>
        <h3 class="text-xl font-bold text-gray-900">Initial Evidence</h3>
        <p class="text-sm text-gray-500">Optionally provide one piece of evidence to support your claim.</p>
        <div>
            <label for="{{ form.evidence_url.id_for_label }}" class="block text-sm font-medium text-gray-700">{{ form.evidence_url.label }}</label>
            <div class="mt-1">
                {{ form.evidence_url }}
            </div>
            {% if form.evidence_url.errors %}<div class="text-red-500 text-sm mt-1">{{ form.evidence_url.errors }}</div>{% endif %}
        </div>
        <div>
            <label for="{{ form.evidence_description.id_for_label }}" class="block text-sm font-medium text-gray-700">{{ form.evidence_description.label }}</label>
            <div class="mt-1">
                {{ form.evidence_description }}
            </div>
            {% if form.evidence_description.errors %}<div class="text-red-500 text-sm mt-1">{{ form.evidence_description.errors }}</div>{% endif %}
        </div>
        <div>
            <button type="submit" class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500">
                Submit Claim
            </button>
        </div>
    </form>
</div>
{% endblock %}
EOL

# Login Page Template
mkdir -p factchecking_tool/templates/registration
cat > factchecking_tool/templates/registration/login.html << 'EOL'
{% extends "base.html" %}

{% block content %}
<div class="min-h-full flex flex-col justify-center py-12 sm:px-6 lg:px-8">
    <div class="sm:mx-auto sm:w-full sm:max-w-md">
        <h2 class="mt-6 text-center text-3xl font-extrabold text-gray-900">Sign in to your account</h2>
    </div>
    <div class="mt-8 sm:mx-auto sm:w-full sm:max-w-md">
        <div class="bg-white py-8 px-4 shadow sm:rounded-lg sm:px-10">
            <form class="space-y-6" action="{% url 'login' %}" method="POST">
                {% csrf_token %}
                {% if form.errors %}<div class="bg-red-50 border border-red-200 text-red-600 px-4 py-3 rounded relative" role="alert"><strong class="font-bold">Error!</strong><span class="block sm:inline"> Invalid username or password.</span></div>{% endif %}
                <div>
                    <label for="id_username" class="block text-sm font-medium text-gray-700">Username</label>
                    <div class="mt-1"><input id="id_username" name="username" type="text" required class="appearance-none block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm placeholder-gray-400 focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"></div>
                </div>
                <div>
                    <label for="id_password" class="block text-sm font-medium text-gray-700">Password</label>
                    <div class="mt-1"><input id="id_password" name="password" type="password" required class="appearance-none block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm placeholder-gray-400 focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"></div>
                </div>
                <div><button type="submit" class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500">Sign in</button></div>
            </form>
        </div>
    </div>
</div>
{% endblock %}
EOL

# 5. Create/Overwrite Global URL Configuration
echo "Creating global URL configuration in config/urls.py..."
cat > factchecking_tool/config/urls.py << 'EOL'
from django.contrib import admin
from django.urls import path, include
from rest_framework.routers import DefaultRouter
from claims.views import ClaimViewSet, create_claim_view, claim_detail_view, verify_claim_view, claim_list_view

router = DefaultRouter()
router.register(r'claims', ClaimViewSet, basename='api-claim')

urlpatterns = [
    path('admin/', admin.site.urls),
    path('accounts/', include('django.contrib.auth.urls')),
    path('', claim_list_view, name='home'),
    path('claims/create/', create_claim_view, name='create_claim'),
    path('claims/<int:claim_id>/', claim_detail_view, name='claim_detail'),
    path('claims/<int:claim_id>/verify/', verify_claim_view, name='verify_claim'),
    path('api/', include(router.urls)),
]
EOL

# 6. Git Commit
echo "Committing Phase 4 changes..."
git add .
git commit -m "Phase 4: Implement full frontend with search and forms"

echo "--- Phase 4 Setup Complete ---"

# Create Claim Detail Template
echo "Creating claim detail template..."
mkdir -p factchecking_tool/claims/templates/claims
cat > factchecking_tool/claims/templates/claims/detail.html << 'TEMPLATE_EOF'
{% extends "base.html" %}

{% block content %}
<div class="bg-white shadow overflow-hidden sm:rounded-lg">
    <div class="px-4 py-5 sm:px-6">
        <div class="flex items-center justify-between">
            <h1 class="text-3xl font-bold text-gray-900">{{ claim.title }}</h1>
            <div>
                {% if claim.status == 'VE' %}<span class="px-3 py-1 inline-flex text-sm leading-5 font-semibold rounded-full bg-green-100 text-green-800">Verified</span>
                {% elif claim.status == 'RE' %}<span class="px-3 py-1 inline-flex text-sm leading-5 font-semibold rounded-full bg-red-100 text-red-800">False</span>
                {% elif claim.status == 'NI' %}<span class="px-3 py-1 inline-flex text-sm leading-5 font-semibold rounded-full bg-yellow-100 text-yellow-800">Needs Info</span>
                {% else %}<span class="px-3 py-1 inline-flex text-sm leading-5 font-semibold rounded-full bg-gray-100 text-gray-800">Unverified</span>{% endif %}
            </div>
        </div>
        <p class="mt-1 max-w-2xl text-sm text-gray-500">Submitted by {{ claim.author.username }} on {{ claim.created_at|date:"F d, Y" }}</p>
    </div>
    <div class="border-t border-gray-200 px-4 py-5 sm:p-0">
        <dl class="sm:divide-y sm:divide-gray-200">
            <div class="py-4 sm:py-5 sm:grid sm:grid-cols-3 sm:gap-4 sm:px-6">
                <dt class="text-sm font-medium text-gray-500">Description</dt>
                <dd class="mt-1 text-sm text-gray-900 sm:mt-0 sm:col-span-2">{{ claim.description|linebreaks }}</dd>
            </div>

            <div class="py-4 sm:py-5 sm:grid sm:grid-cols-3 sm:gap-4 sm:px-6">
                <dt class="text-sm font-medium text-gray-500">Evidence</dt>
                <dd class="mt-1 text-sm text-gray-900 sm:mt-0 sm:col-span-2">
                    <ul class="border border-gray-200 rounded-md divide-y divide-gray-200">
                        {% for ev in claim.evidence.all %}
                        <li class="pl-3 pr-4 py-3 flex items-center justify-between text-sm">
                            <div class="w-0 flex-1 flex items-center">
                                <span class="ml-2 flex-1 w-0 truncate">
                                    <a href="{{ ev.url }}" target="_blank" class="font-medium text-indigo-600 hover:text-indigo-500">{{ ev.url|default:"No URL provided" }}</a>
                                </span>
                            </div>
                            <div class="ml-4 flex-shrink-0">
                                <p class="text-gray-500">{{ ev.description|truncatewords:15 }}</p>
                            </div>
                        </li>
                        {% empty %}
                        <li class="pl-3 pr-4 py-3 text-sm text-gray-500">No evidence submitted yet.</li>
                        {% endfor %}
                    </ul>
                </dd>
            </div>
        </dl>
    </div>
</div>

{% if user.is_staff or user.is_editor %}
<div class="mt-8 bg-white shadow overflow-hidden sm:rounded-lg">
    <div class="px-4 py-5 sm:px-6">
        <h2 class="text-2xl font-bold text-gray-900">Verification Tool</h2>
        <a href="{% url 'verify_claim' claim.id %}" class="mt-2 inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700">
            Verify This Claim
        </a>
    </div>
</div>
{% endif %}

{% endblock %}
TEMPLATE_EOF

# Create Verify Tool Template
echo "Creating verify tool template..."
mkdir -p factchecking_tool/claims/templates/claims
cat > factchecking_tool/claims/templates/claims/verify_tool.html << 'TEMPLATE_EOF'
{% extends "base.html" %}

{% block content %}
<div class="bg-white py-8 px-4 shadow sm:rounded-lg sm:px-10">
    <h2 class="mb-6 text-center text-3xl font-extrabold text-gray-900">Verify Claim: "{{ claim.title }}"</h2>
    <form class="space-y-6" method="POST" action="{% url 'verify_claim' claim.id %}">
        {% csrf_token %}
        <div>
            <label for="id_status" class="block text-sm font-medium text-gray-700">New Status</label>
            <select id="id_status" name="status" class="mt-1 block w-full pl-3 pr-10 py-2 text-base border-gray-300 focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm rounded-md">
                {% for value, display in claim.VerificationStatus.choices %}
                <option value="{{ value }}" {% if value == claim.status %}selected{% endif %}>{{ display }}</option>
                {% endfor %}
            </select>
        </div>

        <div>
            <label for="id_notes" class="block text-sm font-medium text-gray-700">Verification Notes</label>
            <div class="mt-1">
                <textarea id="id_notes" name="notes" rows="4" class="shadow-sm block w-full focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm border border-gray-300 rounded-md" required></textarea>
            </div>
            <p class="mt-2 text-sm text-gray-500">Explain why you are changing the status.</p>
        </div>

        <div>
            <button type="submit" class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500">
                Save Verification
            </button>
        </div>
    </form>
</div>
{% endblock %}
TEMPLATE_EOF
