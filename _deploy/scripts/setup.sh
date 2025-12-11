#!/bin/bash

# Exit immediately if a command exits with a non-zero status.
set -e

# --- Helper Functions ---
# Function to generate a Django SECRET_KEY
generate_secret_key() {
    python3 -c 'import random; print("".join(random.choice("abcdefghijklmnopqrstuvwxyz0123456789!@#$%^&*(-_=+)") for i in range(50)))'
}



# This function creates and populates the .env file, making it the source of truth.
setup_env_file() {
    echo "--- Setting up .env configuration ---"
    
    # Generate a secret key if one doesn't exist in the environment
    # This avoids overwriting an existing key if the user has set one
    if [ -z "${SECRET_KEY}" ]; then
        export GENERATED_SECRET_KEY=$(generate_secret_key)
    else
        export GENERATED_SECRET_KEY="${SECRET_KEY}"
    fi
    
    # Create the .env file from scratch for every 'run' to ensure correctness
    # for the chosen mode (Docker vs. simple)
    cat > .env << EOL
# --- Core Django Settings ---
SECRET_KEY="${GENERATED_SECRET_KEY}"
DJANGO_ENV=development
DEBUG=True
ALLOWED_HOSTS=127.0.0.1,localhost,proxy
EOL

    # Configure environment based on the setup mode
    if [ "$SETUP_MODE" == "DOCKER" ]; then
        echo "Configuring .env for Docker mode..."
        cat >> .env << EOL
# --- Database Configuration (Docker) ---
DB_ENGINE=django.db.backends.postgresql
DB_NAME=claims_db
DB_USER=postgres
DB_PASS=postgres
DB_HOST=db
DB_PORT=5432

# --- Redis/Celery Configuration (Docker) ---
CACHE_URL=redis://redis:6379/1
CELERY_BROKER_URL=redis://redis:6379/0
CELERY_RESULT_BACKEND=redis://redis:6379/0
EOL
    else # Simple mode
        echo "Configuring .env for simple mode..."
        cat >> .env << EOL
# --- Server Configuration (Simple) ---
# Uncomment the line below to run on a different host/port, e.g., 0.0.0.0:8000
# RUNSERVER_HOSTPORT=127.0.0.1:8000

# --- Database Configuration (Simple) ---
DB_ENGINE=django.db.backends.sqlite3
DB_NAME=db.sqlite3
DB_USER=
DB_PASS=
DB_HOST=
DB_PORT=

# --- Redis/Celery Configuration (Simple - requires manual start) ---
CACHE_URL=locmem://
CELERY_BROKER_URL=redis://localhost:6379/0
CELERY_RESULT_BACKEND=redis://localhost:6379/0
EOL
    fi

    # Append AI agent settings, which are mode-independent
    cat >> .env << EOL

# --- AI Agent Configuration ---
USE_AI_AGENTS=${USE_AI_AGENTS:-false}
AI_PROVIDER=${AI_PROVIDER:-ollama}
GEMINI_API_KEY=${GEMINI_API_KEY:-}
EOL
    
    echo ".env configuration is set."
}


# --- Absolute Path Setup ---
# Get the absolute path to the script itself and its directory.
# This makes the script independent of the directory it's run from.
SCRIPT_PATH=$(realpath -s "${BASH_SOURCE[0]}")
SCRIPT_DIR=$(dirname "$SCRIPT_PATH")
PROJECT_DIR=$(realpath -s "$SCRIPT_DIR/../..") # This is the project root (e.g., /home/djz88/app)

# Change to project root to ensure consistency for all commands.
cd "$PROJECT_DIR"

# --- Variable Definitions ---
# Name of the generated Django application directory
APP_DIR="factchecking_tool"
# Absolute path to the _deploy/src directory for helper files
DEPLOY_SRC_DIR="$PROJECT_DIR/_deploy/src"

# --- System Dependency Setup ---
check_dependencies() {
    command_exists() {
        command -v "$1" >/dev/null 2>&1
    }

    # Get OS info
    if [ -f /etc/os-release ]; then
        . /etc/os-release
    fi

    # List of all required commands
    REQUIRED_COMMANDS="python3 git curl tar lsof pgrep pkill gettext"
    
    if [ "${SETUP_MODE:-}" == "DOCKER" ]; then
        REQUIRED_COMMANDS="$REQUIRED_COMMANDS docker"
    else
        # For simple mode, we need sqlite3. On openSUSE, this requires the full python313 package.
        if [[ "$ID_LIKE" == *"suse"* ]]; then
            if ! python3 -c "import sqlite3" &> /dev/null; then
                MISSING_DEPS+=("python313")
            fi
        fi
    fi

    # If using AI agents in simple mode, check for Redis.
    if [ "$(echo "${USE_AI_AGENTS:-false}" | tr '[:upper:]' '[:lower:]')" = "true" ] && [ "${SETUP_MODE:-}" != "DOCKER" ]; then
        if ! command_exists "redis-server"; then
            echo "---" >&2
            echo "Error: Redis is required for AI agents in simple mode, but 'redis-server' was not found in your PATH." >&2
            echo "Please install Redis on your system." >&2
            if [[ "$ID" == "ubuntu" || "$ID" == "debian" ]]; then
                echo "On Debian/Ubuntu, try: sudo apt-get update && sudo apt-get install redis-server" >&2
            elif [[ "$ID" == "opensuse"* || "$ID_LIKE" == *"suse"* ]]; then
                echo "On openSUSE, try: sudo zypper install redis" >&2
            elif [[ "$OSTYPE" == "darwin"* ]]; then
                echo "On macOS with Homebrew, try: brew install redis" >&2
            else
                echo "Please install redis-server using your system's package manager." >&2
            fi
            echo "---" >&2
            exit 1
        fi
        REQUIRED_COMMANDS="$REQUIRED_COMMANDS redis-server"
    fi

    MISSING_DEPS=()
    for CMD in $REQUIRED_COMMANDS; do
        if ! command_exists "$CMD"; then
            MISSING_DEPS+=("$CMD")
        fi
    done

    if ! python3 -m venv -h >/dev/null 2>&1; then
        MISSING_DEPS+=("python3-venv")
    fi

    if [ ${#MISSING_DEPS[@]} -ne 0 ]; then
        echo "Error: Missing system dependencies:" >&2
        for dep in "${MISSING_DEPS[@]}"; do
            echo "  - $dep" >&2
            if [ "$dep" == "gettext" ]; then
                echo "    'gettext' is required for translations." >&2
                if [[ "$ID" == "ubuntu" || "$ID" == "debian" ]]; then
                    echo "    On Debian/Ubuntu, try: sudo apt-get install gettext" >&2
                elif [[ "$ID" == "opensuse"* || "$ID_LIKE" == *"suse"* ]]; then
                    echo "    On openSUSE, try: sudo zypper install gettext-tools" >&2
                elif [[ "$OSTYPE" == "darwin"* ]]; then
                    echo "    On macOS with Homebrew, try: brew install gettext" >&2
                else
                    echo "    Please install gettext using your system's package manager." >&2
                fi
            fi
            if [ "$dep" == "python313" ]; then
                echo "    On openSUSE, your python3 installation is missing the 'sqlite3' module." >&2
                echo "    This is likely because you have 'python313-base' installed instead of the full 'python313' package." >&2
                echo "    Please run 'sudo zypper install python313' to install the full package." >&2
            fi
        done
        exit 1
    fi
    echo "All system dependencies are satisfied."
}

# Run dependency check for all commands except the default scaffolding
if [ -n "$1" ]; then
    check_dependencies
fi

# --- Main Logic Functions ---
run_scaffolding() {
    # This function contains the logic for the default project scaffolding.
    # It accepts the USE_AI_AGENTS value as a parameter to avoid environment issues.
    local use_ai_agents_param="${1:-false}"

    echo "Setting up project structure, venv, and dependencies..."
    check_dependencies
    mkdir -p "$APP_DIR"

    if [ ! -f ".gitignore" ]; then
        cat > .gitignore << EOL
# Generated application artifacts
/$APP_DIR/venv/
/$APP_DIR/db.sqlite3

# Ollama installation (at project root)
/ollama/

# Local artifacts
.env
Procfile
.idea/
.vscode/

# Python cache
__pycache__/
/$APP_DIR/__pycache__/
*.py[cod]
*$py.class
EOL
    fi

    # Create a Procfile for Honcho to use in the project root
    if [ ! -f "Procfile" ]; then
        cat > Procfile << EOL
web: sh -c 'cd factchecking_tool && python manage.py runserver \$RUNSERVER_HOSTPORT'
worker: sh -c 'cd factchecking_tool && celery -A config:celery_app worker -l INFO'
EOL
    fi

    cat > requirements.txt << EOL
django
python-decouple
djangorestframework
djangorestframework-simplejwt
django-allauth
django-filter
Pillow
requests
honcho
EOL

    if [ "${SETUP_MODE:-}" == "DOCKER" ]; then
        cat >> requirements.txt << EOL
psycopg2-binary
django-redis
whitenoise
gunicorn
EOL
    fi

    if [ "$(echo "${use_ai_agents_param}" | tr '[:upper:]' '[:lower:]')" = "true" ]; then
        cat >> requirements.txt << EOL
celery
redis
EOL
        if [ "${AI_PROVIDER:-}" = "gemini" ]; then
            cat >> requirements.txt << EOL
google-genai
EOL
        fi
    fi

    if [ ! -d "$APP_DIR/venv" ]; then
        python3 -m venv "$APP_DIR/venv"
    fi

    source "$APP_DIR/venv/bin/activate"
    pip install -r requirements.txt

    if [ ! -f "$APP_DIR/manage.py" ]; then
        django-admin startproject "$APP_DIR" "$APP_DIR"
    fi

    (
        cd "$APP_DIR"
        if [ ! -d "users" ]; then python manage.py startapp users; fi
        if [ ! -d "claims" ]; then python manage.py startapp claims; fi
        if [ ! -d "integrations" ]; then python manage.py startapp integrations; fi
    )

    echo ""
    echo "Initial setup complete!"
    echo "To run the full application setup, use: $SCRIPT_PATH run"
}


# --- Main Command Dispatcher ---
COMMAND="${1:-default}"
case "$COMMAND" in
    run)
        # --- Phase 0: System Cleanup ---
        "$SCRIPT_PATH" clean

        # Determine setup mode from the start
        export SETUP_MODE=""
        if [ "$2" == "--docker" ]; then
            export SETUP_MODE="DOCKER"
        fi

        # --- Phase 0.5: Configuration Setup ---
        # This function now depends on SETUP_MODE, so it's called after it's set.
        setup_env_file

        # Load the .env file and export its variables for all subsequent processes.
        set -a; source .env; set +a
        
        # --- Dependency Check ---
        # This is called after sourcing .env so it can check for redis if needed.
        check_dependencies

        if [ "$SETUP_MODE" == "DOCKER" ]; then
            echo "Running all setup phases in Docker mode..."
        else
            echo "Running all setup phases in simple mode..."
        fi

        # --- Run all setup phases in the current process ---
        run_scaffolding "${USE_AI_AGENTS}"
        source "$SCRIPT_DIR/phase1_setup.sh"
        source "$SCRIPT_DIR/phase2_setup.sh"
        source "$SCRIPT_DIR/phase3_setup.sh"
        source "$SCRIPT_DIR/phase4_setup.sh"
        source "$SCRIPT_DIR/phase5_setup.sh"
        source "$SCRIPT_DIR/phase6_setup.sh"
        
        echo ">>> Setting up translation files..."
        cd "$APP_DIR"
        # Ensure we are in the virtualenv
        source venv/bin/activate

        # Copy pre-translated .po files
        echo "Copying pre-translated .po files..."
        mkdir -p "locale"
        cp -r "$DEPLOY_SRC_DIR/locale/." "locale/"

        # Compile the messages for use
        echo "Compiling translation files..."
        python manage.py compilemessages
        cd "$PROJECT_DIR" # Go back to project root

        echo "All setup phases complete!"
        if [ "$SETUP_MODE" == "DOCKER" ]; then
            echo "To start the Docker environment, run: docker-compose up"
        else
            # For simple mode, load test data, run tests, then call the unified 'start' command.
            if [ -z "$LOAD_TEST_DATA" ] || [ "$LOAD_TEST_DATA" = "true" ]; then
                "$SCRIPT_PATH" testdata
            fi
            "$SCRIPT_PATH" test
            "$SCRIPT_PATH" start
        fi
        exit 0
        ;;

    ollama|--ollama)
        OLLAMA_DIR="$PROJECT_DIR/ollama" # Ollama is at the project root
        OLLAMA_BIN="$OLLAMA_DIR/bin/ollama"
        OLLAMA_LIB="$OLLAMA_DIR/lib"

        case "$2" in
            start)
                echo "Starting local Ollama service..."
                if [ ! -f "$OLLAMA_BIN" ]; then
                    echo "Ollama is not installed. Please run './_deploy/scripts/setup.sh ollama' first."
                    exit 1
                fi
                
                # Set environment variables for local execution
                export OLLAMA_MODELS="$OLLAMA_DIR/models"
                export LD_LIBRARY_PATH="$OLLAMA_LIB:${LD_LIBRARY_PATH:-}"
                mkdir -p "$OLLAMA_MODELS"

                if lsof -i:11434 -t >/dev/null; then
                    echo "Port 11434 is already in use. Assuming Ollama service is running."
                elif ! pgrep -f "$OLLAMA_BIN serve" > /dev/null; then
                    echo "Starting Ollama service in the background..."
                    "$OLLAMA_BIN" serve > "$OLLAMA_DIR/ollama.log" 2>&1 &
                    
                    # Wait for the server to be ready
                    echo "Waiting for Ollama server to respond..."
                    retries=12 # 1 minute timeout (12 * 5 seconds)
                    count=0
                    while [ $count -lt $retries ]; do
                        if curl -s http://localhost:11434/ > /dev/null; then
                            echo "Ollama server is up."
                            break
                        fi
                        count=$((count+1))
                        echo "  - Retrying in 5 seconds... ($count/$retries)"
                        sleep 5
                    done

                    if [ $count -eq $retries ]; then
                        echo "Error: Ollama server did not start in time (1 minute timeout)." >&2
                        exit 1
                    fi
                else
                    echo "Ollama service is already running."
                fi

                # Pull the model if it's not present
                MODEL_NAME=${OLLAMA_MODEL_NAME:-mistral}
                if ! "$OLLAMA_BIN" list | grep -q "$MODEL_NAME"; then
                    echo "Pulling Ollama model: $MODEL_NAME..."
                    "$OLLAMA_BIN" pull "$MODEL_NAME"
                else
                    echo "Ollama model '$MODEL_NAME' is already available locally."
                fi
                ;;
            stop)
                echo "Stopping local Ollama service..."
                pkill -f "$OLLAMA_BIN serve" || echo "Ollama service was not running."
                ;;
            status)
                if pgrep -f "$OLLAMA_BIN serve" > /dev/null; then
                    echo "Ollama service is running."
                else
                    echo "Ollama service is not running."
                fi
                ;;
            # No --uninstall here, use 'clean --ollama' or 'clean --full'
            *)
                echo "Running standalone Ollama installation..."
                # Ensure environment is loaded for phase6 script
                if [ -f .env ]; then
                  set -a; source .env; set +a
                fi
                export USE_AI_AGENTS="True"
                export AI_PROVIDER="ollama"
                source "$SCRIPT_DIR/phase6_setup.sh"
                ;;
        esac
        exit 0
        ;;

    testdata)
        echo "Loading test data..."
        cd "$APP_DIR"
        # Copy the script into the app directory to run it, avoiding PYTHONPATH issues
        cp "$DEPLOY_SRC_DIR/seed_data.py" .
        source venv/bin/activate
        python seed_data.py
        rm seed_data.py
        exit 0
        ;;

    test)
        echo "Running Django unit tests..."
        cd "$APP_DIR"
        source venv/bin/activate
        python manage.py test
        exit 0
        ;;

    start)
        echo "Starting application services..."
        
        if [ -f .env ]; then set -a; source .env; set +a; fi
        
        if [ "$(echo "${USE_AI_AGENTS:-false}" | tr '[:upper:]' '[:lower:]')" = "true" ]; then
            # --- Start AI Services (Simple Mode) ---
            echo "Starting AI services for simple mode..."
            # 1. Start Redis
            if ! pgrep -f "redis-server" > /dev/null; then
                echo "Starting Redis server in the background..."
                redis-server --daemonize yes
                sleep 2
            else
                echo "Redis server is already running."
            fi
            
            # 2. Start Ollama
            if [ "${AI_PROVIDER:-}" = "ollama" ]; then
                "$SCRIPT_PATH" ollama start
            fi

            # 3. Start Web and Worker with Honcho
            echo "Starting web server and Celery worker with honcho..."
            echo "Press Ctrl+C to stop all processes."
            source "$APP_DIR/venv/bin/activate"
            honcho start
        else
            # --- Start Simple Django Server ---
            echo "Starting Django development server..."
            source "$APP_DIR/venv/bin/activate"
            cd "$APP_DIR"
            python manage.py runserver
        fi
        exit 0
        ;;

    stop)
        echo "Stopping all background services..."
        # The pkill command is a bit broad, but effective for this dev script.
        # Stop Ollama
        pkill -f "ollama serve" || echo "Ollama service was not running."
        # Stop Celery and Honcho (honcho will be the parent of the celery and web processes)
        pkill -f "honcho" || echo "Honcho was not running."
        # Stop Redis
        if command -v redis-cli >/dev/null 2>&1; then
            redis-cli shutdown || echo "Redis server was already stopped."
        else
            pkill -f "redis-server" || echo "Redis server was not running."
        fi
        echo "All services stopped."
        exit 0
        ;;

    clean)
        echo "Cleaning up generated application files..."
        rm -rf "$APP_DIR"
        # Other generated files at the PROJECT_DIR root
        rm -rf claims config
        rm -f .env docker-compose.yml Dockerfile requirements.txt .gitignore Procfile dump.rdb
        rm -rf proxy
        rm -f database_replication_strategy.md
        
        case "$2" in
            --ollama)
                echo "Cleaning up local Ollama installation..."
                rm -rf "$PROJECT_DIR/ollama"
                ;;
            --full)
                echo "Performing full clean including Ollama..."
                rm -rf "$PROJECT_DIR/ollama"
                ;;
            *)
                # Default clean: leaves ollama alone
                ;;
        esac
        echo "Cleanup complete."
        exit 0
        ;;
    
    default)
        # When run by itself, it still reads the environment.
        run_scaffolding "${USE_AI_AGENTS}"
        exit 0
        ;;
esac
