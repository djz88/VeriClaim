# Plan for Asynchronous AI Sidecar Implementation

This document outlines the steps to integrate a Celery-based asynchronous task queue for AI-powered claim verification, using Docker for orchestration.

### Core Principle: Conditional Integration
The entire AI sidecar feature will be wrapped in a feature flag.
- **Environment Variable:** `USE_AI_AGENTS` (default: `False`)
- If `True`, all components (Celery, Redis, Ollama, UI elements) are enabled.
- If `False`, the application runs without any of the AI-related services or dependencies.

---

### Step 1: Conditionally Integrate Celery and Redis
*   **Goal:** Add the necessary libraries and configure Django to work with Celery, only if `USE_AI_AGENTS` is enabled.
*   **Actions:**
    1.  **Modify `_deploy/scripts/setup.sh`**: Add `requests` to the base `pip install` command. Conditionally add `celery` and `redis` to `requirements.txt` only if `USE_AI_AGENTS` is set to `true`.
    2.  **Modify `_deploy/src/create_settings.py`**: If `USE_AI_AGENTS` is `True`, add Celery broker and result backend configurations to the Django settings.
    3.  **Create `_deploy/src/celery.py`**: Create the Celery application instance file (this can be created unconditionally).
    4.  **Modify `_deploy/scripts/phase1_setup.sh`**: If `USE_AI_AGENTS` is `True`, add a command to copy the `celery.py` file and modify `factchecking_tool/config/__init__.py` to ensure the Celery app is loaded.

### Step 2: Create the Asynchronous Verification Task
*   **Goal:** Define the Celery task that will perform the AI verification in the background. This file will be created regardless, but the task will only be called if the feature is enabled.
*   **Actions:**
    1.  **Create `_deploy/src/claims_tasks.py`**: Create a new file to define Celery tasks related to the `claims` app.
    2.  **Define `verify_claim_with_ai` task**: Inside the new `claims_tasks.py` file, create a task that accepts a `claim_id`.
    3.  **Task Logic**: The task will fetch the `Claim` object, make an HTTP request to the `ollama_sidecar` service, parse the AI's response, and update the `ai_confidence_score` and `status` fields of the claim.
    4.  **Modify `_deploy/scripts/phase2_setup.sh`**: Add a command to copy `claims_tasks.py` into the `factchecking_tool/claims/` directory.

### Step 3: Conditionally Trigger the Task from the UI
*   **Goal:** Allow authorized users (Editors) to start the AI verification process from the UI, but only if the feature is enabled.
*   **Actions:**
    1.  **Modify `_deploy/src/general_context_processors.py`**: Add `USE_AI_AGENTS` to the global template context.
    2.  **Modify `_deploy/scripts/phase4_setup.sh`**:
        *   In `claim_detail.html`, use an `{% if USE_AI_AGENTS %}` block to conditionally render the "Verify with AI" button.
        *   Create the new URL and `TriggerAIVerificationView` as before. This view will only be reachable if the button is present (i.e., if `USE_AI_AGENTS` is `True`).

### Step 4: Conditionally Dockerize the New Services
*   **Goal:** Add the new services to the Docker environment, but only if the feature is enabled.
*   **Actions:**
    1.  **Modify `_deploy/scripts/phase5_setup.sh`**:
        *   Wrap the creation of the `redis`, `celery_worker`, and `ollama_sidecar` services in the `docker-compose.yml` within an `if` block that checks if `USE_AI_AGENTS` is `true`.
        *   The `web` service's dependency on `redis` (`depends_on`) will also be conditional.

### Step 5: Finalize and Document
*   **Goal:** Update the project documentation to reflect the new optional architecture.
*   **Actions:**
    1.  **Modify `strategy-steps.md`**: Update the "Asynchronous AI 'Sidecar' Integration" section to "Implemented (Optional)" and describe the new `USE_AI_AGENTS` feature flag.
    2.  **Modify `structure.md` and `PROJECT_CONTEXT.md`**: Update as needed to reflect the conditional nature of the AI architecture.
