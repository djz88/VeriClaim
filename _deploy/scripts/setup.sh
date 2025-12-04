#!/bin/bash

# Exit immediately if a command exits with a non-zero status.
set -e

# Define the source directory for all generated code
SRC_DIR="factchecking_tool"

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

# --- Run All Phases ---
if [ "$1" == "run" ]; then
    export SETUP_MODE=""
    if [ "$2" == "--docker" ]; then
        export SETUP_MODE="DOCKER"
        echo "Running all setup phases in Docker mode..."
    else
        echo "Running all setup phases in simple mode..."
    fi

    # The setup scripts are now in the _deploy/scripts/ directory
    "$0" clean
    "$0" # This will read the exported SETUP_MODE
    source "$SCRIPT_DIR/phase1_setup.sh"
    source "$SCRIPT_DIR/phase2_setup.sh"
    source "$SCRIPT_DIR/phase3_setup.sh"
    source "$SCRIPT_DIR/phase4_setup.sh"
    source "$SCRIPT_DIR/phase5_setup.sh"
    
    echo "All setup phases complete!"
    if [ "$SETUP_MODE" == "DOCKER" ]; then
        echo "To start the Docker environment, run: docker-compose up"
    else
        # The script to run must be called from the root
        "$0" start
    fi
    exit 0
fi

if [ "$1" == "start" ]; then
    echo "Starting Django development server..."
    # Activate the venv from within the generated project directory and run the server
    cd "$SRC_DIR"
    source venv/bin/activate
    python manage.py runserver
    exit 0
fi

# --- Cleanup ---
if [ "$1" == "clean" ]; then
    echo "Cleaning up project..."
    # Remove the entire generated project directory
    rm -rf "$SRC_DIR"
    # Remove any stale directories from previous runs at the root
    rm -rf claims config
    # Remove root-level generated files
    rm -f .env docker-compose.yml Dockerfile requirements.txt .gitignore
    rm -rf proxy
    rm -f database_replication_strategy.md
    echo "Cleanup complete."
    exit 0
fi

# --- System Dependency Setup (no changes needed) ---
command_exists() {
    command -v "$1" >/dev/null 2>&1
}
if [ -f /etc/os-release ]; then
    . /etc/os-release
    OS=$ID
    MISSING_DEPS=()
    if ! command_exists python3 || ! python3 -m ensurepip --version >/dev/null 2>&1 || ! python3 -m venv -h >/dev/null 2>&1 || ! command_exists git; then
        if [ "$OS" = "debian" ] || [ "$OS" = "ubuntu" ]; then
            MISSING_DEPS+=("python3" "python3-pip" "python3-venv" "git")
        elif [ "$OS" = "opensuse-tumbleweed" ] || [ "$OS" = "opensuse-leap" ] || [ "$OS" = "sles" ]; then
            MISSING_DEPS+=("python3" "python3-pip" "python3-venv" "git-core")
        fi
    fi
    if [ "$SETUP_MODE" == "DOCKER" ]; then
        if ! command_exists docker; then
            MISSING_DEPS+=("docker")
        fi
    fi
    if [ ${#MISSING_DEPS[@]} -ne 0 ]; then
        echo "Error: Missing system dependencies:"
        for dep in "${MISSING_DEPS[@]}"; do
            echo "  - $dep"
        done
        echo "Please install them and run the script again."
        exit 1
    fi
fi

# --- User-level Project Setup ---

# Create the main output directory
mkdir -p "$SRC_DIR"

# Create .gitignore at the project root
if [ ! -f ".gitignore" ]; then
    cat > .gitignore << EOL
# Generated application artifacts
/$SRC_DIR/venv/
/$SRC_DIR/db.sqlite3

# Local artifacts
.env
.idea/
.vscode/

# Python cache
__pycache__/
/$SRC_DIR/__pycache__/
*.py[cod]
*$py.class
EOL
fi

# Create requirements.txt at the project root
cat > requirements.txt << EOL
django
python-decouple
djangorestframework
djangorestframework-simplejwt
django-allauth
django-filter
EOL

if [ "$SETUP_MODE" == "DOCKER" ]; then
    cat >> requirements.txt << EOL
psycopg2-binary
django-redis
whitenoise
gunicorn
EOL
fi

# Create a Python virtual environment inside the output directory
if [ ! -d "$SRC_DIR/venv" ]; then
    echo "Creating Python virtual environment in $SRC_DIR/venv..."
    python3 -m venv "$SRC_DIR/venv"
fi

# Activate the virtual environment
source "$SRC_DIR/venv/bin/activate"

# Install dependencies from requirements.txt
echo "Installing dependencies from requirements.txt..."
pip install -r requirements.txt

# Create a new Django project inside the output directory
if [ ! -f "$SRC_DIR/manage.py" ]; then
    echo "Creating Django project in $SRC_DIR/..."
    # The project name is the same as the output directory name
    django-admin startproject "$SRC_DIR" "$SRC_DIR"
fi

# Create core apps inside the output directory
echo "Creating Django apps in $SRC_DIR/..."
(
    cd "$SRC_DIR"
    if [ ! -d "users" ]; then
        python manage.py startapp users
    fi
    if [ ! -d "claims" ]; then
        python manage.py startapp claims
    fi
)

echo ""
echo "Setup complete!"
echo "To activate the virtual environment, run: source $SRC_DIR/venv/bin/activate"
echo "To clean up the environment, run: $0 clean"
echo "To proceed with project restructuring, run: source $SCRIPT_DIR/phase1_setup.sh"
