#!/usr/bin/env bash
# =============================================================================
# Strict KMI & .config Verification Gate for AYN Thor (android13-8)
# Fails the CI build immediately if any KMI invariant or required feature
# was silently dropped or misconfigured during olddefconfig / compilation.
# =============================================================================
set -euo pipefail

OUT_DIR="${1:?Usage: verify_kmi_and_config.sh <kernel_out_dir>}"
CONFIG_FILE="${OUT_DIR}/.config"
UTS_FILE="${OUT_DIR}/include/generated/utsrelease.h"

ENABLE_NTSYNC="${ENABLE_NTSYNC:-true}"
ENABLE_SYSVIPC="${ENABLE_SYSVIPC:-true}"
ENABLE_BBG="${ENABLE_BBG:-true}"
ENABLE_KSU_NEXT="${ENABLE_KSU_NEXT:-true}"

FAIL=0

check_eq() {
    local key="$1"
    local expected="$2"
    if grep -qx "${key}=${expected}" "$CONFIG_FILE"; then
        echo "  [PASS] ${key}=${expected}"
    else
        local actual
        actual="$(grep -E "^(# )?${key}[ =]" "$CONFIG_FILE" || echo "<unset>")"
        echo "  [FAIL] Expected ${key}=${expected}, got: ${actual}" >&2
        FAIL=1
    fi
}

check_not_set() {
    local key="$1"
    if grep -qx "# ${key} is not set" "$CONFIG_FILE" || ! grep -q "^${key}=" "$CONFIG_FILE"; then
        echo "  [PASS] ${key} is NOT set"
    else
        echo "  [FAIL] Forbidden option is enabled: $(grep "^${key}=" "$CONFIG_FILE")" >&2
        FAIL=1
    fi
}

echo "================================================================="
echo " AYN Thor KMI & Config Verification Gate"
echo "================================================================="

if [ ! -f "$CONFIG_FILE" ]; then
    echo "ERROR: ${CONFIG_FILE} does not exist!" >&2
    exit 1
fi

echo "--- 1. Checking UTS_RELEASE (KMI Generation android13-8) ---"
if [ -f "$UTS_FILE" ]; then
    UTS_RELEASE="$(sed -n 's/^#define UTS_RELEASE "\(.*\)"/\1/p' "$UTS_FILE")"
    echo "  UTS_RELEASE = ${UTS_RELEASE}"
    if [[ "$UTS_RELEASE" =~ ^5\.15\.[0-9]+-android13-8 ]]; then
        echo "  [PASS] UTS_RELEASE matches 5.15.*-android13-8"
    else
        echo "  [FAIL] UTS_RELEASE '${UTS_RELEASE}' does NOT match ^5.15.[0-9]+-android13-8" >&2
        FAIL=1
    fi
    if [[ "$UTS_RELEASE" == *"-dirty"* ]]; then
        echo "  [FAIL] UTS_RELEASE contains -dirty suffix!" >&2
        FAIL=1
    fi
else
    echo "  [WARN] ${UTS_FILE} not generated yet (pre-build check mode)."
fi

echo "--- 2. Checking Non-Negotiable KMI Invariants ---"
check_eq "CONFIG_CFI_CLANG" "y"
check_eq "CONFIG_SHADOW_CALL_STACK" "y"
check_eq "CONFIG_HZ" "250"
check_eq "CONFIG_LTO_CLANG_THIN" "y"
check_not_set "CONFIG_HZ_1000"
check_not_set "CONFIG_MODULE_SIG_FORCE"
check_not_set "CONFIG_DEVTMPFS_MOUNT"
check_not_set "CONFIG_TRANSPARENT_HUGEPAGE_ALWAYS"

echo "--- 3. Checking Core Gaming, Memory & Streaming Features ---"
check_eq "CONFIG_TRANSPARENT_HUGEPAGE" "y"
check_eq "CONFIG_TRANSPARENT_HUGEPAGE_MADVISE" "y"
check_eq "CONFIG_LRU_GEN" "y"
check_eq "CONFIG_LRU_GEN_ENABLED" "y"
check_eq "CONFIG_TCP_CONG_BBR" "y"
check_eq "CONFIG_NET_SCH_CAKE" "y"
check_eq "CONFIG_NET_SCH_FQ_CODEL" "y"
check_eq "CONFIG_ARM64_LSE_ATOMICS" "y"

if [ "$ENABLE_NTSYNC" = "true" ]; then
    check_eq "CONFIG_NTSYNC" "y"
fi

if [ "$ENABLE_SYSVIPC" = "true" ]; then
    check_eq "CONFIG_SYSVIPC" "y"
    check_eq "CONFIG_IPC_NS" "y"
    check_eq "CONFIG_PID_NS" "y"
fi

if [ "$ENABLE_BBG" = "true" ]; then
    check_eq "CONFIG_BBG" "y"
fi

if [ "$ENABLE_KSU_NEXT" = "true" ]; then
    check_eq "CONFIG_KSU" "y"
    check_eq "CONFIG_KPROBES" "y"
fi

echo "================================================================="
if [ "$FAIL" -ne 0 ]; then
    echo " VERIFICATION FAILED! Refusing to package/publish unsafe kernel." >&2
    exit 1
fi
echo " ALL KMI & CONFIG CHECKS PASSED."
echo "================================================================="
