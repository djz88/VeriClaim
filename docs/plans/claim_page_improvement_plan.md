# Implementation Plan: Improving Claim Submission Clarity (Revised V3 - Final)

## 1. Rationale and Goal

The process for submitting and viewing a claim was confusing due to ambiguous field names (`title`, `description`, `verification_context`). This ambiguity impacted user experience and reduced the quality of the data sent to the AI fact-checker, leading to poor performance.

The goal of this comprehensive refactoring was to create a clear, unambiguous, and user-friendly workflow for the entire lifecycle of a claim. This was achieved by consolidating the core "claim" into a single `statement` field and renaming related fields for clarity across the **entire application**.

## 2. Final Implementation Steps (All Completed)

This plan was executed in sequence to ensure all parts of the application—**Models, Admin, Forms, Views, Templates, API, Signals, Tests, and Seed Data**—were updated consistently.

### Step 2.1: Refactor the `Claim` Data Model - **Completed**

**File Modified:** `_deploy/scripts/phase2_setup.sh`
- **Actions:** Model fields (`title`/`description` -> `statement`, `verification_context` -> `submitter_context`) and the `__str__` method were refactored.

### Step 2.2: Update Django Admin and Related Templates - **Completed**

**File Modified:** `_deploy/scripts/phase2_setup.sh`
- **Actions:** `ClaimAdmin`, `VerificationLogAdmin`, and the `claim_status_intermediate.html` template were updated.

### Step 2.3: Update Core Application Forms - **Completed**

**File Modified:** `_deploy/src/claims_forms.py`
- **Actions:** `ClaimForm` was updated to use the new model fields.

### Step 2.4: Update AI and Management Command Prompts - **Completed**

**Files Modified:** `_deploy/src/claims_tasks.py` and `_deploy/src/check_claim_command.py`
- **Actions:** The Celery task and management command prompts were updated to use the new fields.

### Step 2.5: Update User-Facing Templates - **Completed**

**File Modified:** `_deploy/scripts/phase4_setup.sh`
- **Actions:** The `claim_detail.html`, `claim_list.html`, `search_results.html`, and `user_profile.html` templates were updated.

### Step 2.6: Update API Serializer - **Completed**

**File Modified:** `_deploy/scripts/phase3_setup.sh`
**Actions:** In the `ClaimSerializer` class, the `fields` list was updated to replace `'title', 'description'` with `'statement'` and `'submitter_context'`.

### Step 2.7: Update Django Signals - **Completed**

**File Modified:** `_deploy/src/claims_signals.py`
**Actions:** In the `create_claim_notification` function, references to `instance.title` were replaced with a truncated `instance.statement`.

### Step 2.8: Update Views - **Completed**

**File Modified:** `_deploy/src/claims_views.py`
**Actions:** 
1. The `SearchView` was updated to query the `statement` and `submitter_context` fields.
2. The `TriggerAIVerificationView` was updated to use `claim.statement` in user-facing messages.

### Step 2.9: Update Test Suite - **Completed**

**Files Modified:** `_deploy/src/claims_tests.py` and `_deploy/src/users_tests.py`
**Actions:** The entire test suite was updated to use the new `statement` and `submitter_context` fields in object creation and assertions, ensuring all tests pass.

### Step 2.10: Update Seed Data Script - **Completed**

**File Modified:** `_deploy/src/seed_data.py`
**Actions:** The `create_hardcoded_claims` and `create_procedural_claims` functions were refactored to generate claims using the new data model, allowing the development database to be seeded correctly.

This revised plan is now a comprehensive and accurate record of the refactoring work performed.
