#!/bin/bash
# This script performs the project restructuring and environment setup for Phase 1.
# It assumes the initial Django project has already been created by 'setup.sh'.

set -e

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
if [ -d "factchecking_tool" ]; then
    mv factchecking_tool config
    echo "Renamed 'factchecking_tool' directory to 'config'."
else
    echo "'config' directory already exists or 'factchecking_tool' not found."
fi


# 3. Update configuration files
echo "Updating configuration files..."
sed -i "s/factchecking_tool.settings/config.settings/g" manage.py
sed -i "s/factchecking_tool.urls/config.urls/g" config/settings.py
sed -i "s/factchecking_tool.wsgi.application/config.wsgi.application/g" config/settings.py
sed -i "s/factchecking_tool.asgi.application/config.asgi.application/g" config/settings.py
sed -i "s/factchecking_tool.settings/config.settings/g" config/wsgi.py
sed -i "s/factchecking_tool.settings/config.settings/g" config/asgi.py
echo "Updated manage.py, settings.py, wsgi.py, and asgi.py."

# 4. Environment Configuration
echo "Configuring environment..."

# Extract secret key and create .env file
if [ ! -f ".env" ]; then
    # Grab the secret key from settings.py, being careful about special characters
    SECRET_KEY_LINE=$(grep -oE "^SECRET_KEY = '.*'" config/settings.py)
    SECRET_KEY=$(echo "$SECRET_KEY_LINE" | sed -e "s/SECRET_KEY = '\(.*\)'/\1/")

    echo "Creating .env file..."
    cat > .env << EOL
SECRET_KEY=$SECRET_KEY
DEBUG=True
EOL
    echo ".env file created with SECRET_KEY and DEBUG=True."
else
    echo ".env file already exists."
fi

# Modify settings.py to use python-decouple
echo "Updating settings.py to use python-decouple..."
# Add imports
sed -i '1s/^/from decouple import config\n/' config/settings.py
sed -i '1s/^/from pathlib import Path\n/' config/settings.py
# Replace SECRET_KEY and DEBUG
sed -i "s|^SECRET_KEY = .*|SECRET_KEY = config('SECRET_KEY')|" config/settings.py
sed -i "s/^DEBUG = .*/DEBUG = config('DEBUG', default=False, cast=bool)/" config/settings.py

echo "--- Phase 1 Setup Complete ---"