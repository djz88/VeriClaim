#!/bin/bash
# This script performs the project restructuring and environment setup for Phase 1.
# It assumes the initial Django project has already been created by 'setup.sh'.

set -e

# This script is sourced by setup.sh, so it inherits PROJECT_DIR and APP_DIR.
# The current working directory is PROJECT_DIR.

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

echo "--- Starting Phase 1 Setup ---"

# Function to generate a Django SECRET_KEY
generate_secret_key() {
    python3 -c 'import random; print("".join(random.choice("abcdefghijklmnopqrstuvwxyz0123456789!@#$%^&*(-_=+)") for i in range(50)))'
}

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
if [ -d "$APP_DIR/$APP_DIR" ]; then
    mv "$APP_DIR/$APP_DIR" "$APP_DIR/config"
    echo "Renamed '$APP_DIR/$APP_DIR' directory to '$APP_DIR/config'."
else
    echo "'$APP_DIR/config' directory already exists or '$APP_DIR/$APP_DIR' not found."
fi


# 3. .env file setup
# This is now handled in the main setup.sh script to ensure configuration is
# set as the first step.


# 4. Generate settings.py from template
echo "Deleting old settings file and generating new one..."
rm -f "$APP_DIR/config/settings.py"
# Note: create_settings.py is now in the _deploy/src/ directory
python3 "$(dirname "$SCRIPT_DIR")/src/create_settings.py" "$SETUP_MODE" > "$APP_DIR/config/settings.py"
echo "New $APP_DIR/config/settings.py file generated."

# 5. Update other configuration files
echo "Updating references in manage.py, wsgi.py, and asgi.py..."
sed -i "s/$APP_DIR.settings/config.settings/g" "$APP_DIR/manage.py"
sed -i "s/$APP_DIR.settings/config.settings/g" "$APP_DIR/config/wsgi.py"
sed -i "s/$APP_DIR.settings/config.settings/g" "$APP_DIR/config/asgi.py"
echo "Updated manage.py, wsgi.py, and asgi.py."

# 6. Conditionally set up Celery for AI integration
if [ "${USE_AI_AGENTS,,}" = "true" ]; then
    echo "Setting up Celery configuration for AI integration..."
    cp "$(dirname "$SCRIPT_DIR")/src/celery.py" "$APP_DIR/config/celery.py"

    # Modify __init__.py to load Celery app
    echo "from .celery import app as celery_app" >> "$APP_DIR/config/__init__.py"
    echo "__all__ = ('celery_app',)" >> "$APP_DIR/config/__init__.py"
else
    echo "AI integration (Celery) is disabled. Skipping Celery setup."
fi

echo "--- Phase 1 Setup Complete ---"
