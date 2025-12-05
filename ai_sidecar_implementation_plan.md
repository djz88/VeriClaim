# Plan for Asynchronous AI Sidecar Implementation

This document outlines the steps to integrate a Celery-based asynchronous task queue for AI-powered claim verification, using Docker for orchestration.

### Step 1: Integrate Celery and Redis into the Django Project
*   **Goal:** Add the necessary libraries and configure Django to work with Celery.
*   **Actions:**
    1.  **Modify `_deploy/scripts/setup.sh`**: Add `celery` and `redis` to the `pip install` command to include them as project dependencies.
    2.  **Modify `_deploy/src/create_settings.py`**: Add Celery broker and result backend configurations to the Django settings, pointing to the Redis service (`CELERY_BROKER_URL = 'redis://redis:6379/0'`).
    3.  **Create `_deploy/src/celery.py`**: Create a new file that will define and configure the Celery application instance. This file will be copied into the `factchecking_tool/config/` directory.
    4.  **Modify `_deploy/scripts/phase1_setup.sh`**: Add a command to copy the new `celery.py` file into the `config` directory. Also, modify the creation of `factchecking_tool/config/__init__.py` to ensure the Celery app is loaded when Django starts.

### Step 2: Create the Asynchronous Verification Task
*   **Goal:** Define the Celery task that will perform the AI verification in the background.
*   **Actions:**
    1.  **Create `_deploy/src/claims_tasks.py`**: Create a new file to define Celery tasks related to the `claims` app.
    2.  **Define `verify_claim_with_ai` task**: Inside the new `claims_tasks.py` file, create a task that accepts a `claim_id`.
    3.  **Task Logic**: The task will fetch the `Claim` object, make an HTTP request to the `ollama_sidecar` service, parse the AI's response, and update the `ai_confidence_score` and `status` fields of the claim.
    4.  **Modify `_deploy/scripts/phase2_setup.sh`**: Add a command to copy `claims_tasks.py` into the `factchecking_tool/claims/` directory.

### Step 3: Trigger the Task from the Web Application
*   **Goal:** Allow authorized users (Editors) to start the AI verification process from the UI.
*   **Actions:**
    1.  **Modify `_deploy/scripts/phase4_setup.sh`**:
        *   Update `claim_detail.html` to include a new "Verify with AI" button, visible only to editors.
        *   Create a new URL and view (`TriggerAIVerificationView`) that will handle the button click.
        *   The view will call the Celery task with `.delay(claim.id)`, add a message to the user (e.g., "AI verification has been queued"), and redirect back to the claim detail page.

### Step 4: Dockerize the New Services
*   **Goal:** Update the Docker environment to include the new Redis, Celery worker, and Ollama services.
*   **Actions:**
    1.  **Modify `_deploy/scripts/phase5_setup.sh`**:
        *   Add a `redis` service to the `docker-compose.yml` using the official `redis:alpine` image.
        *   Add a `celery_worker` service. This service will build from the same `Dockerfile` as the `web` service but will have a different command: `celery -A config worker -l info`. It will depend on `redis`.
        *   Add an `ollama_sidecar` service using the `ollama/ollama` image.
        -   Ensure the `web` and `celery_worker` services are configured to use the `redis` service via environment variables.

### Step 5: Finalize and Document
*   **Goal:** Update the project documentation to reflect the new architecture.
*   **Actions:**
    1.  **Modify `strategy-steps.md`**: Update the "Asynchronous AI 'Sidecar' Integration" section to "Implemented" and describe the new workflow.
    2.  **Modify `structure.md`**: Add `claims/tasks.py` and `config/celery.py` to the generated application structure diagram.
    3.  **Modify `PROJECT_CONTEXT.md`**: Update the "Discrepancies" section to reflect that the AI architecture is now implemented.
