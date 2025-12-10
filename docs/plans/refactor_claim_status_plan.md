# Implementation Plan: Decouple Truthfulness and Verification Status

This document outlines the implementation plan to refactor the claim status system for better clarity. The goal is to separate the concept of a claim's truthfulness (True/False) from its verification process (Unverified, Verified by AI, Verified by Human).

## Phase 1: Backend - Data Model Refactoring

-   **Goal:** Modify the `Claim` and `VerificationLog` models to store truthfulness and process status separately.
-   **File to Modify:** `_deploy/scripts/phase2_setup.sh`

-   **Actions:**
    1.  In the `Claim` model definition:
        -   Rename the existing `VerificationStatus` enum to `ProcessStatus`.
        -   Update `ProcessStatus` choices to: `DRAFT`, `UNVERIFIED`, `VERIFIED_BY_HUMAN`, `VERIFIED_BY_AI`.
        -   Rename the `status` field to `process_status`.
        -   Add a new `TruthfulnessStatus` enum with choices: `TRUE`, `FALSE`, `NEEDS_INFO`.
        -   Add a new `truthfulness_status` field to the `Claim` model, using `TruthfulnessStatus` with a default of `NEEDS_INFO`.
    2.  In the `VerificationLog` model definition:
        -   Rename the `previous_status` and `new_status` fields to `previous_truthfulness` and `new_truthfulness` respectively.
        -   Update their `choices` to point to the new `Claim.TruthfulnessStatus` enum.

## Phase 2: Backend - Business Logic Adaptation

-   **Goal:** Update all backend logic to use the new two-field system.
-   **Files to Modify:** `_deploy/src/claims_tasks.py`, `_deploy/src/claims_views.py`, `_deploy/src/claims_admin.py`.

-   **Actions:**
    1.  **AI Task (`claims_tasks.py`):**
        -   The `verify_claim_with_ai` task will be modified.
        -   The AI's response (`status: "VERIFIED"`/`"REJECTED"`) will now map to the `truthfulness_status` field (`TruthfulnessStatus.TRUE` / `TruthfulnessStatus.FALSE`).
        -   Upon successful AI verification, the `process_status` will be set to `ProcessStatus.VERIFIED_BY_AI`.
        -   The `VerificationLog` creation will be updated to use the new `previous_truthfulness` and `new_truthfulness` fields.
        -   **Improve AI Explanation Formatting:** The logic constructing `ai_explanation` from the AI's response dictionary will be refined to produce a more human-readable string, avoiding raw Python dictionary output (brackets, quotes) on the frontend.
    2.  **Views & Admin (`claims_views.py`, `claims_admin.py`):**
        -   Update all places where the old `status` field was set.
        -   Manual "Verify" actions by an editor will now set `truthfulness_status` to `TRUE` and `process_status` to `VERIFIED_BY_HUMAN`.
        -   Manual "Reject" actions will set `truthfulness_status` to `FALSE` and `process_status` to `VERIFIED_BY_HUMAN`.
        -   The `PublishClaimView` will set the `process_status` to `UNVERIFIED` and `truthfulness_status` to `NEEDS_INFO`.

## Phase 3: Frontend - UI/Template Updates

-   **Goal:** Redesign the user interface to clearly display both aspects of a claim's status.
-   **File to Modify:** `_deploy/scripts/phase4_setup.sh` (which generates the templates).

-   **Actions:**
    1.  **Update `claim_list.html` and `claim_detail.html`:**
        -   The main status display will be changed to show the `truthfulness_status` (e.g., using prominent, colored badges for "TRUE", "FALSE").
        -   A secondary, more subtle indicator (e.g., an icon or small text) will be added to show the `process_status` ("Verified by AI", "Verified by Human", "Unverified").
        -   For example, a claim could be displayed as: **"TRUE"** (in green) with a small person icon next to it, indicating human verification.
    2.  **Update UI Labels and Filters:**
        -   Any frontend logic, such as filters or search, that relied on the old single `status` field will be updated to use either `truthfulness_status` or `process_status` as appropriate.

## Phase 4: Frontend and Core Model Refactoring (Subsequent Refactor)

-   **Goal:** To improve clarity and user experience, the core `Claim` model was further refactored to consolidate the ambiguous `title` and `description` fields into a single `statement` field.
-   **Files Modified:** `_deploy/scripts/phase2_setup.sh`, `_deploy/scripts/phase3_setup.sh`, `_deploy/scripts/phase4_setup.sh`, `_deploy/src/claims_forms.py`, `_deploy/src/claims_tasks.py`, `_deploy/src/check_claim_command.py`, `_deploy/src/claims_views.py`, `_deploy/src/claims_signals.py`, `_deploy/src/claims_tests.py`, `_deploy/src/users_tests.py`, `_deploy/src/seed_data.py`.

-   **Actions:**
    1.  **Model Update:** The `Claim` model's `title` and `description` fields were removed and replaced with a single `statement` field. The `verification_context` field was renamed to `submitter_context`.
    2.  **Downstream Updates:** All downstream code and templates—including admin pages, forms, views, API serializers, signals, tests, and database seeding scripts—were updated to use the new `statement` and `submitter_context` fields.