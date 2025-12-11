#!/bin/bash
# This script performs the setup for Phase 4: Frontend Views and Templates.

set -e

# This script is sourced by setup.sh, so it inherits PROJECT_DIR and APP_DIR.
# The current working directory is PROJECT_DIR.

echo "--- Starting Phase 4 Setup ---"

# Activate the virtual environment
echo "Activating virtual environment..."
source "$APP_DIR/venv/bin/activate"

# Create frontend forms and views
echo "Creating forms and views for claims app..."
cp "$(dirname "$SCRIPT_DIR")/src/claims_forms.py" "$APP_DIR/claims/forms.py"
cp "$(dirname "$SCRIPT_DIR")/src/claims_views.py" "$APP_DIR/claims/views.py"

echo "Creating forms, views and urls for users app..."
cp "$(dirname "$SCRIPT_DIR")/src/users_forms.py" "$APP_DIR/users/forms.py"
cp "$(dirname "$SCRIPT_DIR")/src/users_views.py" "$APP_DIR/users/views.py"
cp "$(dirname "$SCRIPT_DIR")/src/users_urls.py" "$APP_DIR/users/urls.py"

echo "Creating test files..."
cp "$(dirname "$SCRIPT_DIR")/src/users_tests.py" "$APP_DIR/users/tests.py"
cp "$(dirname "$SCRIPT_DIR")/src/claims_tests.py" "$APP_DIR/claims/tests.py"

# Create templates
echo "Creating templates for claims app..."
mkdir -p "$APP_DIR/claims/templates/claims"
mkdir -p "$APP_DIR/users/templates/users"

# user_profile.html
cat > "$APP_DIR/users/templates/users/user_profile.html" << EOL
{% extends "base.html" %}
{% load i18n %}

{% block content %}
<div class="bg-white dark:bg-gray-800 shadow overflow-hidden sm:rounded-lg">
    <div class="px-4 py-5 sm:px-6">
        <div class="flex items-center space-x-4">
            {% if profile.avatar %}
                <img class="h-16 w-16 rounded-full" src="{{ profile.avatar.url }}" alt="{% blocktrans %}{{ profile.username }}'s avatar{% endblocktrans %}">
            {% else %}
                <span class="inline-block h-16 w-16 rounded-full overflow-hidden bg-gray-100 dark:bg-gray-700">
                    <svg class="h-full w-full text-gray-300 dark:text-gray-500" fill="currentColor" viewBox="0 0 24 24">
                        <path d="M24 20.993V24H0v-2.993A14.977 14.977 0 0112.004 15c4.904 0 9.26 2.354 11.996 5.993zM16.002 8.999a4 4 0 11-8 0 4 4 0 018 0z" />
                    </svg>
                </span>
            {% endif %}
            <div>
                <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">{{ profile.username }}</h3>
                <p class="text-sm text-gray-500 dark:text-gray-400">{% blocktrans %}Reputation Score: {{ profile.reputation_score }}{% endblocktrans %}</p>
            </div>
        </div>
    </div>
    <div class="border-t border-gray-200 dark:border-gray-700 px-4 py-5 sm:p-0">
        <dl class="sm:divide-y sm:divide-gray-200 dark:sm:divide-gray-700">
            <div class="py-4 sm:py-5 sm:grid sm:grid-cols-3 sm:gap-4 sm:px-6">
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">{% translate "Bio" %}</dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-gray-200 sm:mt-0 sm:col-span-2">
                    {% if profile.bio %}
                        {{ profile.bio|linebreaksbr }}
                    {% else %}
                        {% translate "No bio provided." %}
                    {% endif %}
                </dd>
            </div>
            <div class="py-4 sm:py-5 sm:grid sm:grid-cols-3 sm:gap-4 sm:px-6">
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">{% translate "Submitted Claims" %}</dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-gray-200 sm:mt-0 sm:col-span-2">
                    <ul class="divide-y divide-gray-200 dark:divide-gray-700">
                        {% for claim in claims %}
                            <li class="py-2">
                                <a href="{% url 'claims:claim_detail' claim.pk %}" class="text-indigo-600 dark:text-indigo-400 hover:text-indigo-900 dark:hover:text-indigo-300">{{ claim.statement|truncatechars:80 }}</a>
                            </li>
                        {% empty %}
                            <li class="py-2 text-gray-500 dark:text-gray-400">{% blocktrans %}{{ profile.username }} has not submitted any claims yet.{% endblocktrans %}</li>
                        {% endfor %}
                    </ul>
                </dd>
            </div>
        </dl>
    </div>
</div>
{% endblock %}
EOL

# claim_list.html
cat > "$APP_DIR/claims/templates/claims/claim_list.html" << EOL
{% extends "base.html" %}
{% load i18n %}
{% block content %}
<div class="px-4 sm:px-0">
    <div class="flex justify-between items-center mb-6">
        <h1 class="text-2xl font-bold text-gray-900 dark:text-white">{% translate "Latest Claims" %}</h1>
        <a href="{% url 'claims:claim_create' %}" class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500">
            {% translate "+ New Claim" %}
        </a>
    </div>

    <!-- Search Form -->
    <div class="my-4">
        <form action="{% url 'search' %}" method="get" class="flex items-center space-x-2">
            <input type="text" name="q" placeholder="{% translate "Search claims..." %}" class="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm placeholder-gray-400 focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white" value="{{ request.GET.q }}">
            <button type="submit" class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700">{% translate "Search" %}</button>
        </form>
    </div>

    <!-- Filter UI -->
    <div class="space-y-4 mb-6 p-4 bg-gray-100 dark:bg-gray-800 rounded-lg">
        <div class="flex flex-wrap items-center gap-x-4 gap-y-2">
            <span class="text-sm font-medium text-gray-700 dark:text-gray-300">{% translate "Filter by tag:" %}</span>
            <a href="?{% if request.GET.truthfulness %}truthfulness={{ request.GET.truthfulness }}{% endif %}{% if request.GET.process %}&process={{ request.GET.process }}{% endif %}" class="inline-block rounded-full items-center px-3 py-1 text-sm font-semibold {% if not request.GET.tag %} bg-indigo-600 text-white {% else %} bg-gray-200 text-gray-700 hover:bg-gray-300 dark:bg-gray-700 dark:text-gray-300 dark:hover:bg-gray-600 {% endif %}">{% translate "All Tags" %}</a>
            {% for tag in all_tags %}
                <a href="?tag={{ tag.slug }}{% if request.GET.truthfulness %}&truthfulness={{ request.GET.truthfulness }}{% endif %}{% if request.GET.process %}&process={{ request.GET.process }}{% endif %}" class="inline-block rounded-full items-center px-3 py-1 text-sm font-semibold text-white {% if request.GET.tag == tag.slug %} ring-2 ring-offset-2 ring-indigo-500 {% endif %}" style="background-color: {{ tag.color_hex }};">
                    {{ tag.name }}
                </a>
            {% endfor %}
        </div>
        <div class="flex flex-wrap items-center gap-x-2 gap-y-2">
            <span class="text-sm font-medium text-gray-700 dark:text-gray-300">{% translate "Truthfulness:" %}</span>
            <a href="?{% if request.GET.tag %}tag={{ request.GET.tag }}{% endif %}{% if request.GET.process %}&process={{ request.GET.process }}{% endif %}" class="px-2 py-0.5 text-xs rounded-md {% if not request.GET.truthfulness %} bg-indigo-500 text-white {% else %} bg-gray-200 text-gray-600 dark:bg-gray-700 dark:text-gray-300 {% endif %}">{% translate "All" %}</a>
            <a href="?truthfulness=TR{% if request.GET.tag %}&tag={{ request.GET.tag }}{% endif %}{% if request.GET.process %}&process={{ request.GET.process }}{% endif %}" class="px-2 py-0.5 text-xs rounded-md {% if request.GET.truthfulness == 'TR' %} bg-green-500 text-white {% else %} bg-gray-200 text-gray-600 dark:bg-gray-700 dark:text-gray-300 {% endif %}">{% translate "True" %}</a>
            <a href="?truthfulness=FA{% if request.GET.tag %}&tag={{ request.GET.tag }}{% endif %}{% if request.GET.process %}&process={{ request.GET.process }}{% endif %}" class="px-2 py-0.5 text-xs rounded-md {% if request.GET.truthfulness == 'FA' %} bg-red-500 text-white {% else %} bg-gray-200 text-gray-600 dark:bg-gray-700 dark:text-gray-300 {% endif %}">{% translate "False" %}</a>
            <a href="?truthfulness=NI{% if request.GET.tag %}&tag={{ request.GET.tag }}{% endif %}{% if request.GET.process %}&process={{ request.GET.process }}{% endif %}" class="px-2 py-0.5 text-xs rounded-md {% if request.GET.truthfulness == 'NI' %} bg-yellow-500 text-white {% else %} bg-gray-200 text-gray-600 dark:bg-gray-700 dark:text-gray-300 {% endif %}">{% translate "Needs Info" %}</a>
        </div>
        <div class="flex flex-wrap items-center gap-x-2 gap-y-2">
            <span class="text-sm font-medium text-gray-700 dark:text-gray-300">{% translate "Process:" %}</span>
            <a href="?{% if request.GET.tag %}tag={{ request.GET.tag }}{% endif %}{% if request.GET.truthfulness %}&truthfulness={{ request.GET.truthfulness }}{% endif %}" class="px-2 py-0.5 text-xs rounded-md {% if not request.GET.process %} bg-indigo-500 text-white {% else %} bg-gray-200 text-gray-600 dark:bg-gray-700 dark:text-gray-300 {% endif %}">{% translate "All" %}</a>
            <a href="?process=VH{% if request.GET.tag %}&tag={{ request.GET.tag }}{% endif %}{% if request.GET.truthfulness %}&truthfulness={{ request.GET.truthfulness }}{% endif %}" class="px-2 py-0.5 text-xs rounded-md {% if request.GET.process == 'VH' %} bg-blue-500 text-white {% else %} bg-gray-200 text-gray-600 dark:bg-gray-700 dark:text-gray-300 {% endif %}">{% translate "Human" %}</a>
            <a href="?process=VA{% if request.GET.tag %}&tag={{ request.GET.tag }}{% endif %}{% if request.GET.truthfulness %}&truthfulness={{ request.GET.truthfulness }}{% endif %}" class="px-2 py-0.5 text-xs rounded-md {% if request.GET.process == 'VA' %} bg-purple-500 text-white {% else %} bg-gray-200 text-gray-600 dark:bg-gray-700 dark:text-gray-300 {% endif %}">{% translate "AI" %}</a>
            <a href="?process=UN{% if request.GET.tag %}&tag={{ request.GET.tag }}{% endif %}{% if request.GET.truthfulness %}&truthfulness={{ request.GET.truthfulness }}{% endif %}" class="px-2 py-0.5 text-xs rounded-md {% if request.GET.process == 'UN' %} bg-gray-500 text-white {% else %} bg-gray-200 text-gray-600 dark:bg-gray-700 dark:text-gray-300 {% endif %}">{% translate "Unverified" %}</a>
        </div>
    </div>

    <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <ul class="divide-y divide-gray-200 dark:divide-gray-700">
            {% for claim in claims %}
            <li class="hover:bg-gray-50 dark:hover:bg-gray-700 transition duration-150 ease-in-out">
                <a href="{% url 'claims:claim_detail' claim.pk %}" class="block focus:outline-none px-4 py-4 sm:px-6">
                    <div class="flex items-center justify-between">
                        <p class="text-sm font-medium text-indigo-600 dark:text-indigo-400 truncate">
                            {{ claim.statement|truncatechars:100 }}
                        </p>
                        <div class="ml-2 flex-shrink-0 flex">
                        <div class="ml-2 flex-shrink-0 flex items-center space-x-2">
                            {% if claim.truthfulness_status == 'TR' %}
                                <span class="px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-green-100 text-green-800 dark:bg-green-800 dark:text-green-100">{% translate "True" %}</span>
                            {% elif claim.truthfulness_status == 'FA' %}
                                <span class="px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-red-100 text-red-800 dark:bg-red-800 dark:text-red-100">{% translate "False" %}</span>
                            {% elif claim.truthfulness_status == 'NI' %}
                                <span class="px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-yellow-100 text-yellow-800 dark:bg-yellow-800 dark:text-yellow-100">{% translate "Needs Info" %}</span>
                            {% endif %}

                            {% if claim.process_status == 'VH' %}
                                <span class="px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-blue-100 text-blue-800 dark:bg-blue-800 dark:text-blue-100">{% translate "Human Verified" %}</span>
                            {% elif claim.process_status == 'VA' %}
                                <span class="px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-purple-100 text-purple-800 dark:bg-purple-800 dark:text-purple-100">{% translate "AI Verified" %}</span>
                            {% elif claim.process_status == 'UN' %}
                                <span class="px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300">{% translate "Unverified" %}</span>
                            {% elif claim.process_status == 'DR' %}
                                <span class="px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300">{% translate "Draft" %}</span>
                            {% endif %}
                        </div>
                        </div>
                    </div>
                    <div class="mt-2 sm:flex sm:justify-between">
                        <div class="sm:flex"><p class="flex items-center text-sm text-gray-500 dark:text-gray-400">{{ claim.statement|truncatewords:20 }}</p></div>
                         <div class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400 sm:mt-0">
                            {% for tag in claim.tags.all %}
                                <span class="mr-2 px-2 inline-flex text-xs leading-5 font-semibold rounded-full text-gray-900 dark:text-gray-100" style="background-color: {{ tag.color_hex|default:'#e5e7eb' }};">{{ tag.name }}</span>
                            {% endfor %}
                            <p><time datetime="{{ claim.created_at|date:'Y-m-d' }}">{% blocktrans %}{{ claim.created_at|timesince }} ago{% endblocktrans %}</time></p>
                        </div>
                    </div>
                </a>
            </li>
            {% empty %}
            <div class="p-6 text-center text-gray-500 dark:text-gray-400">{% translate "No claims have been submitted yet." %}</div>
            {% endfor %}
        </ul>
    </div>
</div>
{% endblock %}
EOL

# claim_form.html
cat > "$APP_DIR/claims/templates/claims/claim_form.html" << EOL
{% extends "base.html" %}
{% load i18n %}
{% block content %}
<div class="bg-white dark:bg-gray-800 shadow px-4 py-5 sm:rounded-lg sm:p-6">
  <div class="md:grid md:grid-cols-3 md:gap-6">
    <div class="md:col-span-1">
      <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white">{% if object %}{% translate "Edit Claim" %}{% else %}{% translate "Create a New Claim" %}{% endif %}</h3>
      <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">{% translate "Please provide as much detail as possible, including links to evidence." %}</p>
    </div>
    <div class="mt-5 md:mt-0 md:col-span-2">
      <form action="" method="post">
        {% csrf_token %}
        <div class="space-y-6">
          {% if form.non_field_errors or formset.non_form_errors %}
          <div class="rounded-md bg-red-50 p-4">
              <div class="text-sm text-red-700">{{ form.non_field_errors }}{{ formset.non_form_errors }}</div>
          </div>
          {% endif %}
          {% for field in form %}
            <div>
              <label for="{{ field.id_for_label }}" class="block text-sm font-medium text-gray-700 dark:text-gray-300">{{ field.label }}</label>
              <div class="mt-1">{{ field }}</div>
              {% if field.help_text %}<p class="mt-2 text-sm text-gray-500 dark:text-gray-400">{{ field.help_text }}</p>{% endif %}
              {% for error in field.errors %}<p class="mt-2 text-sm text-red-600">{{ error }}</p>{% endfor %}
            </div>
          {% endfor %}
          <div>
            <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white">{% translate "Evidence" %}</h3>
             {{ formset.management_form }}
          </div>
          {% for form in formset %}
            <div class="border-t border-gray-200 dark:border-gray-700 pt-6 space-y-6">
                {% for field in form.visible_fields %}
                    <div>
                        <label for="{{ field.id_for_label }}" class="block text-sm font-medium text-gray-700 dark:text-gray-300">{{ field.label }}</label>
                        <div class="mt-1">{{ field }}</div>
                        {% for error in field.errors %}<p class="mt-2 text-sm text-red-600">{{ error }}</p>{% endfor %}
                    </div>
                {% endfor %}
                {% for field in form.hidden_fields %}{{ field }}{% endfor %}
            </div>
          {% endfor %}
        </div>
        <div class="flex justify-end mt-6">
          <button type="submit" class="ml-3 inline-flex justify-center py-2 px-4 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700">
            {% if object %}{% translate "Save Changes" %}{% else %}{% translate "Submit Claim" %}{% endif %}
          </button>
        </div>
      </form>
    </div>
  </div>
</div>
{% endblock %}
EOL

# claim_detail.html
cat > "$APP_DIR/claims/templates/claims/claim_detail.html" << EOL
{% extends "base.html" %}
{% load i18n %}
{% block content %}
<div class="bg-white dark:bg-gray-800 shadow overflow-hidden sm:rounded-lg">
    <div class="px-4 py-5 sm:px-6">
        <div class="flex items-center justify-between">
            <div class="flex-1 min-w-0">
                <h3 class="text-2xl leading-8 font-bold text-gray-900 dark:text-white">{% translate "Claim Details" %}</h3>
            </div>
            <div class="flex items-center space-x-2">
                {% if object.truthfulness_status == 'TR' %}
                    <span class="px-3 py-1 inline-flex text-sm leading-5 font-semibold rounded-full bg-green-100 text-green-800 dark:bg-green-800 dark:text-green-100">{% translate "True" %}</span>
                {% elif object.truthfulness_status == 'FA' %}
                    <span class="px-3 py-1 inline-flex text-sm leading-5 font-semibold rounded-full bg-red-100 text-red-800 dark:bg-red-800 dark:text-red-100">{% translate "False" %}</span>
                {% elif object.truthfulness_status == 'NI' %}
                    <span class="px-3 py-1 inline-flex text-sm leading-5 font-semibold rounded-full bg-yellow-100 text-yellow-800 dark:bg-yellow-800 dark:text-yellow-100">{% translate "Needs Info" %}</span>
                {% endif %}
                <span class="text-sm text-gray-500 dark:text-gray-400">({{ object.get_process_status_display }})</span>
            </div>
        </div>
        <p class="mt-1 max-w-2xl text-sm text-gray-500 dark:text-gray-400">{% translate "Authored by" %} <a href="{% url 'users:profile' object.author.username %}" class="font-medium text-indigo-600 dark:text-indigo-400 hover:underline">{{ object.author.username }}</a></p>
    </div>
    <div class="border-t border-gray-200 dark:border-gray-700 px-4 py-5 sm:p-0">
        <dl class="sm:divide-y sm:divide-gray-200 dark:sm:divide-gray-700">
            <div class="py-4 sm:py-5 sm:grid sm:grid-cols-3 sm:gap-4 sm:px-6">
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">{% translate "Statement" %}</dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-gray-200 sm:mt-0 sm:col-span-2">{{ object.statement|linebreaksbr }}</dd>
            </div>
            <div class="py-4 sm:py-5 sm:grid sm:grid-cols-3 sm:gap-4 sm:px-6">
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">{% translate "Submitter's Context" %}</dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-gray-200 sm:mt-0 sm:col-span-2">{{ object.submitter_context|linebreaksbr }}</dd>
            </div>
            <div class="py-4 sm:py-5 sm:grid sm:grid-cols-3 sm:gap-4 sm:px-6">
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">{% translate "Evidence" %}</dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-gray-200 sm:mt-0 sm:col-span-2">
                    <ul role="list" class="border border-gray-200 dark:border-gray-700 rounded-md divide-y divide-gray-200 dark:divide-gray-700">
                        {% for evidence in object.evidence.all %}
                        <li class="pl-3 pr-4 py-3 flex items-center justify-between text-sm">
                            <div class="w-0 flex-1 flex items-center">
                                <span class="ml-2 flex-1 w-0 truncate"><a href="{{ evidence.url }}" target="_blank" class="font-medium text-indigo-600 dark:text-indigo-400 hover:text-indigo-500 dark:hover:text-indigo-300">{{ evidence.url }}</a></span>
                            </div>
                            <div class="ml-4 flex-shrink-0"><p class="text-gray-500 dark:text-gray-400">{{ evidence.description }}</p></div>
                        </li>
                        {% empty %}
                        <li class="pl-3 pr-4 py-3 flex items-center justify-between text-sm text-gray-500 dark:text-gray-400">{% translate "No evidence provided." %}</li>
                        {% endfor %}
                    </ul>
                </dd>
            </div>
            <div class="py-4 sm:py-5 sm:grid sm:grid-cols-3 sm:gap-4 sm:px-6">
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">{% translate "Verification History" %}</dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-gray-200 sm:mt-0 sm:col-span-2">
                    <ul role="list" class="border border-gray-200 dark:border-gray-700 rounded-md divide-y divide-gray-200 dark:divide-gray-700">
                        {% for log in logs %}
                        <li class="pl-3 pr-4 py-3 text-sm">
                            <p class="font-medium text-gray-800 dark:text-gray-100">{% blocktrans %}Truthfulness: '{{ log.get_new_truthfulness_display }}', Process: '{{ log.get_new_process_status_display }}' by {{ log.editor.username }}{% endblocktrans %}</p>
                            <p class="text-xs text-gray-500 dark:text-gray-400">{% blocktrans %}{{ log.timestamp|timesince }} ago{% endblocktrans %}</p>
                            <p class="mt-2 text-gray-600 dark:text-gray-300">{{ log.notes|linebreaksbr }}</p>
                        </li>
                        {% empty %}
                        <li class="pl-3 pr-4 py-3 text-sm text-gray-500 dark:text-gray-400">{% translate "No verification history for this claim." %}</li>
                        {% endfor %}
                    </ul>
                </dd>
            </div>
        </dl>
    </div>
</div>
{% if user.is_authenticated and user == object.author and object.process_status == 'DR' %}
<div class="mt-6 px-4 sm:px-6 flex space-x-3">
    <a href="{% url 'claims:claim_edit' object.pk %}" class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500">{% translate "Edit Claim" %}</a>
    <form action="{% url 'claims:claim_publish' object.pk %}" method="post">
        {% csrf_token %}
        <button type="submit" class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500">{% translate "Publish Claim" %}</button>
    </form>
</div>
{% endif %}
{% if user.is_authenticated and user.is_verified_editor %}
<div class="mt-6 px-4 sm:px-6">
    <h3 class="text-lg font-medium text-gray-900 dark:text-white">{% translate "Editor Actions" %}</h3>
    <div class="mt-4 flex flex-wrap items-center gap-3">
        <form action="{% url 'claims:update_status' object.pk %}" method="post">
            {% csrf_token %}
            <input type="hidden" name="truthfulness" value="TRUE">
            <button type="submit" class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-green-600 hover:bg-green-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-green-500">{% translate "Verify (True)" %}</button>
        </form>
        <form action="{% url 'claims:update_status' object.pk %}" method="post">
            {% csrf_token %}
            <input type="hidden" name="truthfulness" value="FALSE">
            <button type="submit" class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-red-600 hover:bg-red-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500">{% translate "Reject (False)" %}</button>
        </form>
        {% if USE_AI_AGENTS %}
        <form action="{% url 'claims:ai_verify' object.pk %}" method="post">
            {% csrf_token %}
            <button type="submit" class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500">{% translate "Verify with AI" %}</button>
        </form>
        {% endif %}
    </div>
</div>
{% endif %}
{% endblock %}
EOL

# search_results.html
cat > "$APP_DIR/claims/templates/claims/search_results.html" << EOL
{% extends "base.html" %}
{% load i18n %}
{% block content %}
<div class="px-4 sm:px-0">
    <h1 class="text-2xl font-bold text-gray-900 dark:text-white mb-6">{% blocktrans %}Search Results for "{{ request.GET.q }}"{% endblocktrans %}</h1>
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <ul class="divide-y divide-gray-200 dark:divide-gray-700">
            {% for claim in claims %}
            <li class="hover:bg-gray-50 dark:hover:bg-gray-700 transition duration-150 ease-in-out">
                <a href="{% url 'claims:claim_detail' claim.pk %}" class="block focus:outline-none px-4 py-4 sm:px-6">
                    <div class="flex items-center justify-between">
                        <p class="text-sm font-medium text-indigo-600 dark:text-indigo-400 truncate">{{ claim.statement|truncatechars:100 }}</p>
                        <p class="text-sm text-gray-500 dark:text-gray-400">{% blocktrans %}{{ claim.created_at|timesince }} ago{% endblocktrans %}</p>
                    </div>
                    <div class="mt-2"><p class="text-sm text-gray-600 dark:text-gray-300">{{ claim.statement|truncatewords:20 }}</p></div>
                </a>
            </li>
            {% empty %}
            <div class="p-6 text-center text-gray-500 dark:text-gray-400">{% translate "No claims found matching your search." %}</div>
            {% endfor %}
        </ul>
    </div>
</div>
{% endblock %}
EOL

# notification_list.html
cat > "$APP_DIR/users/templates/users/notification_list.html" << EOL
{% extends "base.html" %}
{% load i18n %}
{% block content %}
<div class="px-4 sm:px-0">
    <h1 class="text-2xl font-bold text-gray-900 dark:text-white mb-6">{% translate "Your Notifications" %}</h1>
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <ul class="divide-y divide-gray-200 dark:divide-gray-700">
            {% for notification in notifications %}
                <a href="{% url 'users:mark_notification_read' notification.pk %}" class="block focus:outline-none px-4 py-4 sm:px-6 {% if not notification.is_read %}bg-indigo-50 dark:bg-indigo-900/50{% endif %}">
                    <div class="flex items-center justify-between">
                        <p class="text-sm font-medium text-gray-900 dark:text-gray-200">{{ notification.verb }}</p>
                        <p class="text-sm text-gray-500 dark:text-gray-400">{% blocktrans %}{{ notification.created_at|timesince }} ago{% endblocktrans %}</p>
                    </div>
                </a>
            {% empty %}
            <div class="p-6 text-center text-gray-500 dark:text-gray-400">{% translate "You have no notifications." %}</div>
            {% endfor %}
        </ul>
    </div>
</div>
{% endblock %}
EOL

# Create a base template and static directories
mkdir -p "$APP_DIR/templates"
echo "Creating static directories..."
mkdir -p "$APP_DIR/static" # Explicitly create the base static directory
mkdir -p "$APP_DIR/static/css"
mkdir -p "$APP_DIR/static/img"
echo "Copying custom styles and logos..."
cp "$(dirname "$SCRIPT_DIR")/src/custom_styles.css" "$APP_DIR/static/css/base.css"
cp "$(dirname "$SCRIPT_DIR")/src/img/logo.svg" "$APP_DIR/static/img/logo.svg"
cp "$(dirname "$SCRIPT_DIR")/src/img/logo_horizontal.svg" "$APP_DIR/static/img/logo_horizontal.svg"
cp "$(dirname "$SCRIPT_DIR")/src/img/logo_dark.svg" "$APP_DIR/static/img/logo_dark.svg"
cp "$(dirname "$SCRIPT_DIR")/src/img/logo_horizontal_dark.svg" "$APP_DIR/static/img/logo_horizontal_dark.svg"

# base.html
cat > "$APP_DIR/templates/base.html" << EOL
{% load static %}{% load i18n %}<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{% block title %}{% translate "VeriClaim" %}{% endblock %}</title>
    <script src="https://cdn.tailwindcss.com"></script>
    <script>
      tailwind.config = {
        darkMode: 'class',
      }
    </script>
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;600;700&display=swap" rel="stylesheet">
    <link rel="stylesheet" href="{% static 'css/base.css' %}">
    <style> body { font-family: 'Inter', sans-serif; } </style>
</head>
<body class="bg-gray-50 dark:bg-gray-900 text-gray-900 dark:text-gray-200 min-h-screen flex flex-col">
    <nav class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700 shadow-sm">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
            <div class="flex justify-between h-16">
                <div class="flex">
                    <a href="{% url 'claims:claim_list' %}" class="flex-shrink-0 flex items-center vc-brand">
                        <img class="vc-logo-icon" id="main-logo" src="{% static 'img/logo.svg' %}" alt="{% translate "VeriClaim Logo" %}">
                        <span class="vc-brand-text">
                            <span class="vc-brand-text-veri">Veri</span><span class="vc-brand-text-claim">Claim</span>
                        </span>
                    </a>
                    <div class="hidden sm:ml-6 sm:flex sm:space-x-8">
                        <a href="{% url 'claims:claim_list' %}" class="border-indigo-500 text-gray-900 dark:text-white inline-flex items-center px-1 pt-1 border-b-2 text-sm font-medium">{% translate "All Claims" %}</a>
                        {% if user.is_authenticated %}<a href="{% url 'claims:claim_create' %}" class="border-transparent text-gray-500 dark:text-gray-300 hover:text-gray-700 hover:border-gray-300 dark:hover:text-white inline-flex items-center px-1 pt-1 border-b-2 text-sm font-medium">{% translate "Submit Claim" %}</a>{% if user.is_staff %}<a href="{% url 'admin:index' %}" class="border-transparent text-gray-500 dark:text-gray-300 hover:text-gray-700 hover:border-gray-300 dark:hover:text-white inline-flex items-center px-1 pt-1 border-b-2 text-sm font-medium">{% translate "Admin" %}</a>{% endif %}{% endif %}
                    </div>
                </div>
                <div class="flex items-center">
                    <button id="theme-toggle" type="button" class="text-gray-500 dark:text-gray-400 hover:bg-gray-100 dark:hover:bg-gray-700 focus:outline-none focus:ring-4 focus:ring-gray-200 dark:focus:ring-gray-700 rounded-lg text-sm p-2.5 mr-2">
                        <svg id="theme-toggle-dark-icon" class="hidden w-5 h-5" fill="currentColor" viewBox="0 0 20 20" xmlns="http://www.w3.org/2000/svg"><path d="M17.293 13.293A8 8 0 016.707 2.707a8.001 8.001 0 1010.586 10.586z"></path></svg>
                        <svg id="theme-toggle-light-icon" class="hidden w-5 h-5" fill="currentColor" viewBox="0 0 20 20" xmlns="http://www.w3.org/2000/svg"><path d="M10 2a1 1 0 011 1v1a1 1 0 11-2 0V3a1 1 0 011-1zm4 8a4 4 0 11-8 0 4 4 0 018 0zm-.464 4.95l.707.707a1 1 0 001.414-1.414l-.707-.707a1 1 0 00-1.414 1.414zm2.12-10.607a1 1 0 00-.707-.293h-1.06a1 1 0 000 2h1.06a1 1 0 00.707-.293l.707-.707a1 1 0 00-1.414-1.414l-.707.707zM17 11a1 1 0 100-2h-1a1 1 0 100 2h1zm-7 4a1 1 0 011 1v1a1 1 0 11-2 0v-1a1 1 0 011-1zM5.071 5.071a1 1 0 00-1.414 0l-.707.707a1 1 0 001.414 1.414l.707-.707a1 1 0 000-1.414zm-.707 10.607a1 1 0 00.707.293h1.06a1 1 0 100-2H4.379a1 1 0 00-.707.293l-.707.707a1 1 0 001.414 1.414l.707-.707zM3 11a1 1 0 100-2H2a1 1 0 100 2h1z"></path></svg>
                    </button>
                    <form action="/i18n/setlang/" method="post" class="language-switcher mr-4">
                        {% csrf_token %}
                        <select name="language" onchange="this.form.submit()" class="block w-full pl-3 pr-10 py-2 text-base border-gray-300 focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm rounded-md dark:bg-gray-700 dark:border-gray-600 dark:text-gray-200">
                            {% get_current_language as CURRENT_LANGUAGE %}
                            {% get_available_languages as AVAILABLE_LANGUAGES %}
                            {% for lang_code, lang_name in AVAILABLE_LANGUAGES %}
                                <option value="{{ lang_code }}" {% if lang_code == CURRENT_LANGUAGE %}selected{% endif %}>
                                    {{ lang_name }} ({{ lang_code }})
                                </option>
                            {% endfor %}
                        </select>
                    </form>
                    {% if user.is_authenticated %}
                        <a href="{% url 'users:notifications' %}" class="text-gray-500 dark:text-gray-400 hover:text-gray-900 dark:hover:text-white mr-4">
                            {% translate "Notifications" %} <span class="inline-flex items-center justify-center px-2 py-1 text-xs font-bold leading-none text-red-100 bg-red-600 rounded-full">{{ unread_notifications_count }}</span>
                        </a>
                        <a href="{% url 'users:profile' user.username %}" class="text-sm text-gray-500 dark:text-gray-300 mr-4">{{ user.username }}</a>
                        <form method="post" action="{% url 'account_logout' %}">{% csrf_token %}<button type="submit" class="text-sm text-gray-500 dark:text-gray-300 hover:text-gray-900 dark:hover:text-white">{% translate "Log out" %}</button></form>
                    {% else %}
                        <a href="{% url 'account_login' %}" class="text-indigo-600 hover:text-indigo-900 text-sm font-medium">{% translate "Log in" %}</a>
                    {% endif %}
                </div>
            </div>
        </div>
    </nav>
    <main class="flex-grow max-w-7xl w-full mx-auto py-6 sm:px-6 lg:px-8">
        {% block content %}{% endblock %}
    </main>
    <footer class="bg-white dark:bg-gray-800 border-t border-gray-200 dark:border-gray-700 mt-auto">
        <div class="max-w-7xl mx-auto py-6 px-4 overflow-hidden sm:px-6 lg:px-8">
            <p class="mt-1 text-center text-sm text-gray-500 dark:text-gray-400">{% blocktrans %}&copy; 2025 VeriClaim. Released under the GPLv3 License.{% endblocktrans %}</p>
        </div>
    </footer>

    <script>
        const themeToggleBtn = document.getElementById('theme-toggle');
        const mainLogo = document.getElementById('main-logo');
        const htmlElement = document.documentElement;

        // Function to set the theme
        function setTheme(theme) {
            if (theme === 'dark') {
                htmlElement.classList.add('dark');
                localStorage.theme = 'dark';
                mainLogo.src = "{% static 'img/logo_dark.svg' %}";
                document.getElementById('theme-toggle-dark-icon').classList.remove('hidden');
                document.getElementById('theme-toggle-light-icon').classList.add('hidden');
            } else {
                htmlElement.classList.remove('dark');
                localStorage.theme = 'light';
                mainLogo.src = "{% static 'img/logo.svg' %}";
                document.getElementById('theme-toggle-dark-icon').classList.add('hidden');
                document.getElementById('theme-toggle-light-icon').classList.remove('hidden');
            }
        }

        // On page load or when changing themes, retrieve item from localStorage
        const storedTheme = localStorage.theme;
        if (storedTheme) {
            setTheme(storedTheme);
        } else if (window.matchMedia('(prefers-color-scheme: dark)').matches) {
            setTheme('dark'); // Set to dark if system preference is dark and no stored theme
        } else {
            setTheme('light'); // Default to light
        }
        
        // Toggle theme on button click
        themeToggleBtn.addEventListener('click', () => {
            if (htmlElement.classList.contains('dark')) {
                setTheme('light');
            } else {
                setTheme('dark');
            }
        });
    </script>
</body>
</html>
EOL


# Create templates for django-allauth
echo "Creating django-allauth templates..."
mkdir -p "$APP_DIR/templates/account"

# login.html
cat > "$APP_DIR/templates/account/login.html" << EOL
{% extends "base.html" %}
{% load i18n %}
{% block content %}
<div class="min-h-full flex flex-col justify-center py-12 sm:px-6 lg:px-8">
    <div class="sm:mx-auto sm:w-full sm:max-w-md">
        <h2 class="mt-6 text-center text-3xl font-extrabold text-gray-900 dark:text-white">{% trans "Sign in to your account" %}</h2>
    </div>
    <div class="mt-8 sm:mx-auto sm:w-full sm:max-w-md">
        <div class="bg-white dark:bg-gray-800 py-8 px-4 shadow sm:rounded-lg sm:px-10">
            <form class="login space-y-6" method="POST" action="{% url 'account_login' %}">
                {% csrf_token %}
                {% if form.non_field_errors %}
                <div class="bg-red-50 border border-red-200 text-red-600 px-4 py-3 rounded relative" role="alert">
                    {% for error in form.non_field_errors %}<span class="block sm:inline">{{ error }}</span>{% endfor %}
                </div>
                {% endif %}
                {% for field in form %}
                    <div>
                        <label for="{{ field.id_for_label }}" class="block text-sm font-medium text-gray-700 dark:text-gray-300">{{ field.label }}</label>
                        <div class="mt-1">{{ field }}</div>
                         {% for error in field.errors %}<p class="mt-2 text-sm text-red-600">{{ error }}</p>{% endfor %}
                    </div>
                {% endfor %}
                {% if redirect_field_value %}<input type="hidden" name="{{ redirect_field_name }}" value="{{ redirect_field_value }}" />{% endif %}
                <div class="flex items-center justify-between">
                    <div class="text-sm"><a href="{% url 'account_reset_password' %}" class="font-medium text-indigo-600 hover:text-indigo-500">{% trans "Forgot Password?" %}</a></div>
                </div>
                <div>
                    <button type="submit" class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500">{% trans "Sign In" %}</button>
                </div>
            </form>
        </div>
    </div>
</div>
{% endblock %}
EOL

# signup.html
cat > "$APP_DIR/templates/account/signup.html" << EOL
{% extends "base.html" %}
{% load i18n %}
{% block content %}
<div class="min-h-full flex flex-col justify-center py-12 sm:px-6 lg:px-8">
    <div class="sm:mx-auto sm:w-full sm:max-w-md">
        <h2 class="mt-6 text-center text-3xl font-extrabold text-gray-900 dark:text-white">{% trans "Sign Up" %}</h2>
    </div>
    <div class="mt-8 sm:mx-auto sm:w-full sm:max-w-md">
        <div class="bg-white dark:bg-gray-800 py-8 px-4 shadow sm:rounded-lg sm:px-10">
            <form class="signup space-y-6" id="signup_form" method="post" action="{% url 'account_signup' %}">
                {% csrf_token %}
                {% if form.non_field_errors %}
                <div class="bg-red-50 border border-red-200 text-red-600 px-4 py-3 rounded relative" role="alert">
                    {% for error in form.non_field_errors %}<span class="block sm:inline">{{ error }}</span>{% endfor %}
                </div>
                {% endif %}
                {% for field in form %}
                    <div>
                        <label for="{{ field.id_for_label }}" class="block text-sm font-medium text-gray-700 dark:text-gray-300">{{ field.label }}</label>
                        <div class="mt-1">{{ field }}</div>
                        {% for error in field.errors %}<p class="mt-2 text-sm text-red-600">{{ error }}</p>{% endfor %}
                    </div>
                {% endfor %}
                {% if redirect_field_value %}<input type="hidden" name="{{ redirect_field_name }}" value="{{ redirect_field_value }}" />{% endif %}
                <button type="submit" class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500">{% trans "Sign Up" %}</button>
            </form>
        </div>
    </div>
</div>
{% endblock %}
EOL

# logout.html
cat > "$APP_DIR/templates/account/logout.html" << EOL
{% extends "base.html" %}
{% load i18n %}
{% block content %}
<div class="min-h-full flex flex-col justify-center py-12 sm:px-6 lg:px-8">
    <div class="sm:mx-auto sm:w-full sm:max-w-md">
        <div class="bg-white dark:bg-gray-800 py-8 px-4 shadow sm:rounded-lg sm:px-10 text-center">
            <h2 class="text-2xl font-bold text-gray-900 dark:text-white">{% trans "Sign Out" %}</h2>
            <p class="mt-4">{% trans 'Are you sure you want to sign out?' %}</p>
            <form method="post" action="{% url 'account_logout' %}" class="mt-6">
                {% csrf_token %}
                <button class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-red-600 hover:bg-red-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500" type="submit">{% trans 'Sign Out' %}</button>
            </form>
        </div>
    </div>
</div>
{% endblock %}
EOL

# Create urls.py for claims app
echo "Creating urls.py for claims app..."
cat > "$APP_DIR/claims/urls.py" << EOL
from django.urls import path
from .views import (
    ClaimCreateView, 
    ClaimDetailView, 
    ClaimListView, 
    UpdateClaimStatusView,
    ClaimUpdateView,
    PublishClaimView,
    TriggerAIVerificationView
)

app_name = 'claims'

urlpatterns = [
    path('', ClaimListView.as_view(), name='claim_list'),
    path('create/', ClaimCreateView.as_view(), name='claim_create'),
    path('<int:pk>/', ClaimDetailView.as_view(), name='claim_detail'),
    path('<int:pk>/edit/', ClaimUpdateView.as_view(), name='claim_edit'),
    path('<int:pk>/publish/', PublishClaimView.as_view(), name='claim_publish'),
    path('<int:pk>/update_status/', UpdateClaimStatusView.as_view(), name='update_status'),
    path('<int:pk>/ai_verify/', TriggerAIVerificationView.as_view(), name='ai_verify'),
]
EOL

# Update main urls.py to include claims and api urls
echo "Updating main urls.py..."
cat > "$APP_DIR/config/urls.py" << EOL
from django.contrib import admin
from django.urls import path, include
from django.conf import settings
from django.conf.urls.static import static
from django.conf.urls.i18n import i18n_patterns
from claims.views import SearchView

# URLs that should not be translated
urlpatterns = [
    path('i18n/', include('django.conf.urls.i18n')),
]

# URLs that should be translated
urlpatterns += i18n_patterns(
    path('admin/', admin.site.urls),
    path('accounts/', include('allauth.urls')),
    path('api/', include('claims.api_urls')),
    path('search/', SearchView.as_view(), name='search'),
    path('profile/', include('users.urls', namespace='users')),
    path('', include('claims.urls', namespace='claims')),
)

if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)

EOL

echo "--- Phase 4 Setup Complete ---"

# Create a custom admin index to show AI config if enabled
cat > "$APP_DIR/templates/admin/index.html" << EOL
{% extends "admin/index.html" %}
{% load i18n %}

{% block content %}
{{ block.super }}
{% if USE_AI_AGENTS %}
<div class="app-claims module">
    <table>
        <caption>
            <a href="#" class="section" title="AI Agent Configuration">{% translate 'AI Agent Configuration' %}</a>
        </caption>
        <tbody>
            <tr>
                <th scope="row">AI Provider</th>
                <td>{{ AI_PROVIDER }}</td>
            </tr>
            {% if AI_PROVIDER == 'gemini' %}
            <tr>
                <th scope="row">Gemini Model Name</th>
                <td>{{ GEMINI_MODEL_NAME }}</td>
            </tr>
            {% else %}
            <tr>
                <th scope="row">Ollama API URL</th>
                <td>{{ OLLAMA_API_URL }}</td>
            </tr>
            <tr>
                <th scope="row">Ollama Model Name</th>
                <td>{{ OLLAMA_MODEL_NAME }}</td>
            </tr>
            {% endif %}
        </tbody>
    </table>
</div>
{% endif %}
{% endblock %}
EOL