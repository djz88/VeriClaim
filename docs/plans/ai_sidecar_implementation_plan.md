# Plan for Asynchronous AI Agent Implementation - **Implemented**

This document outlines the steps to integrate a Celery-based asynchronous task queue for AI-powered claim verification, supporting multiple AI providers and using Docker for orchestration.

### Core Principle: Conditional and Pluggable Integration - **Implemented**
The entire AI feature is conditional and allows for different AI providers.

- **Primary Feature Flag:** `USE_AI_AGENTS` (default: `False`). If `False`, no AI features are enabled. - **Implemented**
- **Provider Selection:** `AI_PROVIDER` (default: `ollama`). Determines which AI service to use. - **Implemented**
  - `ollama`: Uses a local, self-hosted Ollama sidecar container. - **Implemented**
  - `gemini`: Uses the cloud-based Google Gemini API. - **Implemented**
- **API Keys:** `GEMINI_API_KEY` is required if `AI_PROVIDER` is `gemini`. - **Implemented**

---

### Step 1: Conditionally Integrate Dependencies - **Implemented**
*   **Goal:** Add the necessary libraries for the chosen AI provider and configure Django to work with Celery, only if `USE_AI_AGENTS` is enabled. - **Implemented**
*   **Actions:**
    1.  **Modify `_deploy/scripts/setup.sh`**:
        *   Conditionally add `celery` and `redis` if `USE_AI_AGENTS` is `true`. - **Implemented**
        *   Conditionally add `google-generativeai` if `AI_PROVIDER` is `gemini`. - **Implemented**
    2.  **Modify `_deploy/src/create_settings.py`**:
        *   If `USE_AI_AGENTS` is `True`, add Celery/Redis configurations. - **Implemented**
        *   Read `AI_PROVIDER` and `GEMINI_API_KEY` from environment variables. - **Implemented**
    3.  **Modify `_deploy/scripts/phase1_setup.sh`**: If `USE_AI_AGENTS` is `True`, copy the `celery.py` file and configure the Celery app loading. - **Implemented**

### Step 2: Create the Asynchronous Verification Task - **Implemented**
*   **Goal:** Define a single Celery task that can delegate to the appropriate AI provider. - **Implemented**
*   **Actions:**
    1.  **Create `_deploy/src/claims_tasks.py`**: This file will define the `verify_claim_with_ai` task. - **Implemented**
    2.  **Task Logic**:
        *   The task will fetch the `Claim` object and read the `AI_PROVIDER` setting. - **Implemented**
        *   **If `ollama`**: Make an HTTP request to the `ollama_sidecar` service. - **Implemented**
        *   **If `gemini`**: Use the `google-generativeai` library to call the Gemini API with the configured API key. - **Implemented**
        *   The task will parse the response and update the `ai_confidence_score`, `truthfulness_status`, and `process_status` fields of the claim. - **Implemented**
    3.  **Modify `_deploy/scripts/phase2_setup.sh`**: Copy `claims_tasks.py` into the `factchecking_tool/claims/` directory. - **Implemented**

### Step 3: Conditionally Trigger the Task from the UI - **Implemented**
*   **Goal:** Allow authorized users to start AI verification from the UI, regardless of the provider, as long as the feature is enabled. - **Implemented**
*   **Actions:**
    1.  **Modify `_deploy/src/general_context_processors.py`**: Add `USE_AI_AGENTS` and `AI_PROVIDER` to the global template context. - **Implemented**
    2.  **Modify `_deploy/scripts/phase4_setup.sh`**:
        *   In `claim_detail.html`, use an `{% if USE_AI_AGENTS %}` block to conditionally render the "Verify with AI" button. - **Implemented**
        *   The UI can optionally display which provider is active. - **Implemented**

### Step 4: Conditionally Dockerize the Services - **Implemented**
*   **Goal:** Add services to the Docker environment based on the selected configuration. - **Implemented**
*   **Actions:**
    1.  **Modify `_deploy/scripts/phase5_setup.sh`**:
        *   The `redis` and `celery_worker` services are added if `USE_AI_AGENTS` is `true`. - **Implemented**
        *   The `ollama_sidecar` service is **only** added if `USE_AI_AGENTS` is `true` AND `AI_PROVIDER` is `ollama`. - **Implemented**

### Step 5: Finalize and Document - **Implemented**
*   **Goal:** Update project documentation to reflect the new pluggable architecture. - **Implemented**
*   **Actions:**
    1.  **Modify `strategy-steps.md`**: Update the integration section to describe the provider model (`ollama` vs. `gemini`). - **Implemented**
    2.  **Modify `structure.md` and `PROJECT_CONTEXT.md`**: Update to reflect the new environment variables (`AI_PROVIDER`, `GEMINI_API_KEY`) and conditional `ollama_sidecar` service. - **Implemented**