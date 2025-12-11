# Fact-Checking Tool - Project Architecture

This document describes the two main parts of the project: the **Generator Source** and the **Generated Application**.

## 1. Generator Source Structure

The root directory contains the source code for the application generator. This is what should be checked into version control.

```
.
├── _deploy/
│   ├── scripts/
│   │   ├── setup.sh
│   │   ├── phase1_setup.sh
│   │   └── ...
│   └── src/
│       ├── create_settings.py
│       └── locale/
│           ├── es/
│           ├── de/
│           └── cs/
└── ... (documentation files like this one)
```

- **`_deploy/scripts/`**: Contains shell scripts that build the Django application.
- **`_deploy/src/`**: Contains helper files (e.g., Python scripts that generate config files) used by the scripts.


## 2. Generated Application Structure (`factchecking_tool/`)

When you run `./_deploy/scripts/setup.sh run`, the following directory is created, containing the entire Django application. This directory is a build artifact and should not be manually edited.

```
factchecking_tool/
├── manage.py                   # Entry point for command line utilities
├── venv/                       # Python virtual environment
├── locale/                     # Compiled translation files
│   ├── es/
│   ├── de/
│   └── cs/
├── config/                     # Main project configuration directory
│   ├── settings.py             # Main settings file
│   ├── urls.py                 # Main URL routing
│   ├── wsgi.py                 # WSGI entry point
│   ├── asgi.py                 # ASGI entry point
│   └── celery.py               # Celery application instance
├── users/                      # Custom User App
│   ├── models.py               # User, Notification models
│   ├── admin.py
│   └── context_processors.py   # For global template variables (e.g. notification count)
├── claims/                     # Core Domain App
│   ├── migrations/
│   ├── models.py               # Claim, Evidence, Tag models
│   ├── forms.py                # Claim creation formsets
│   ├── admin_forms.py          # Custom forms for the admin interface
│   ├── views.py                # View logic for claims
│   ├── urls.py                 # URLs for claims app
│   ├── signals.py              # Post-save signals for notifications
│   ├── tasks.py                # Celery tasks for claims processing
│   └── templates/              # Templates specific to the claims app
│       └── claims/
│           ├── claim_form.html
│           └── claim_detail.html
├── integrations/               # App for external AI/LLM agent integrations
│   ├── migrations/
│   └── models.py
└── templates/                  # Global HTML templates
    └── base.html
```

## 3. Multi-Node Deployment Strategy

To meet your requirement for a multi-node frontend and backend:

- **Stateless Frontend (Django)**:
    - **Sessions**: You must use Redis or the Database for session storage (`SESSION_ENGINE`). This allows a user to hit any application node without losing their session.
    - **Static Files**: Use WhiteNoise to serve static files (CSS/JS) directly from the Django nodes, which simplifies deployment.
- **Load Balancer**: Place Nginx or a Cloud Load Balancer in front of your Django nodes.
- **Backend Database**:
    - **PostgreSQL**: Recommended. It supports master-slave replication.
    - **Read/Write Splitting**: Django allows you to define multiple database connections. You can route "read" operations to read-replicas and "write" operations to the primary node.

## 4. Security & Access Control

- **Authentication**:
    - **Session Auth**: For the web frontend (humans).
    - **Token/JWT Auth**: For the Integration API (external tools/agents).
- **Permissions**:
    - **Group**: `Contributors`: Can add claims.
    - **Group**: `Editors`: Can change, delete, and verify claims.
- **Row-level Security**: Users can only edit their own unverified claims.

## 5. Suggestions

- **Asynchronous Verification**: If an external verification agent is slow, use a task queue like Celery or Django-RQ to offload the verification task to a background worker.
- **Audit Logging**: The `VerificationLog` model is crucial. Always track who changed a claim's status and why. This is now enforced for all status changes within the Django admin interface.
- **API Throttling**: The integration API should implement throttling (rate limiting) to prevent external agents from overwhelming the system.

