# VeriClaim: A Fact-Checking Platform

VeriClaim is a Django-based web application for submitting, viewing, and fact-checking claims. It provides a modern, filterable user interface, user profiles with reputation scoring, and a robust backend that supports both manual and AI-powered verification.

> **Note:** This project is under active development and was created with significant assistance from Google's Gemini and code assist for research purposes and is part of a [Hackweek 25 Project](https://hackweek.opensuse.org/25/projects/opensource-fact-checking-tool-with-ai-helper).

## Some screnshots
![sreenshot 1(docs/screnshots/screenshot-localhost-2025.12.09-10_05_53.png)
![sreenshot 2(docs/screnshots/screenshot-localhost-2025.12.10-10_08_31.png)
![sreenshot 3(docs/screnshots/screenshot-localhost-2025.12.10-10_08_53.png)


## Features

-   **Claim Submission:** Users can submit claims with supporting context and evidence links.
-   **AI-Powered Verification:** Optional integration with AI models (via Ollama or Gemini) to automatically verify claims.
-   **Manual Verification:** "Editor" users have the permissions to manually verify or reject claims.
-   **Reputation & Profiles:** Users have public profiles that showcase their submitted claims and a reputation score.
-   **Tagging & Filtering:** Claims can be tagged with categories (e.g., "Science", "Politics"), and the main dashboard can be filtered by these tags or by verification status.
-   **Notification System:** Users receive notifications when their submitted claims are reviewed.
-   **REST API:** A DRF-based API is available for programmatic interaction.
-   **Internationalization (i18n) & Localization (l10n):** The application is built with full support for multiple languages. Refer to [Translation and Localization Guide](docs/translations.md) for details on adding new languages.
-   **Dark theme:** Users can switch to dark theme.

## Project Architecture

This project uses a unique generator-based architecture. The "source code" of the application resides entirely within the `_deploy/` directory. When the setup scripts are run, they generate the complete, runnable Django application in a new `factchecking_tool/` directory.

-   **`_deploy/`**: This is the **source directory**. All modifications to the application's logic, database models, templates, and configuration should be made to the files within this directory. For deployment purposes, only this directory (and its contents) needs to be present in the build environment before running the setup script.
-   **`factchecking_tool/`**: This is the **generated directory**. Do not edit files in here directly, as they will be overwritten the next time you run the setup script.

## Requirements

To build and run this project, you will need the following dependencies installed on your system:
- `python3`
- `python3-venv`
- `git`
- `curl`
- `tar`
- `lsof`
- `pgrep`
- `pkill`

For specific features, you will also need:
- **Docker Mode:** `docker` and `docker-compose`.
- **AI Agents (Simple Mode):** `redis-server`.

## Setup and Running the Application

The project includes a powerful setup script that handles everything from creating the virtual environment to seeding the database.

### Option 1: Simple Local Development (SQLite)

This is the fastest way to get the application running locally.

1.  **Run the setup script:**
    ```bash
    ./_deploy/scripts/setup.sh run
    ```
2.  The script will perform all necessary setup steps, including generating the project, installing dependencies, applying migrations, loading test data, and starting the development server.

Once complete, the application will be running at **`http://localhost:8000`**. You can log in to the admin panel at `/admin` with the username `admin` and password `admin`.

### Option 2: Docker-Based Deployment (PostgreSQL + Redis)

For a more production-like environment, you can run the application using Docker (**NOT TESTED**).

1.  **Run the setup script in Docker mode:**
    ```bash
    ./_deploy/scripts/setup.sh run --docker
    ```
2.  This will generate the application and a `docker-compose.yml` file at the project root.
3.  **Start the services with Docker Compose:**
    ```bash
    docker-compose up
    ```
The application will be available at `http://localhost`.

## Testing

The project includes a test suite to ensure code quality and prevent regressions. You can run the tests using the following command:

```bash
./_deploy/scripts/setup.sh test
```

This will execute the Django unit tests for the generated application.

## Test Data and Credentials

The `setup.sh run` command automatically loads a comprehensive set of test data, including users with different roles, claims, evidence, and tags. This makes it easy to explore the application's features immediately after setup.

The following user accounts are created:

| Username           | Password      | Role(s)              |
| ------------------ | ------------- | -------------------- |
| `admin`            | `admin`       | Superuser            |
| `john_doe`         | `password123` | Contributor          |
| `sara_connors`     | `password123` | Contributor          |
| `peter_jones`      | `password123` | Contributor          |
| `lisa_ray`         | `password123` | Contributor          |
| `jane_editor`      | `password123` | Editor, Staff        |
| `mike_reviewer`    | `password123` | Editor               |
| `test_contributor` | `test`        | Test Contributor     |

## Generated Application Structure

When you run the setup script, it generates a complete Django application inside the `factchecking_tool/` directory. The structure is as follows:

```
factchecking_tool/
├── claims/
│   ├── admin.py
│   ├── admin_forms.py
│   ├── apps.py
│   ├── management/
│   │   ├── __init__.py
│   │   └── commands/
│   │       ├── __init__.py
│   │       └── check_claim.py
│   ├── migrations/
│   │   └── __init__.py
│   ├── models.py
│   ├── signals.py
│   ├── tasks.py
│   ├── templates/
│   │   └── claims/
│   │       ├── claim_detail.html
│   │       ├── claim_form.html
│   │       └── claim_list.html
│   ├── tests.py
│   └── views.py
├── config/
│   ├── __init__.py
│   ├── asgi.py
│   ├── celery.py
│   ├── settings.py
│   ├── urls.py
│   └── wsgi.py
├── db.sqlite3
├── manage.py
├── static/
│   ├── css/
│   │   └── custom_styles.css
│   └── img/
│       ├── logo_dark.svg
│       ├── logo_horizontal_dark.svg
│       ├── logo_horizontal.svg
│       └── logo.svg
├── templates/
│   ├── account/
│   │   ├── login.html
│   │   └── signup.html
│   ├── admin/
│   │   └── claim_status_intermediate.html
│   ├── base.html
│   └── registration/
│       └── login.html
├── users/
│   ├── admin.py
│   ├── apps.py
│   ├── context_processors.py
│   ├── forms.py
│   ├── migrations/
│   │   └── __init__.py
│   ├── models.py
│   ├── tests.py
│   ├── urls.py
│   └── views.py
└── venv/
```

## AI Agent Configuration

The AI verification system is optional and configured via environment variables **before** running the setup script. The script will generate the necessary `.env` file based on these variables.

-   `USE_AI_AGENTS`: Set to `"True"` to enable AI features.
-   `AI_PROVIDER`: Choose between `"ollama"` (default) or `"gemini"`.
-   `OLLAMA_MODEL_NAME`: Specify the model to use with Ollama (e.g., `mistral`, `llama3`, `smollm`). Users should consider the specific characteristics, biases, and performance implications of their chosen AI model.
-   `GEMINI_API_KEY`: Your API key is required if using the `gemini` provider.

**Example: Running with AI Agents Enabled**
```bash
# Set the environment variables for this command
USE_AI_AGENTS="True" AI_PROVIDER="ollama" OLLAMA_MODEL_NAME="mistral" ./_deploy/scripts/setup.sh run
```

## Available Commands

The `setup.sh` script provides several useful commands for managing the application lifecycle:

-   `./_deploy/scripts/setup.sh run`: Cleans, builds, and runs the application in simple mode.
-   `./_deploy/scripts/setup.sh run --docker`: Cleans, builds, and prepares the application for Docker.
-   `./_deploy/scripts/setup.sh clean`: Removes all generated application files and artifacts.
-   `./_deploy/scripts/setup.sh test`: Runs the Django unit test suite for the application.
-   `./_deploy/scripts/setup.sh testdata`: Loads seed data into the database.
-   `./_deploy/scripts/setup.sh start`: Starts the web server and AI worker services (for simple mode with AI enabled).
-   `./_deploy/scripts/setup.sh stop`: Stops any background services (Redis, Celery, etc.) started by the `start` command.
