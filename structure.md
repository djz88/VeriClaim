Django Claim Verification System - Project Structure

1. Directory StructureThis structure adheres to the "Two Scoops of Django" best practices, separating configuration from apps and ensuring scalability.verification_project/
├── manage.py                   # Entry point for command line utilities
├── .env                        # Environment variables (DB credentials, Secret Keys)
├── requirements.txt            # Python dependencies
├── Dockerfile                  # Container definition for multi-node deployment
├── config/                     # Configuration Root
│   ├── __init__.py
│   ├── settings.py             # Main settings (imports from secure_settings.py)
│   ├── urls.py                 # Main URL routing
│   ├── wsgi.py                 # WSGI entry point for synchronous servers (Gunicorn)
│   └── asgi.py                 # ASGI entry point for async capabilities
├── apps/
│   ├── __init__.py
│   ├── users/                  # Custom User App
│   │   ├── models.py           # CustomUser model
│   │   └── views.py            # Login/OAuth logic
│   └── claims/                 # Core Domain App
│       ├── migrations/
│       ├── models.py           # Claim, Evidence, VerificationLog
│       ├── serializers.py      # DRF Serializers for API
│       ├── urls.py             # App-specific routing
│       ├── views.py            # UI Views and API ViewSets
│       └── services.py         # Business logic (e.g., calling external verification agents)
└── templates/                  # Global HTML templates
    └── base.html

2. Multi-Node Deployment StrategyTo meet your requirement for a multi-node frontend and backend:Stateless Frontend (Django):Sessions: You cannot store user sessions in files (default). You must use Redis or the Database for session storage (SESSION_ENGINE). This allows a user to hit Node A for a request and Node B for the next without logging out.Static Files: Do not serve static files (CSS/JS) from the Django nodes. Use WhiteNoise or upload them to object storage (AWS S3, Google Cloud Storage, Azure Blob) during the build process.Load Balancer: Place Nginx or a Cloud Load Balancer in front of your Django nodes.Backend Database:PostgreSQL: Recommended. It supports master-slave replication.Read/Write Splitting: Django allows you to define multiple database connections. You can route "read" operations (public viewing claims) to read-replicas and "write" operations (adding claims/verification) to the primary node.

3. Security & Access ControlAuthentication:Session Auth: For the web frontend (humans).Token/JWT Auth: For the Integration API (external tools/agents).Permissions:Group: Contributors: Can add_claim.Group: Editors: Can change_claim, delete_claim, and verify.Row-level Security: Users can only edit their own unverified claims.

4. SuggestionsAsynchronous Verification: If the external agent is slow (LLM based), do not make the HTTP request inside the Django view. Use Celery or Django-RQ to offload the verification task to a background worker.Audit Logging: The VerificationLog model (included in code) is crucial. Never just toggle a boolean is_verified. Always track who changed it and why.API Throttling: The integration API should implement throttling (rate limiting) to prevent the external agents from overwhelming the database.
