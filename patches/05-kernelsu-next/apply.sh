#!/usr/bin/env bash
# =============================================================================
# Patch Group 05: KernelSU-Next (Kprobes GKI 2.0 Integration, KMI-Safe)
# =============================================================================
set -euo pipefail

KERNEL_DIR="${1:?Usage: apply.sh <kernel_dir>}"
DYNAMIC_FRAG="${2:-${KERNEL_DIR}/.ayn_thor_dynamic.fragment}"

ENABLE_KSU_NEXT="${ENABLE_KSU_NEXT:-true}"
KSU_NEXT_BRANCH="${KSU_NEXT_BRANCH:-next}"

cd "$KERNEL_DIR"
touch "$DYNAMIC_FRAG"

if [ "$ENABLE_KSU_NEXT" = "true" ]; then
    echo "[05-kernelsu-next] Integrating KernelSU-Next (branch: ${KSU_NEXT_BRANCH})..."
    curl -fsSL "https://raw.githubusercontent.com/KernelSU-Next/KernelSU-Next/${KSU_NEXT_BRANCH}/kernel/setup.sh" | bash -s "$KSU_NEXT_BRANCH"

    if [ -d drivers/kernelsu ] || [ -L drivers/kernelsu ]; then
        {
            echo "CONFIG_KSU=y"
            echo "CONFIG_KPROBES=y"
            echo "CONFIG_KPROBE_EVENTS=y"
            echo "CONFIG_OVERLAY_FS=y"
        } >> "$DYNAMIC_FRAG"
        echo "[05-kernelsu-next] KernelSU-Next integrated cleanly into drivers/kernelsu."
    else
        echo "ERROR: KernelSU-Next setup.sh did not create drivers/kernelsu." >&2
        exit 1
    fi
else
    echo "# CONFIG_KSU is not set" >> "$DYNAMIC_FRAG"
    echo "[05-kernelsu-next] Skipping KernelSU-Next (ENABLE_KSU_NEXT=false)."
fi

echo "[05-kernelsu-next] Done."
