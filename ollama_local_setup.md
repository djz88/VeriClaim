# Local Ollama Setup: Important Considerations

This document outlines important considerations and potential issues when using the project-contained local Ollama setup. This setup is designed to be completely isolated within the project directory, which provides convenience but comes with trade-offs compared to a system-wide installation.

## 1. CPU-Only Mode (Performance)

**Issue:** The local setup is configured to run in **CPU-only mode**. It does not and will not attempt to use a GPU (NVIDIA or AMD).

**Reason:** The official Ollama installer performs significant system-wide modifications to enable GPU support, including installing drivers and modifying user groups. To adhere to the strict requirement of not changing anything outside the project directory, our local setup script intentionally skips all these steps.

**Impact:** The performance of language models will be significantly slower than with a GPU-accelerated setup. This is especially noticeable with larger models.

## 2. Background Process Management

**Issue:** The setup script starts the Ollama server as a background process (`ollama serve &`).

**How to check if it's running:**
You can check for the process using `pgrep`:
```bash
pgrep -f "factchecking_tool/ollama/ollama serve"
```
If this command returns a process ID (a number), the server is running.

**How to stop it manually:**
To stop the server, you can use `pkill`:
```bash
pkill -f "factchecking_tool/ollama/ollama serve"
```

## 3. Environment Variable for Manual Use

**Issue:** To interact with the local Ollama instance manually (e.g., to pull a new model), you must have the `OLLAMA_MODELS` environment variable set correctly.

**Reason:** This variable tells Ollama where to find the model files. The setup script sets this variable during its execution, but the setting is not permanent.

**How to set it for your current terminal session:**
```bash
export OLLAMA_MODELS=$(pwd)/factchecking_tool/ollama/models
```
You must run this command from the root of the project directory. After setting it, you can run commands like:
```bash
./factchecking_tool/ollama/ollama list
```

## 4. Hardcoded Network Port

**Issue:** The Ollama server runs on port `11434` by default.

**Reason:** This is the default port for Ollama. The application is configured to connect to the AI provider at this port.

**Impact:** If another application is already using this port, the Ollama server will fail to start. The setup script includes a basic check for this, but it's a potential point of conflict.

## Summary of Dependencies

The local Ollama setup requires the following common command-line tools to be present on your system:
- `curl`
- `tar`
- `lsof`
- `pgrep`
- `pkill`
- Standard shell utilities (`chmod`, `mkdir`, `rm`, etc.)
