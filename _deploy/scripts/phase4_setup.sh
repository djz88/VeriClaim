#!/bin/bash
# This script performs the setup for Phase 4: Frontend Views and Templates.

set -e

echo "--- Starting Phase 4 Setup ---"

# Activate the virtual environment
echo "Activating virtual environment..."
source factchecking_tool/venv/bin/activate

# Create frontend forms and views
echo "Creating forms and views for claims app..."
cp "$(dirname "$SCRIPT_DIR")/src/claims_forms.py" factchecking_tool/claims/forms.py

cp "$(dirname "$SCRIPT_DIR")/src/claims_views.py" factchecking_tool/claims/views.py

echo "Creating views and urls for users app..."
cp "$(dirname "$SCRIPT_DIR")/src/users_views.py" factchecking_tool/users/views.py
cp "$(dirname "$SCRIPT_DIR")/src/users_urls.py" factchecking_tool/users/urls.py

echo "Creating test files..."
cp "$(dirname "$SCRIPT_DIR")/src/users_tests.py" factchecking_tool/users/tests.py
cp "$(dirname "$SCRIPT_DIR")/src/claims_tests.py" factchecking_tool/claims/tests.py

# Create templates
echo "Creating templates for claims app..."
mkdir -p factchecking_tool/claims/templates/claims
mkdir -p factchecking_tool/users/templates/users

cat > factchecking_tool/users/templates/users/user_profile.html << EOL
{% extends "base.html" %}

{% block content %}
<div class="container mt-4">
    <div class="row">
        <div class="col-md-3 text-center">
            {% if profile.avatar %}
                <img src="{{ profile.avatar.url }}" class="img-fluid rounded-circle mb-3" alt="{{ profile.username }}'s avatar">
            {% else %}
                <div class="bg-secondary rounded-circle mb-3" style="width: 150px; height: 150px; margin: auto;"></div>
            {% endif %}
            <h3>{{ profile.username }}</h3>
            <p>Reputation: {{ profile.reputation_score }}</p>
        </div>
        <div class="col-md-9">
            <h4>Bio</h4>
            <p>{{ profile.bio|linebreaksbr }}</p>
            <hr>
            <h4>Claims Submitted</h4>
            <div class="list-group">
                {% for claim in claims %}
                    <a href="{% url 'claims:claim_detail' claim.pk %}" class="list-group-item list-group-item-action">
                        {{ claim.title }}
                    </a>
                {% empty %}
                    <p>{{ profile.username }} has not submitted any claims yet.</p>
                {% endfor %}
            </div>
        </div>
    </div>
</div>
{% endblock %}
EOL


cat > factchecking_tool/claims/templates/claims/claim_list.html << EOL
{% extends "base.html" %}

{% block content %}
<div class="container mt-4">
    <h2>All Claims</h2>
    <div class="list-group">
        {% for claim in claims %}
            {% with status_class=claim.get_status_display|lower %}
            <a href="{% url 'claims:claim_detail' claim.pk %}" class="list-group-item list-group-item-action mb-3 border-2 
                {% if claim.status == 'VE' %}border-success{% elif claim.status == 'RE' %}border-danger{% else %}border-secondary{% endif %}">
                <div class="d-flex w-100 justify-content-between">
                    <h5 class="mb-1">{{ claim.title }}</h5>
                    <small>{{ claim.created_at|timesince }} ago</small>
                </div>
                <p class="mb-1">{{ claim.description|truncatewords:20 }}</p>
                <div class="d-flex w-100 justify-content-between align-items-center">
                    <small>
                        <strong>Status:</strong>
                        <span class="badge 
                            {% if claim.status == 'VE' %}bg-success{% elif claim.status == 'RE' %}bg-danger{% else %}bg-secondary{% endif %}">
                            {{ claim.get_status_display }}
                        </span>
                    </small>
                    <div>
                        {% for tag in claim.tags.all %}
                            <span class="badge rounded-pill" style="background-color: {{ tag.color_hex }}">{{ tag.name }}</span>
                        {% endfor %}
                    </div>
                </div>
            </a>
            {% endwith %}
        {% empty %}
            <p>No claims have been submitted yet.</p>
        {% endfor %}
    </div>
</div>
{% endblock %}
EOL

cat > factchecking_tool/claims/templates/claims/claim_form.html << EOL
{% extends "base.html" %}
{% load i18n %}

{% block content %}
<div class="container mt-4">
    <h2>{% if object %}Edit Claim{% else %}Create a New Claim{% endif %}</h2>
    <form method="post" novalidate>
        {% csrf_token %}

        {% if form.non_field_errors or formset.non_form_errors %}
        <div class="alert alert-danger">
            {{ form.non_field_errors }}
            {{ formset.non_form_errors }}
        </div>
        {% endif %}

        {% for field in form %}
            <div class="mb-3">
                <label for="{{ field.id_for_label }}" class="form-label">{{ field.label }}</label>
                {{ field }}
                {% if field.help_text %}
                    <small class="form-text text-muted">{{ field.help_text }}</small>
                {% endif %}
                {% for error in field.errors %}
                    <div class="invalid-feedback d-block">{{ error }}</div>
                {% endfor %}
            </div>
        {% endfor %}

        <hr>
        <h3>Evidence</h3>
        
        {{ formset.management_form }}
        {% for error in formset.non_form_errors %}
            <div class="alert alert-danger">{{ error }}</div>
        {% endfor %}
        
        {% for form in formset %}
            <div class="evidence-form border rounded p-3 mb-3">
                {% if form.non_field_errors %}
                    <div class="alert alert-danger">{{ form.non_field_errors }}</div>
                {% endif %}
                {% for field in form.visible_fields %}
                    <div class="mb-3">
                        {% if field.name == 'is_primary' or field.name == 'DELETE' %}
                            <div class="form-check">
                                {{ field }}
                                <label class="form-check-label" for="{{ field.id_for_label }}">
                                    {{ field.label }}
                                </label>
                            </div>
                        {% else %}
                            <label for="{{ field.id_for_label }}" class="form-label">{{ field.label }}</label>
                            {{ field }}
                        {% endif %}
                        {% for error in field.errors %}
                            <div class="invalid-feedback d-block">{{ error }}</div>
                        {% endfor %}
                    </div>
                {% endfor %}
                {% for field in form.hidden_fields %}{{ field }}{% endfor %}
            </div>
        {% endfor %}
        
        <button type="submit" class="btn btn-primary">{% if object %}Save Changes{% else %}Submit Claim{% endif %}</button>
    </form>
</div>
{% endblock %}
EOL

cat > factchecking_tool/claims/templates/claims/claim_detail.html << EOL
{% extends "base.html" %}

{% block content %}
<div class="container mt-4">
    <h2>{{ object.title }}</h2>
    <p><strong>Status:</strong> {{ object.get_status_display }}</p>
    <p><strong>Author:</strong> {{ object.author.username }}</p>
    <hr>
    <h4>Description</h4>
    <p>{{ object.description }}</p>
    <h4>Verification Context</h4>
    <p>{{ object.verification_context }}</p>
    <hr>
    <h4>Evidence</h4>
    <ul>
    {% for evidence in object.evidence.all %}
        <li><a href="{{ evidence.url }}">{{ evidence.url }}</a> - {{ evidence.description }} {% if evidence.is_primary %}(Primary){% endif %}</li>
    {% empty %}
        <li>No evidence provided.</li>
    {% endfor %}
    </ul>

    {% if user.is_authenticated and user == object.author and object.status == 'DR' %}
    <hr>
    <h4>Actions</h4>
    <div class="d-flex">
        <a href="{% url 'claims:claim_edit' object.pk %}" class="btn btn-secondary me-2">Edit Claim</a>
        <form action="{% url 'claims:claim_publish' object.pk %}" method="post">
            {% csrf_token %}
            <button type="submit" class="btn btn-success">Publish Claim</button>
        </form>
    </div>
    {% endif %}

    {% if user.is_authenticated and user.is_verified_editor %}
    <hr>
    <h4>Editor Actions</h4>
    <div class="d-flex">
        <form action="{% url 'claims:update_status' object.pk %}" method="post" class="me-2">
            {% csrf_token %}
            <input type="hidden" name="status" value="VE">
            <button type="submit" class="btn btn-success">Verify</button>
        </form>
        <form action="{% url 'claims:update_status' object.pk %}" method="post">
            {% csrf_token %}
            <input type="hidden" name="status" value="RE">
            <button type="submit" class="btn btn-danger">Reject</button>
        </form>
    </div>
    {% endif %}
</div>
{% endblock %}
EOL

cat > factchecking_tool/claims/templates/claims/search_results.html << EOL
{% extends "base.html" %}

{% block content %}
<div class="container mt-4">
    <h2>Search Results for "{{ request.GET.q }}"</h2>
    <div class="list-group">
        {% for claim in claims %}
            <a href="{% url 'claims:claim_detail' claim.pk %}" class="list-group-item list-group-item-action">
                <div class="d-flex w-100 justify-content-between">
                    <h5 class="mb-1">{{ claim.title }}</h5>
                    <small>{{ claim.created_at|timesince }} ago</small>
                </div>
                <p class="mb-1">{{ claim.description|truncatewords:20 }}</p>
                <small>Status: {{ claim.get_status_display }}</small>
            </a>
        {% empty %}
            <p>No claims found matching your search.</p>
        {% endfor %}
    </div>
</div>
{% endblock %}
EOL

cat > factchecking_tool/users/templates/users/notification_list.html << EOL
{% extends "base.html" %}

{% block content %}
<div class="container mt-4">
    <h2>Your Notifications</h2>
    <div class="list-group">
        {% for notification in notifications %}
            <a href="{% url 'users:mark_notification_read' notification.pk %}" class="list-group-item list-group-item-action {% if not notification.is_read %}list-group-item-info{% endif %}">
                <div class="d-flex w-100 justify-content-between">
                    <p class="mb-1">{{ notification.verb }}</p>
                    <small>{{ notification.created_at|timesince }} ago</small>
                </div>
            </a>
        {% empty %}
            <p>You have no notifications.</p>
        {% endfor %}
    </div>
</div>
{% endblock %}
EOL

# Create a base template
mkdir -p factchecking_tool/templates

# Ensure the static directory exists for custom CSS
echo "Creating static directories for CSS..."
mkdir -p factchecking_tool/static/css

# Copy custom CSS
echo "Copying custom_styles.css to static/css/base.css..."
cp "$(dirname "$SCRIPT_DIR")/src/custom_styles.css" factchecking_tool/static/css/base.css

cat > factchecking_tool/templates/base.html << EOL
{% load static %}<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>VeriClaim</title>
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.2/dist/css/bootstrap.min.css" rel="stylesheet">
    <link rel="stylesheet" href="{% static 'css/base.css' %}">
</head>
<body>
    <nav class="navbar navbar-expand-lg navbar-light bg-light">
        <div class="container">
            <a class="navbar-brand" href="{% url 'claims:claim_list' %}">VeriClaim</a>
            <div class="collapse navbar-collapse">
                <ul class="navbar-nav me-auto">
                    <li class="nav-item">
                        <a class="nav-link" href="{% url 'claims:claim_create' %}">New Claim</a>
                    </li>
                </ul>
                <form class="d-flex" action="/search/" method="get">
                    <input class="form-control me-2" type="search" name="q" placeholder="Search Claims..." aria-label="Search">
                    <button class="btn btn-outline-success" type="submit">Search</button>
                </form>
                <ul class="navbar-nav ms-auto">
                    {% if user.is_authenticated %}
                        <li class="nav-item">
                            <a class="nav-link" href="{% url 'users:notifications' %}">Notifications <span class="badge bg-danger">{{ unread_notifications_count }}</span></a>
                        </li>
                        <li class="nav-item">
                            <a class="nav-link" href="{% url 'users:profile' user.username %}">{{ user.username }}</a>
                        </li>
                    {% else %}
                        <li class="nav-item">
                            <a class="nav-link" href="{% url 'account_login' %}">Login</a>
                        </li>
                    {% endif %}
                </ul>
            </div>
        </div>
    </nav>
    <main class="container">
        <div class="row">
            <div class="col-md-3">
                <div class="list-group">
                    <a href="{% url 'claims:claim_list' %}" class="list-group-item list-group-item-action {% if not request.GET.tag %}active{% endif %}">All Tags</a>
                    {% for tag in all_tags %}
                        <a href="{% url 'claims:claim_list' %}?tag={{ tag.slug }}" class="list-group-item list-group-item-action {% if request.GET.tag == tag.slug %}active{% endif %}" style="border-left: 5px solid {{ tag.color_hex }};">
                            {{ tag.name }}
                        </a>
                    {% endfor %}
                </div>
            </div>
            <div class="col-md-9">
                {% block content %}
                {% endblock %}
            </div>
        </div>
    </main>
</body>
</html>
EOL

# Create templates for django-allauth
echo "Creating django-allauth templates..."
mkdir -p factchecking_tool/templates/account

# Login page
cat > factchecking_tool/templates/account/login.html << EOL
{% extends "base.html" %}
{% load i18n %}

{% block content %}
<div class="row justify-content-center">
    <div class="col-md-6">
        <div class="card mt-4">
            <div class="card-body">
                <h2 class="card-title">{% trans "Log In" %}</h2>
                <form class="login" method="POST" action="{% url 'account_login' %}">
                    {% csrf_token %}
                    {{ form.as_p }}
                    {% if redirect_field_value %}
                        <input type="hidden" name="{{ redirect_field_name }}" value="{{ redirect_field_value }}" />
                    {% endif %}
                    <button class="btn btn-primary" type="submit">{% trans "Sign In" %}</button>
                    <a class="button secondaryAction" href="{% url 'account_reset_password' %}">{% trans "Forgot Password?" %}</a>
                </form>
            </div>
        </div>
    </div>
</div>
{% endblock %}
EOL

# Signup page
cat > factchecking_tool/templates/account/signup.html << EOL
{% extends "base.html" %}
{% load i18n %}

{% block content %}
<div class="row justify-content-center">
    <div class="col-md-6">
        <div class="card mt-4">
            <div class="card-body">
                <h2 class="card-title">{% trans "Sign Up" %}</h2>
                <form class="signup" id="signup_form" method="post" action="{% url 'account_signup' %}">
                    {% csrf_token %}
                    {{ form.as_p }}
                    <button class="btn btn-primary" type="submit">{% trans "Sign Up" %}</button>
                </form>
            </div>
        </div>
    </div>
</div>
{% endblock %}
EOL

# Logout confirmation page
cat > factchecking_tool/templates/account/logout.html << EOL
{% extends "base.html" %}
{% load i18n %}

{% block content %}
<div class="row justify-content-center">
    <div class="col-md-6">
        <div class="card mt-4">
            <div class="card-body">
                <h2 class="card-title">{% trans "Sign Out" %}</h2>
                <p>{% trans 'Are you sure you want to sign out?' %}</p>
                <form method="post" action="{% url 'account_logout' %}">
                    {% csrf_token %}
                    <button class="btn btn-danger" type="submit">{% trans 'Sign Out' %}</button>
                </form>
            </div>
        </div>
    </div>
</div>
{% endblock %}
EOL

# Create urls.py for claims app
echo "Creating urls.py for claims app..."
cat > factchecking_tool/claims/urls.py << EOL
from django.urls import path
from .views import (
    ClaimCreateView, 
    ClaimDetailView, 
    ClaimListView, 
    UpdateClaimStatusView,
    ClaimUpdateView,
    PublishClaimView
)

app_name = 'claims'

urlpatterns = [
    path('', ClaimListView.as_view(), name='claim_list'),
    path('create/', ClaimCreateView.as_view(), name='claim_create'),
    path('<int:pk>/', ClaimDetailView.as_view(), name='claim_detail'),
    path('<int:pk>/edit/', ClaimUpdateView.as_view(), name='claim_edit'),
    path('<int:pk>/publish/', PublishClaimView.as_view(), name='claim_publish'),
    path('<int:pk>/update_status/', UpdateClaimStatusView.as_view(), name='update_status'),
]
EOL

# Update main urls.py to include claims urls
echo "Updating main urls.py..."
cat > factchecking_tool/config/urls.py << EOL
from django.contrib import admin
from django.urls import path, include
from django.conf import settings
from django.conf.urls.static import static
from claims.views import SearchView

urlpatterns = [
    path('admin/', admin.site.urls),
    path('accounts/', include('allauth.urls')),
    path('search/', SearchView.as_view(), name='search'),
    path('profile/', include('users.urls', namespace='users')),
    path('', include('claims.urls', namespace='claims')),
]

if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)

EOL

echo "--- Phase 4 Setup Complete ---"