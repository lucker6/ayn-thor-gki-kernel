#!/usr/bin/env bash
# =============================================================================
# Patch Group 04: Networking (BBRv3 + CAKE), Power (RCU Lazy), Security (BBG)
# Integrates verified upstream patches from:
#   - WildKernels/kernel_patches (BBRv3 backport for android13-5.15-lts)
#   - vc-teahouse/Baseband-guard (brick protection LSM)
# =============================================================================
set -euo pipefail

KERNEL_DIR="${1:?Usage: apply.sh <kernel_dir>}"
DYNAMIC_FRAG="${2:-${KERNEL_DIR}/.ayn_thor_dynamic.fragment}"

ENABLE_BBRV3="${ENABLE_BBRV3:-true}"
ENABLE_BBG="${ENABLE_BBG:-true}"
ENABLE_RCU_LAZY="${ENABLE_RCU_LAZY:-true}"

cd "$KERNEL_DIR"
touch "$DYNAMIC_FRAG"

echo "[04-net-power-security] Configuring networking, power efficiency, and Baseband-Guard..."

# 1. Google BBRv3 backport for android13-5.15-lts (WildKernels/kernel_patches)
if [ "$ENABLE_BBRV3" = "true" ]; then
    echo "[04-net-power-security] Applying BBRv3 backport for android13-5.15-lts..."
    BBR_PATCH="$(mktemp)"
    curl -fsSL \
        "https://raw.githubusercontent.com/WildKernels/kernel_patches/main/common/bbrv3/0001-net-tcp-backport-BBRv3-to-android13-5.15-lts.patch" \
        -o "$BBR_PATCH"
    patch -p1 -F 3 --forward < "$BBR_PATCH"
    rm -f "$BBR_PATCH"
    echo "[04-net-power-security] BBRv3 patch applied cleanly."
fi

# 2. RCU Lazy (enable if supported by this android13-5.15-lts tag)
if [ "$ENABLE_RCU_LAZY" = "true" ]; then
    if grep -q 'config RCU_LAZY' kernel/rcu/Kconfig 2>/dev/null; then
        echo "CONFIG_RCU_LAZY=y" >> "$DYNAMIC_FRAG"
        echo "[04-net-power-security] Enabled CONFIG_RCU_LAZY=y."
    else
        echo "[04-net-power-security] Note: CONFIG_RCU_LAZY not present in this 5.15 LTS tree; skipping safely."
    fi
fi

# 3. Baseband-Guard (vc-teahouse/Baseband-guard) for partition brick protection
if [ "$ENABLE_BBG" = "true" ]; then
    echo "[04-net-power-security] Integrating vc-teahouse/Baseband-guard..."
    if ! command -v gawk >/dev/null 2>&1; then
        echo "ERROR: gawk is required by Baseband-guard setup.sh" >&2
        exit 1
    fi
    curl -fsSL "https://raw.githubusercontent.com/vc-teahouse/Baseband-guard/main/setup.sh" | bash
    if grep -q 'config BBG' security/Kconfig 2>/dev/null || [ -d security/baseband-guard ]; then
        echo "CONFIG_BBG=y" >> "$DYNAMIC_FRAG"
        echo 'CONFIG_LSM="landlock,lockdown,yama,loadpin,safesetid,integrity,selinux,smack,tomoyo,apparmor,bpf,baseband_guard"' >> "$DYNAMIC_FRAG"
        echo "[04-net-power-security] Baseband-Guard integrated (CONFIG_BBG=y + baseband_guard in CONFIG_LSM)."
    else
        echo "ERROR: Baseband-Guard setup.sh completed but security/baseband-guard was not detected." >&2
        exit 1
    fi
else
    echo "# CONFIG_BBG is not set" >> "$DYNAMIC_FRAG"
    echo "[04-net-power-security] Skipping Baseband-Guard (ENABLE_BBG=false)."
fi

echo "[04-net-power-security] Done."
