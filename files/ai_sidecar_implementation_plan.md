# Plan for Asynchronous AI Agent Implementation

This document outlines the steps to integrate a Celery-based asynchronous task queue for AI-powered claim verification, supporting multiple AI providers and using Docker for orchestration.

### Core Principle: Conditional and Pluggable Integration
The entire AI feature is conditional and allows for different AI providers.

- **Primary Feature Flag:** `USE_AI_AGENTS` (default: `False`). If `False`, no AI features are enabled.
- **Provider Selection:** `AI_PROVIDER` (default: `ollama`). Determines which AI service to use.
  - `ollama`: Uses a local, self-hosted Ollama sidecar container.
  - `gemini`: Uses the cloud-based Google Gemini API.
- **API Keys:** `GEMINI_API_KEY` is required if `AI_PROVIDER` is `gemini`.

---

### Step 1: Conditionally Integrate Dependencies
*   **Goal:** Add the necessary libraries for the chosen AI provider and configure Django to work with Celery, only if `USE_AI_AGENTS` is enabled.
*   **Actions:**
    1.  **Modify `_deploy/scripts/setup.sh`**:
        *   Conditionally add `celery` and `redis` if `USE_AI_AGENTS` is `true`.
        *   Conditionally add `google-generativeai` if `AI_PROVIDER` is `gemini`.
    2.  **Modify `_deploy/src/create_settings.py`**:
        *   If `USE_AI_AGENTS` is `True`, add Celery/Redis configurations.
        *   Read `AI_PROVIDER` and `GEMINI_API_KEY` from environment variables.
    3.  **Modify `_deploy/scripts/phase1_setup.sh`**: If `USE_AI_AGENTS` is `True`, copy the `celery.py` file and configure the Celery app loading.

### Step 2: Create the Asynchronous Verification Task
*   **Goal:** Define a single Celery task that can delegate to the appropriate AI provider.
*   **Actions:**
    1.  **Create `_deploy/src/claims_tasks.py`**: This file will define the `verify_claim_with_ai` task.
    2.  **Task Logic**:
        *   The task will fetch the `Claim` object and read the `AI_PROVIDER` setting.
        *   **If `ollama`**: Make an HTTP request to the `ollama_sidecar` service.
        *   **If `gemini`**: Use the `google-generativeai` library to call the Gemini API with the configured API key.
        *   The task will parse the response and update the `ai_confidence_score`, `truthfulness_status`, and `process_status` fields of the claim.
    3.  **Modify `_deploy/scripts/phase2_setup.sh`**: Copy `claims_tasks.py` into the `factchecking_tool/claims/` directory.

### Step 3: Conditionally Trigger the Task from the UI
*   **Goal:** Allow authorized users to start AI verification from the UI, regardless of the provider, as long as the feature is enabled.
*   **Actions:**
    1.  **Modify `_deploy/src/general_context_processors.py`**: Add `USE_AI_AGENTS` and `AI_PROVIDER` to the global template context.
    2.  **Modify `_deploy/scripts/phase4_setup.sh`**:
        *   In `claim_detail.html`, use an `{% if USE_AI_AGENTS %}` block to conditionally render the "Verify with AI" button.
        *   The UI can optionally display which provider is active.

### Step 4: Conditionally Dockerize the Services
*   **Goal:** Add services to the Docker environment based on the selected configuration.
*   **Actions:**
    1.  **Modify `_deploy/scripts/phase5_setup.sh`**:
        *   The `redis` and `celery_worker` services are added if `USE_AI_AGENTS` is `true`.
        *   The `ollama_sidecar` service is **only** added if `USE_AI_AGENTS` is `true` AND `AI_PROVIDER` is `ollama`.

### Step 5: Finalize and Document
*   **Goal:** Update project documentation to reflect the new pluggable architecture.
*   **Actions:**
    1.  **Modify `strategy-steps.md`**: Update the integration section to describe the provider model (`ollama` vs. `gemini`).
    2.  **Modify `structure.md` and `PROJECT_CONTEXT.md`**: Update to reflect the new environment variables (`AI_PROVIDER`, `GEMINI_API_KEY`) and conditional `ollama_sidecar` service.
