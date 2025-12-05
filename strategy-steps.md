# Project Strategy: Django Claim Verification System

This document breaks down the development of the Django Claim Verification System into actionable steps. These steps are now largely automated by the generator scripts in the `_deploy/` directory.

## Phase 1: Preparation & Core Project Setup (Handled by `_deploy/scripts/setup.sh` and `phase1_setup.sh`)

1.  **Initial Setup**:
    *   The `setup.sh` script initializes a Python virtual environment, installs dependencies from `requirements.txt`, and creates the initial Django project structure.

2.  **Project Layout**:
    *   `phase1_setup.sh` renames the default project directory to `config/` for clarity and updates all necessary project references.

3.  **Environment Configuration**:
    *   `phase1_setup.sh` generates a `.env` file for local development secrets (like `SECRET_KEY`) and `create_settings.py` reads from it using `python-decouple`.

## Phase 2: Backend Development - Core Models & Auth (Handled by `_deploy/scripts/phase2_setup.sh`)

1.  **Create Core Apps**:
    *   The `setup.sh` script creates the `users`, `claims`, and `integrations` apps.

2.  **Define Core Database Models**:
    *   **`users` app**: The `phase2_setup.sh` script defines:
        *   A custom `User` model inheriting from `AbstractUser`, expanded with fields for `bio`, `avatar`, and `reputation_score`.
        *   A `Notification` model to store alerts for users, with fields for `recipient`, `verb`, and a `GenericForeignKey` to the target object.
    *   **`claims` app**: The script also defines:
        *   `Tag`: For categorizing claims.
        *   `Claim`: The core model, including `title`, `description`, `verification_context`, `status`, and relationships to `User` and `Tag`.
        *   `Evidence`: For storing source URLs with a foreign key to a `Claim`.
        *   `VerificationLog`: To audit status changes.

3.  **Implement Notification Signals**:
    *   The `phase2_setup.sh` script creates:
        *   `claims/signals.py`: Contains a `pre_save` and `post_save` receiver on the `Claim` model to automatically create `Notification` objects when a claim's status changes to 'Verified' or 'Rejected'.
        *   `claims/apps.py`: A `ClaimsConfig` to ensure the signals are registered on application startup.
    *   `_deploy/src/create_settings.py` is configured to use `claims.apps.ClaimsConfig` in `INSTALLED_APPS`.

4.  **Create and Apply Migrations**:
    *   `phase2_setup.sh` runs `makemigrations` for all apps and then `migrate` to apply the schema to the database.

5.  **Set Up Admin Interface**:
    *   The script registers all core models with the Django admin.

## Phase 3: Backend Development - API and Business Logic (Handled by `_deploy/scripts/phase3_setup.sh`)

1.  **Install & Configure DRF**:
    *   `djangorestframework` and `djangorestframework-simplejwt` are installed.
    *   `rest_framework` is added to `INSTALLED_APPS` and configured in the settings.

2.  **Implement Serializers & API Views**:
    *   The `phase3_setup.sh` script creates serializers and `ModelViewSet` classes for the core models to expose them via a REST API.

3.  **Implement Security & Permissions**:
    *   Default authentication is set to `SessionAuthentication` and `JWTAuthentication`.
    *   API throttling is configured.

## Phase 4: Frontend Development (Handled by `_deploy/scripts/phase4_setup.sh`)

1.  **Implement Notification Context Processor**:
    *   `phase2_setup.sh` creates `users/context_processors.py` with a function to provide the `unread_notifications_count` to all templates.
    *   This is added to the `TEMPLATES` setting in `_deploy/src/create_settings.py`.

2.  **Implement Claim Creation Form**:
    *   `phase4_setup.sh` creates `claims/forms.py`, which defines a `ClaimForm` and an `EvidenceFormSet` using `inlineformset_factory`. This allows submitting a claim and multiple evidence links at once.

3.  **Create Frontend Views and Templates**:
    *   The script creates `claims/views.py` with a `ClaimCreateView` and `ClaimDetailView` to handle the formset and display claims.
    *   It generates a `base.html` global template and app-specific templates (`claim_form.html`, `claim_detail.html`) in `claims/templates/claims/`.

4.  **Implement URL Routing**:
    *   `phase4_setup.sh` creates `claims/urls.py` and includes it in the main `config/urls.py`, wiring up the frontend views.

5.  **Generate Unit Tests**:
    *   `phase4_setup.sh` copies unit test files (e.g., `claims/tests.py`) from `_deploy/src/`. These tests are maintained to accurately reflect the application's intended logic, such as the `DRAFT` to `UNVERIFIED` workflow for claim statuses.

## Phase 5: Scalability & Deployment Preparation (Handled by `_deploy/scripts/phase5_setup.sh`)

1.  **Configure for Production**:
    *   The generator scripts can be run in "Docker" mode, which adds `gunicorn`, `psycopg2-binary`, `django-redis`, and `whitenoise` to the project.
    *   The settings are updated to use Redis for caching and sessions, and WhiteNoise for static files.

2.  **Containerize the Application**:
    *   `phase5_setup.sh` generates a `Dockerfile` and `docker-compose.yml` for a full production-like environment with PostgreSQL, Redis, and Nginx.