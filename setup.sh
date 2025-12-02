#!/bin/bash

# Exit immediately if a command exits with a non-zero status.
set -e

# --- Run All Phases ---
if [ "$1" == "run" ]; then
    echo "Running all setup phases..."
    ./setup.sh clean
    ./setup.sh
    source ./phase1_setup.sh
    source ./phase2_setup.sh
    source ./phase3_setup.sh
    echo "All setup phases complete!"
    ./setup.sh start
    exit 0
fi

if [ "$1" == "start" ]; then
    echo "Starting Django development server..."
    source venv/bin/activate
    python manage.py runserver
    exit 0
fi

# --- Cleanup ---
# If the first argument is "clean", remove the environment and exit.
if [ "$1" == "clean" ]; then
    echo "Cleaning up project..."
    rm -rf venv
    rm -rf factchecking_tool
    rm -rf config
    rm -rf users
    rm -rf claims
    rm -f manage.py
    rm -f db.sqlite3
    rm -f .env
    find . -type d -name "__pycache__" -exec rm -rf {} +
    find . -type f -name "*.pyc" -delete
    echo "Cleanup complete. Project directories, venv, and cache files have been removed."
    exit 0
fi

# --- System Dependency Setup ---

# Function to check if a command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Detect OS and install system packages if needed.
# This section requires root privileges and may prompt for a password.
if [ -f /etc/os-release ]; then
    . /etc/os-release
    OS=$ID
    if [ "$OS" = "debian" ] || [ "$OS" = "ubuntu" ]; then
        if ! command_exists python3 || ! python3 -m ensurepip --version >/dev/null 2>&1 || ! python3 -m venv -h >/dev/null 2>&1 || ! command_exists git; then
            echo "Detected Debian/Ubuntu. Installing system dependencies (python, pip, venv, git)..."
            sudo apt-get update
            sudo apt-get install -y python3 python3-pip python3-venv git
        fi
    elif [ "$OS" = "opensuse-tumbleweed" ] || [ "$OS" = "opensuse-leap" ] || [ "$OS" = "sles" ]; then
        if ! command_exists python3 || ! command_exists pip3 || ! python3 -m venv -h >/dev/null 2>&1 || ! command_exists git; then
            echo "Detected openSUSE/SLES. Installing system dependencies (python, pip, venv, git)..."
            sudo zypper install -y python3 python3-pip python3-venv git-core
        fi
    fi
else
    echo "Cannot determine OS to install system dependencies. Assuming dependencies are met."
fi


# --- User-level Project Setup ---
# The following commands run under the current user's privileges.

# Create .gitignore if it doesn't exist
if [ ! -f ".gitignore" ]; then
    echo "Creating .gitignore file..."
    cat > .gitignore << EOL
# Virtual Environment
venv/

# Python cache
__pycache__/
*.py[cod]
*$py.class

# Django
*.log
db.sqlite3
.idea/
.vscode/

# Environment
.env
EOL
else
    echo ".gitignore already exists. Skipping creation."
fi

# Create requirements.txt
echo "Creating requirements.txt file..."
cat > requirements.txt << EOL
django
python-decouple
psycopg2-binary
django-redis
djangorestframework
djangorestframework-simplejwt
django-allauth
django-filter
EOL


# Create a Python virtual environment if it doesn't exist
if [ ! -d "venv" ]; then
    echo "Creating Python virtual environment..."
    python3 -m venv venv
else
    echo "Virtual environment 'venv' already exists. Skipping creation."
fi

# Activate the virtual environment
source venv/bin/activate

# Install dependencies from requirements.txt
echo "Installing dependencies from requirements.txt..."
pip install -r requirements.txt

# Create a new Django project if it doesn't exist
if [ ! -f "manage.py" ]; then
    echo "Creating Django project..."
    django-admin startproject factchecking_tool .
else
    echo "Django project 'manage.py' already exists. Skipping creation."
fi

echo ""
echo "Setup complete!"
echo "To activate the virtual environment, run: source venv/bin/activate"
echo "To clean up the environment, run: ./setup.sh clean"
echo "To proceed with project restructuring, run: ./phase1_setup.sh"