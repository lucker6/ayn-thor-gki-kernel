#!/usr/bin/env bash
# =============================================================================
# Patch Group 01: LTS Toolchain, KMI Preservation & Safe ARM64 Tuning
# =============================================================================
set -euo pipefail

KERNEL_DIR="${1:?Usage: apply.sh <kernel_dir>}"
cd "$KERNEL_DIR"

echo "[01-lts-toolchain] Applying KMI preservation and safe ARM64 tuning..."

# 1. Prevent -dirty and trailing '+' suffix in UTS_RELEASE so KMI string stays clean (5.15.xxx-android13-8)
if [ -f scripts/setlocalversion ]; then
    sed -i 's/echo "-dirty"/# suppressed -dirty for KMI cleanliness/' scripts/setlocalversion
    sed -i 's/echo "+"/# suppressed trailing + for KMI cleanliness/' scripts/setlocalversion
    echo "[01-lts-toolchain] Patched scripts/setlocalversion to suppress -dirty and + suffixes."
fi

# 2. Enforce KMI_GENERATION=8 if build.config.common exists
if [ -f build.config.common ]; then
    if grep -q '^KMI_GENERATION=' build.config.common; then
        sed -i 's/^KMI_GENERATION=.*/KMI_GENERATION=8/' build.config.common
        echo "[01-lts-toolchain] Verified KMI_GENERATION=8 in build.config.common."
    fi
fi

# 3. Add safe -mtune=cortex-x3 tuning for SM8550 (Snapdragon 8 Gen 2) without altering ABI
if [ -f arch/arm64/Makefile ]; then
    if ! grep -q -- '-mtune=cortex-x3' arch/arm64/Makefile; then
        cat << 'EOF' >> arch/arm64/Makefile

# AYN Thor (SM8550 / kalama) safe microarchitecture tuning
KBUILD_CFLAGS += $(call cc-option,-mtune=cortex-x3)
EOF
        echo "[01-lts-toolchain] Appended safe -mtune=cortex-x3 to arch/arm64/Makefile."
    else
        echo "[01-lts-toolchain] -mtune=cortex-x3 already present in arch/arm64/Makefile."
    fi
fi

echo "[01-lts-toolchain] Done."
