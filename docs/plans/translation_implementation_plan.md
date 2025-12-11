# Translation and Localization Implementation Plan

## 1. Goal

To refactor the application to support multiple languages (internationalization and localization) by moving all hardcoded, user-facing strings into Django's translation framework. English will serve as the default language.

## 2. Strategy

The core of this project is a set of generator scripts in `_deploy/scripts/` that produce the final Django application. All modifications must be made to these scripts and their source files in `_deploy/src/`. We will not edit the generated code in `factchecking_tool/` directly.

The strategy involves three main pillars:
1.  **Configuration**: Enable Django's i18n features in the generated `settings.py`.
2.  **Code Refactoring**: Systematically edit the `phase*.sh` generator scripts to wrap all user-facing strings in Python files (`gettext_lazy`) and templates (`{% trans %}`).
3.  **Process Integration**: Update the main `setup.sh` build script to automatically generate and compile translation message files (`.po`/`.mo`).

## 3. Implementation Steps

### Step 1: Configure Django for Internationalization

Modify `_deploy/src/create_settings.py` to enable and configure Django's translation middleware and settings.

**1.1. Add Locale Middleware:**
In the `MIDDLEWARE` list, add `django.middleware.locale.LocaleMiddleware`. It must be placed after `SessionMiddleware` and before `CommonMiddleware`.

```python
# In _deploy/src/create_settings.py

# ...
    'django.contrib.sessions.middleware.SessionMiddleware',
    'django.middleware.locale.LocaleMiddleware',  # <-- Add this line
    'django.middleware.common.CommonMiddleware',
# ...
```

**1.2. Define Supported Languages:**
Below the `LANGUAGE_CODE` setting, define the languages the application will support.

```python
# In _deploy/src/create_settings.py

# ...
LANGUAGE_CODE = 'en-us'

# Add these lines
LANGUAGES = [
    ('en', 'English'),
    ('es', 'Spanish'),
    ('de', 'German'),
]
# ...
```

**1.3. Specify Locale Paths:**
Tell Django where to find the translation files. Add this setting near the other internationalization settings.

```python
# In _deploy/src/create_settings.py

# Add this line
LOCALE_PATHS = [BASE_DIR / 'locale']
```

### Step 2: Update URL Configuration for Language Prefixes

To have language-aware URLs (e.g., `/en/claims/`, `/es/claims/`), you must modify the script that generates the root `urls.py`. This is likely in `phase4_setup.sh`.

Wrap the main `urlpatterns` with Django's `i18n_patterns`.

```bash
# In the relevant phase*.sh script that generates config/urls.py

# ...
cat > "$APP_DIR/config/urls.py" << EOL
from django.contrib import admin
from django.urls import path, include
from django.conf.urls.i18n import i18n_patterns # <-- Import this

urlpatterns = [
    path('admin/', admin.site.urls),
]

# Wrap your app's urls with i18n_patterns
urlpatterns += i18n_patterns(
    path("", include("claims.urls")),
    path("users/", include("users.urls")),
)
EOL
# ...
```

### Step 3: Refactor Generator Scripts to Wrap Strings

This is the most extensive part of the task. You must edit every `_deploy/scripts/phase*.sh` script.

**3.1. Python Files (`.py`):**
For every `cat > "$APP_DIR/.../some_file.py"` block, do the following:
1.  Add `from django.utils.translation import gettext_lazy as _` at the top of the imports.
2.  Find any user-facing string (e.g., in model `verbose_name`, `help_text`, form labels, view context dictionaries, choices) and wrap it with `_()`.

**Example (`_deploy/scripts/phase2_setup.sh`):**
```bash
# ...
cat > "$APP_DIR/claims/models.py" << EOL
from django.db import models
from django.utils.translation import gettext_lazy as _ # <-- Add import

class Claim(models.Model):
    title = models.CharField(max_length=200, help_text=_("The title of the claim.")) # <-- Wrap string
    # ...
    status = models.CharField(
        max_length=20,
        choices=STATUS_CHOICES,
        default='submitted',
        verbose_name=_("Claim Status") # <-- Wrap string
    )
EOL
# ...
```

**3.2. Template Files (`.html`):**
For every `cat > "$APP_DIR/.../some_template.html"` block:
1.  Add `{% load i18n %}` to the top of the file.
2.  Wrap user-facing text with `{% trans "Text to translate" %}`.
3.  For blocks of text with variables, use `{% blocktrans %}`.

**Example (from a template generation block):**
```bash
# ...
cat > "$APP_DIR/claims/templates/claims/claim_list.html" << EOL
{% extends "base.html" %}
{% load i18n %} {# <-- Add this #}

{% block content %}
  <h1>{% trans "All Claims" %}</h1> {# <-- Wrap string #}
  {% if claims %}
    <ul>
      {% for claim in claims %}
        <li>
          <a href="{{ claim.get_absolute_url }}">{{ claim.title }}</a>
          <p>{% blocktrans with status=claim.get_status_display %}Status: {{ status }}{% endblocktrans %}</p> {# <-- Example with variable #}
        </li>
      {% endfor %}
    </ul>
  {% else %}
    <p>{% trans "No claims have been submitted yet." %}</p> {# <-- Wrap string #}
  {% endif %}
{% endblock %}
EOL
# ...
```

### Step 4: Implement a Language Switcher

In the base layout template (likely generated in `phase4_setup.sh`), add a simple form that allows users to switch the language.

```html
{# Add this to your base.html or header template #}
{% load i18n %}

<form action="/i18n/setlang/" method="post" class="language-switcher">
    {% csrf_token %}
    <input name="next" type="hidden" value="{{ request.get_full_path|slice:'3:' }}">
    <select name="language" onchange="this.form.submit()">
        {% get_current_language as CURRENT_LANGUAGE %}
        {% get_available_languages as AVAILABLE_LANGUAGES %}
        {% for lang_code, lang_name in AVAILABLE_LANGUAGES %}
            <option value="{{ lang_code }}" {% if lang_code == CURRENT_LANGUAGE %}selected{% endif %}>
                {{ lang_name }} ({{ lang_code }})
            </option>
        {% endfor %}
    </select>
</form>
```

### Step 5: Integrate Translation File Generation into Build Process

Modify `_deploy/scripts/setup.sh` to automatically create and compile the message files during the build.

In the `run()` function, after the `phase` scripts have run and before the server is started, add the following commands:

```bash
# In _deploy/scripts/setup.sh inside the run() function

# ... after all phase*.sh scripts are called ...

echo ">>> Generating translation files..."
cd "$APP_DIR"
# Ensure we are in the virtualenv
source "venv/bin/activate"

# Create messages for all defined languages
python manage.py makemessages -a

# Compile the messages for use
python manage.py compilemessages

echo ">>> Starting Django server..."
python manage.py runserver
```

### Step 6: Update Seed Data and Tests

**6.1. Seed Data:**
Modify `_deploy/src/seed_data.py`. Instead of creating data with hardcoded English strings, it should be language-agnostic or create data for a default language. Since models will now use `gettext_lazy`, the strings stored in the database will be the English source strings by default. Ensure any logic in the script doesn't depend on hardcoded translated text.

**6.2. Tests:**
Review all tests in `*_tests.py` files (generated by phase scripts). Tests that assert the presence of specific UI text will fail.
-   Update tests to check for the English (source) string.
-   Alternatively, set a specific language for the test client to use, e.g., `self.client.get('/path/', HTTP_ACCEPT_LANGUAGE='en')`.

### Step 7: Documentation

-   Create a new document, `docs/translations.md`, explaining how to add a new language.
-   The process involves:
    1.  Adding the new language to the `LANGUAGES` setting in `_deploy/src/create_settings.py`.
    2.  Running `./_deploy/scripts/setup.sh run` to generate the new message files.
    3.  Translating the strings in the newly created `.po` file (e.g., `factchecking_tool/locale/de/LC_MESSAGES/django.po`).
    4.  Re-running the build to compile the messages.
-   Update `README.md` to mention the new translation feature.

---

After completing these steps, the application will be fully translatable. To add a new language or update translations, a developer will only need to edit the `.po` files and re-run the build script.