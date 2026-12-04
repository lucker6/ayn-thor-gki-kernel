#!/usr/bin/env bash
# =============================================================================
# Master Patch Orchestrator for AYN Thor GKI 5.15 (android13-8)
# Runs modular patch groups 01..05 in deterministic order with strict error handling.
# =============================================================================
set -euo pipefail

KERNEL_DIR="${1:?Usage: apply_patches.sh <kernel_dir>}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DYNAMIC_FRAG="${KERNEL_DIR}/.ayn_thor_dynamic.fragment"

: > "$DYNAMIC_FRAG"

echo "================================================================="
echo " AYN Thor GKI 5.15 Patch Pipeline"
echo " Kernel dir : ${KERNEL_DIR}"
echo " Repo root  : ${REPO_ROOT}"
echo "================================================================="

run_group() {
    local group="$1"
    local script="${REPO_ROOT}/patches/${group}/apply.sh"
    if [ ! -f "$script" ]; then
        echo "ERROR: Missing patch group script: ${script}" >&2
        exit 1
    fi
    echo ""
    echo ">>> Running patch group: ${group}"
    bash "$script" "$KERNEL_DIR" "$DYNAMIC_FRAG"
}

run_group "01-lts-toolchain"
run_group "02-gaming-ntsync-sysvipc"
run_group "03-mm-zram-io"
run_group "04-net-power-security"
run_group "05-kernelsu-next"

echo ""
echo "================================================================="
echo " All patch groups applied successfully."
echo " Dynamic Kconfig fragment (${DYNAMIC_FRAG}):"
cat "$DYNAMIC_FRAG"
echo "================================================================="
