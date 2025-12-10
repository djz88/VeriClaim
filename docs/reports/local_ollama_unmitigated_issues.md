# Local Ollama Installation: Unmitigated Issues and Limitations

This document outlines the limitations of the project-contained Ollama installation that cannot be fully mitigated without performing system-wide changes. Our setup prioritizes keeping the project self-contained, and this involves trade-offs.

## 1. GPU Acceleration Requires System-Wide Drivers

**The primary unmitigated issue is the lack of GPU support.**

-   **What we do:** Our setup script downloads and extracts the `ollama` binary along with the CUDA and Vulkan libraries provided in the official `.tgz` archive. We use the `LD_LIBRARY_PATH` environment variable to make the `ollama` binary aware of these libraries.

-   **What we CANNOT do:** We cannot install the kernel-level NVIDIA or AMD drivers that are required for the application to communicate with the GPU hardware. This would involve:
    -   Using system package managers (`apt`, `yum`, etc.) to install packages like `cuda-drivers` or `rocm-dkms`.
    -   Installing kernel headers (`linux-headers-...`).
    -   Modifying system configuration files (e.g., in `/etc/modprobe.d/`).
    -   Creating new user groups (`video`, `render`) and managing user permissions.

-   **Impact:** Attempting to do this would violate the core principle of a self-contained project. As a result, the local Ollama instance will **always run in CPU mode**, even if a powerful GPU is available on the system. Performance will be significantly impacted.

-   **Solution:** If GPU performance is required, you must install Ollama and the appropriate GPU drivers system-wide using the official `curl -fsSL https://ollama.com/install.sh | sh` script and then configure this project's `.env` file to not use the local Ollama instance.

## 2. Kernel and System Library Compatibility

**Issue:** The `ollama` binary is dynamically linked not only to the libraries we provide, but also to fundamental system libraries (like `glibc`).

-   **What we do:** We rely on the host system having a compatible set of base system libraries.

-   **What we CANNOT do:** We cannot ship our own versions of core system libraries like `glibc`.

-   **Impact:** While unlikely on most modern Linux distributions, it is possible that the provided `ollama` binary could be incompatible with the host system's libraries if the system is very old or uses a non-standard configuration. This could lead to runtime errors.

-   **Solution:** This is an inherent limitation of distributing pre-compiled binaries. The only solution would be to compile Ollama from source on the target machine, which is outside the scope of this setup script.

## Summary

The project-local Ollama installation guarantees a working, CPU-based instance of Ollama without modifying the host system. The primary trade-off for this isolation is the **complete lack of GPU support**. If GPU acceleration is a requirement, a system-wide installation of Ollama is necessary.
