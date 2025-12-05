#!/bin/bash
# This script performs the project restructuring and environment setup for Phase 1.
# It assumes the initial Django project has already been created by 'setup.sh'.

set -e

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

echo "--- Starting Phase 1 Setup ---"

# 1. Initialize Git repository if it doesn't exist
if [ ! -d ".git" ]; then
    git config --global user.email "`whoami`@`hostname`"
    git config --global user.name "`whoami`"

    echo "Initializing Git repository..."
    git init
    git add .
    git commit -m "Initial project setup from script"
else
    echo "Git repository already exists."
fi

# 2. Refactor project layout
echo "Refactoring project layout..."
if [ -d "factchecking_tool/factchecking_tool" ]; then
    mv factchecking_tool/factchecking_tool factchecking_tool/config
    echo "Renamed 'factchecking_tool/factchecking_tool' directory to 'factchecking_tool/config'."
else
    echo "'factchecking_tool/config' directory already exists or 'factchecking_tool/factchecking_tool' not found."
fi


# 3. Create .env and generate new settings file
echo "Creating .env file and generating new settings.py..."

# Extract secret key from the original settings file and create .env
if [ ! -f ".env" ]; then
    if [ -f "factchecking_tool/config/settings.py" ]; then
        # Grab the secret key from the original settings.py
        SECRET_KEY_LINE=$(grep -oE "^SECRET_KEY = '.*'" factchecking_tool/config/settings.py)
        SECRET_KEY=$(echo "$SECRET_KEY_LINE" | sed -e "s/SECRET_KEY = '\(.*\)'/\1/")

        echo "Creating .env file with default settings..."
        cat > .env << EOL
# --- Core Django Settings ---
# WARNING: Do not run in production with DEBUG=True
SECRET_KEY=$SECRET_KEY
# Set to 'production' for production environments
DJANGO_ENV=development
DEBUG=True
# Comma-separated list of allowed hosts. Use '*' for all hosts in development.
ALLOWED_HOSTS=127.0.0.1,localhost

# --- Database Configuration ---
# Default to SQLite for simple local development
DB_ENGINE=django.db.backends.sqlite3
DB_NAME=db.sqlite3
DB_USER=
DB_PASS=
DB_HOST=
DB_PORT=

# --- Cache Configuration ---
# Default to in-memory cache for simple local development
CACHE_URL=locmem://
# Example for Redis (used in Docker setup)
# CACHE_URL=redis://redis:6379/1
EOL
        echo "A default .env file has been created."
    else
        echo "Warning: Original settings.py not found. Could not create .env file."
        exit 1
    fi
else
    echo ".env file already exists."
fi

# 4. Generate settings.py from template
echo "Deleting old settings file and generating new one..."
rm -f factchecking_tool/config/settings.py
# Note: create_settings.py is now in the _deploy/src/ directory
python3 "$(dirname "$SCRIPT_DIR")/src/create_settings.py" "$SETUP_MODE" > factchecking_tool/config/settings.py
echo "New factchecking_tool/config/settings.py file generated."

# 5. Update other configuration files
echo "Updating references in manage.py, wsgi.py, and asgi.py..."
sed -i "s/factchecking_tool.settings/config.settings/g" factchecking_tool/manage.py
sed -i "s/factchecking_tool.settings/config.settings/g" factchecking_tool/config/wsgi.py
sed -i "s/factchecking_tool.settings/config.settings/g" factchecking_tool/config/asgi.py
echo "Updated manage.py, wsgi.py, and asgi.py."

# 6. Conditionally set up Celery for AI integration
if [ "$(echo "${USE_AI_AGENTS}" | tr '[:upper:]' '[:lower:]')" == "true" ]; then
    echo "Setting up Celery configuration for AI integration..."
    cp "$(dirname "$SCRIPT_DIR")/src/celery.py" factchecking_tool/config/celery.py

    # Modify factchecking_tool/config/__init__.py to load Celery app
    echo "from .celery import app as celery_app" >> factchecking_tool/config/__init__.py
    echo "__all__ = ('celery_app',)" >> factchecking_tool/config/__init__.py
else
    echo "AI integration (Celery) is disabled. Skipping Celery setup."
fi

echo "--- Phase 1 Setup Complete ---"
