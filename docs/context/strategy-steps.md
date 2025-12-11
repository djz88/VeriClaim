# VeriClaim - Architectural and Implementation Guide

This document is a comprehensive guideline for the VeriClaim application. It details the intended architecture and functionality for each component and notes its current implementation status and relevant scripts within the `_deploy/` generator.

---

### **1. Core Backend: Models and Logic**

This section describes the core database schema and business logic.

#### **1.1. Database Models**
-   **Description**: The application requires a set of relational models to store user data, claims, evidence, and other related entities. The primary models are:
    -   `User`: Extends the base Django `AbstractUser` to include fields like `bio`, `avatar`, `reputation_score`, and `is_verified_editor`.
    -   `Notification`: Stores alerts for users, triggered by events like a claim's status changing. Uses a generic foreign key to point to a variety of objects.
    -   `Tag`: Allows claims to be categorized for better filtering and discovery. Includes a `color_hex` field for UI styling.
    -   `Claim`**: The central model, containing the title, description, status, and author of a claim. It also includes `tags` (a ManyToManyField to the `Tag` model), `ai_confidence_score` (a float field for AI verification), and `verification_context` (a text field for the author's explanation). The `status` field includes a `DRAFT` choice.
    -   `Evidence`**: A supporting model allowing multiple evidence URLs to be linked to a single claim. Its `description` field is a `TextField`.    -   `VerificationLog`**: An audit trail that records every status change for a claim, including the editor responsible and their notes.
-   **Relevant Script(s)**: `_deploy/scripts/phase2_setup.sh`
-   **Status**: <span style="color:green">**Implemented.**</span> The models are correctly defined and created in the specified script.

#### **1.2. Notification Signals**
-   **Description**: To automate notifications, Django signals should be used. Specifically, a `post_save` signal on the `Claim` model will check if the `status` field has changed to `Verified` or `Rejected`. If it has, a new `Notification` object is created for the claim's author.
-   **Relevant Script(s)**: `_deploy/scripts/phase2_setup.sh`
-   **Status**: <span style="color:green">**Implemented.**</span> This logic is located in `_deploy/src/claims_signals.py` and wired up via `_deploy/src/claims_apps.py`, both of which are copied into the project during this phase.

#### **1.3. User Groups & Permissions**
-   **Description**: The system requires two primary user groups to manage access control:
    -   **`Contributors`**: The default group for authenticated users who can submit claims.
    -   **`Editors`**: A group with special permissions, specifically the `can_verify_claim` permission, allowing them to change the status of any claim.
-   **Relevant Script(s)**: `_deploy/scripts/phase3_setup.sh`
-   **Status**: <span style="color:green">**Implemented.**</span> These groups and permissions are created and assigned in the specified script.

---

### **2. REST API for AI Agents**

-   **Description**: A REST API is required to allow external services (like AI agents) to interact with the application. This should be built using Django Rest Framework and include a `ClaimViewSet` for programmatic access to claims. A key feature is a custom `/verify` action on the ViewSet, allowing a trusted agent to change a claim's status and provide verification notes.
-   **Relevant Script(s)**: `_deploy/scripts/phase3_setup.sh` and `_deploy/scripts/phase4_setup.sh`.
-   **Status**: <span style="color:green">**Implemented.**</span>
    -   The required serializers are defined in `phase3_setup.sh`.
    -   The API URL configuration, created in `phase3_setup.sh` and included in `config/urls.py` by `phase4_setup.sh`, is correctly functioning. The previous conflict where frontend URL configuration was overwriting API routing has been resolved.
    -   Unit tests have been added in `_deploy/src/claims_tests.py` to cover API functionality, including listing, creating, and verifying claims, confirming the API is operational.

---

### **3. Frontend Architecture (UI/UX)**

-   **Description**: The user interface should be modern, responsive, and utility-first, using **Tailwind CSS**. It should feature custom branding with the provided SVG logos.
-   **Relevant Script(s)**: `_deploy/scripts/phase4_setup.sh`
-   **Status**: <span style="color:green">**Implemented.**</span>
    -   The `base.html` template has been switched to Tailwind, all core templates have been rewritten with Tailwind classes, and branding/styling from `files/css/` has been integrated.

---

### **4. Asynchronous AI "Sidecar" Integration**

-   **Description**: This is the most critical and complex feature. To prevent the main web application from blocking on long-running AI tasks, a pluggable, asynchronous architecture is specified. This involves conditional integration of:
    1.  **Celery & Redis**: To manage a background task queue.
    2.  **Pluggable AI Providers**: The system supports multiple AI backends, controlled by the `AI_PROVIDER` environment variable (`ollama` or `gemini`).
    3.  **Dockerized Services**: A `docker-compose.yml` file conditionally defining services for the web app, a Celery worker, and Redis. An `ollama_sidecar` service is also included if `AI_PROVIDER` is set to `ollama`.
    4.  **Asynchronous Workflow**: When a verification is requested, a task is sent to Celery. The `verify_claim_with_ai` Celery worker reads the `AI_PROVIDER` setting and delegates the request to the appropriate service (e.g., an HTTP call to the Ollama sidecar or an API call to the Gemini service). The worker then receives the result and updates the database.
-   **Relevant Script(s)**: `_deploy/scripts/setup.sh`, `_deploy/scripts/phase1_setup.sh`, `_deploy/scripts/phase2_setup.sh`, `_deploy/scripts/phase4_setup.sh`, `_deploy/scripts/phase5_setup.sh`
-   **Status**: <span style="color:green">**Implemented (Optional).**</span>
    -   **Conditional Integration**: The entire architecture (Celery, Redis, UI triggers, and dependencies) is now conditionally integrated, controlled by the `USE_AI_AGENTS` environment variable.
    -   **Pluggable Provider Model**: The system correctly switches between `ollama` and `gemini` providers based on the `AI_PROVIDER` environment variable.
    -   **Celery Task**: A Celery task `verify_claim_with_ai` has been implemented to handle the asynchronous verification for all supported providers.
    -   **UI Trigger**: A conditional "Verify with AI" button and a `TriggerAIVerificationView` have been added to the claim detail page.
    -   **CLI Interface**: A management command, `check_claim`, has been added for manual verification from the command line.
    -   **Docker Orchestration**: `docker-compose.yml` has been updated to conditionally include `redis`, `celery_worker`, and the `ollama_sidecar` services based on configuration.

---

### **5. Security Hardening**

-   **Description**: The application's security posture needs to be improved to match the specification in `files/security`. This includes enforcing HTTPS, setting secure cookie flags, restricting API access to authenticated users, and adding other security headers.
-   **Relevant Script(s)**: `_deploy/src/create_settings.py`
-   **Status**: <span style="color:red">**Not Implemented.**</span> The generated settings file is missing several critical security configurations. A detailed list of missing features can be found in `files/missing_security_features.md`.

---

### **6. Internationalization (i18n)**

-   **Description**: The application must support multiple languages. All user-facing strings in templates and Python code should be translatable. The build process must handle the creation and compilation of translation files.
-   **Relevant Script(s)**: `_deploy/scripts/setup.sh`, `_deploy/src/create_settings.py`
-   **Status**: <span style="color:green">**Implemented.**</span>
    -   All user-facing strings in templates and model choices have been marked for translation using Django's `{% translate %}` tag and `gettext_lazy`.
    -   The `setup.sh` script now copies pre-translated `.po` files for Spanish (`es`), German (`de`), and Czech (`cs`) from `_deploy/src/locale` into the generated application.
    -   The `compilemessages` command is run during setup to create the binary `.mo` files used by Django.
    -   A language switcher is available in the site's navigation bar.