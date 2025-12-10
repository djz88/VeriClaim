# Project Context for Gemini CLI

## Primary Context Files

**Note:** For a complete understanding of the project, always consider the following three files as the primary source of context:
1.  `PROJECT_CONTEXT.md` (This file): Outlines the project's core architecture and initial state.
2.  `docs/context/strategy-steps.md`: Details the implementation status of each feature and the strategic plan.
3.  `docs/context/structure.md`: Describes the file structure of both the generator and the final generated application.

## 0. Instructions for Gemini CLI

**IMPORTANT:** The shell scripts located in `_deploy/scripts/` (e.g., `setup.sh`, `phase*.sh`) are designed to be run in a clean deployment environment to generate the application. **DO NOT execute these scripts within the code assist process.** Their execution is outside the scope of direct code modification assistance and can lead to unintended side effects or environment changes. Treat them as source code that *describes* the build process, not as commands to be run by the AI assistant.

This document outlines the fundamental state and architecture of the `factchecking_tool` project. It is intended to be used as a reference to provide context for interactions with the Gemini CLI.

## 1. Core Architecture: A Script-Generated Application

The project follows a strict separation between generator source code and the generated application.

- **Generator Source (`_deploy/`)**: The project's "source code" is the collection of scripts and their helper files, all located within the `_deploy` directory. **All modifications to the application's design, logic, or configuration should be made by editing files within this directory.**
    - `_deploy/scripts/`: Contains the `setup.sh` and `phase*.sh` bash scripts that orchestrate the entire build.
    - `_deploy/src/`: Contains helper files, such as `create_settings.py`, which are read by the generator scripts.

- **Generated Application (`factchecking_tool/`)**: When you run `./_deploy/scripts/setup.sh run`, the scripts generate a new directory, `factchecking_tool/`, which contains the complete, runnable Django application.

- **Immutability of Source**: The generator scripts are designed to be immutable during the build process. They read from `_deploy/src/` but **only** write to the `factchecking_tool/` output directory. They must not modify their own source files.

- **Treat Generated Files as Artifacts**: Because the application files in `factchecking_tool/` are generated, you should treat them as **build artifacts**. Do not edit files like `factchecking_tool/config/settings.py` directly, as your changes **will be destroyed** the next time `./_deploy/scripts/setup.sh run` is executed.


## 2. The Setup and Execution Workflow

To build the application, the contents of the root directory (containing `_deploy/`) should be placed in a clean build environment, and then the following commands should be run.

### To Build and Run the Application:

1.  **Clean the Build Environment (IMPORTANT):** Always start from a clean state.
    ```bash
    ./_deploy/scripts/setup.sh clean
    ```
    This command will remove the `factchecking_tool/` directory and other temporary files.

2.  **Build and Run:**
    *   **For simple local development (SQLite database):**
        ```bash
        ./_deploy/scripts/setup.sh run
        ```
        This will generate the app inside the `factchecking_tool/` directory and start the Django development server at `http://localhost:8000`.

    *   **For a production-like Docker environment (PostgreSQL, Redis, Nginx):**
        ```bash
        ./_deploy/scripts/setup.sh run --docker
        ```
        This will generate the app inside `factchecking_tool/` and a `docker-compose.yml` at the root. You can then start the services with `docker-compose up`.

### How the Scripts Work Together:

- **`setup.sh`**: Creates the main `factchecking_tool/` output directory, creates the Python virtual environment inside it, installs dependencies, and creates the initial Django project structure. It then calls the `phase` scripts in order.
- **`create_settings.py`**: A robust Python script (located in `_deploy/src/`) that generates the entire `settings.py` file.
- **`phase1_setup.sh`**: Renames the project's default settings directory to `config/` within the `factchecking_tool/` directory.
- **`phase2_setup.sh`**: Populates the `models.py` files, creates the admin interface, and runs database migrations.
- **`phase3_setup.sh`**: Creates the API serializers, services, and user permission groups.
- **`phase4_setup.sh`**: Creates all the frontend view logic and HTML templates.
- **`phase5_setup.sh`**: Creates the `Dockerfile` and `docker-compose.yml` for deployment.

## 3. Final Application Structure (Generated in `factchecking_tool/`)

After running the setup, the generated `factchecking_tool/` directory will contain the running application:

- **`factchecking_tool/`**
    - **`manage.py`**: The Django command-line utility.
    - **`venv/`**: The Python virtual environment for this application.
    - **`config/`**: The main Django project directory.
        - `settings.py`: The generated settings file.
        - `urls.py`: The main URL router.
    - **`claims/`**: The core application for managing claims.
        - `models.py`, `views.py`, `serializers.py`, `templates/`
    - **`users/`**: The application for the custom user model.
    - **`db.sqlite3`**: The SQLite database file (if run in simple mode).

Files generated at the project root:
- **`Dockerfile` / `docker-compose.yml`**: Deployment files (if run in Docker mode).
- **`.env`**: Environment variables, including the `SECRET_KEY`.

## 4. Discrepancies and Future Strategy

This project aims to implement a sophisticated fact-checking tool with an advanced AI integration strategy and a modern frontend. However, there are notable differences between the project's specifications (as outlined in the `docs/` directory) and the application currently generated by the `_deploy/` scripts.

- **AI Agent Architecture**: The AI "sidecar" concept is now **Implemented (Optional)**. Its activation is controlled by the `USE_AI_AGENTS` environment variable. The architecture is pluggable, supporting multiple AI backends via the `AI_PROVIDER` environment variable (e.g., `ollama` or `gemini`). The core AI verification logic is integrated into a Celery task that delegates to the selected provider. If `AI_PROVIDER` is `gemini`, the `GEMINI_API_KEY` environment variable must be set. In a Docker environment, the `ollama_sidecar` service is only included if the provider is set to `ollama`. Additionally, a Django management command, `check_claim`, is available for manual verification from the command line. **AI verification results, including detailed explanations, are now displayed within the claim detail view in the user interface, and the integration with Ollama has been made more robust to handle JSON output more reliably.**
- **Frontend Framework**: The project now consistently uses **Tailwind CSS**, and the base templates have been updated accordingly.
- **API Routing**: The REST API is fully functional, and URL routing conflicts have been resolved.
- **Branding and Styling**: The custom SVG logos, detailed modern CSS styling (from `docs/assets/css/`), and **dark theme functionality** are now **Fully Integrated** into the generated application.
- **Security Posture**: There is a significant discrepancy between the security features outlined in `docs/specs/security` and the current implementation. Critical features like HTTPS enforcement and strict API permissions are missing. For a detailed breakdown of the gaps, please refer to `docs/reports/missing_security_features.md`.

For a detailed description of the *current generated application structure*, please refer to [`structure.md`](./structure.md).

To understand the plan for addressing these discrepancies and aligning the project with the full target architecture, please consult [`strategy-steps.md`](./strategy-steps.md).

## 5. Guidelines for Code Modifications by Gemini CLI

When making modifications, the following principles are paramount:

-   **Safety and Non-Regression:** All changes must prioritize safety and prevent regressions. Only the intended features or parts of the code should be affected.
-   **Reasoning for Destructive Operations:** Destructive operations (e.g., deletions, significant refactoring) must be thoroughly reasoned. This includes verifying that the affected code is not referenced elsewhere, or that any removed functionality is not a required feature.
-   **Test Coverage:** When adding new features or making significant changes, accompanying tests must be added to ensure the quality and correctness of the modifications.
-   **Adherence to Conventions:** All modifications must strictly adhere to existing project conventions, style, and architectural patterns.