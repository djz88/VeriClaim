#!/bin/bash
set -e

# Load environment variables from .env file
if [ -f .env ]; then
  set -a # automatically export all variables
  source .env
  set +a # stop automatically exporting
fi

# This script only handles the installation of a local, project-contained Ollama instance.
# It only runs if USE_AI_AGENTS is true and AI_PROVIDER is ollama.
if [ "${USE_AI_AGENTS,,}" = "true" ] && [ "$AI_PROVIDER" = "ollama" ]; then
    echo "--- Phase 6: Installing local Ollama ---"
    
    OLLAMA_DIR="ollama" # Installs at the project root
    OLLAMA_BIN="$OLLAMA_DIR/bin/ollama"
    
    mkdir -p "$OLLAMA_DIR"

    # Check if Ollama is already installed
    if [ ! -f "$OLLAMA_BIN" ]; then
        echo "Ollama not found in project. Downloading..."
        # The tgz archive contains bin/ and lib/ directories
        curl -fsSL https://ollama.com/download/ollama-linux-amd64.tgz -o ollama.tgz
        tar -zxvf ollama.tgz -C "$OLLAMA_DIR"
        rm ollama.tgz
        chmod +x "$OLLAMA_BIN"
        echo "Ollama installed successfully."
    else
        echo "Ollama is already installed in the project directory."
    fi
    
    echo "--- Phase 6: Local Ollama installation complete ---"
else
    echo "--- Phase 6: Skipping local Ollama installation (not enabled) ---"
fi
