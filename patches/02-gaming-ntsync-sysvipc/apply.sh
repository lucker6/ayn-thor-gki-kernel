#!/usr/bin/env bash
# =============================================================================
# Patch Group 02: Gaming & Emulation (Upstream Battle-Tested Patches)
#   - NTSync (/dev/ntsync): WildKernels/kernel_patches (android13-5.15 compat + base)
#   - KMI-safe SYSVIPC: ravindu644/Droidspaces-OSS (ANDROID_KABI_USE slots 6/7/8)
#   - GKI 5.15 ptrace fix: WildKernels/kernel_patches (gki_ptrace.patch)
#   - 1000 Hz USB HID polling default (usbhid.jspoll=1)
# =============================================================================
set -euo pipefail

KERNEL_DIR="${1:?Usage: apply.sh <kernel_dir>}"

ENABLE_NTSYNC="${ENABLE_NTSYNC:-true}"
ENABLE_SYSVIPC="${ENABLE_SYSVIPC:-true}"
ENABLE_USBHID_1000HZ="${ENABLE_USBHID_1000HZ:-true}"
ENABLE_GKI_PTRACE="${ENABLE_GKI_PTRACE:-true}"

cd "$KERNEL_DIR"

# 1. NTSync (/dev/ntsync) via WildKernels/kernel_patches (android13-5.15)
if [ "$ENABLE_NTSYNC" = "true" ]; then
    echo "[02-gaming] Applying WildKernels NTSync patches for android13-5.15..."
    NTSYNC_BASE_URL="https://raw.githubusercontent.com/WildKernels/kernel_patches/main/common/ntsync"
    for p in ntsync_compat_android13-5.15.patch ntsync_base.patch; do
        TMP_P="$(mktemp)"
        curl -fsSL "${NTSYNC_BASE_URL}/${p}" -o "$TMP_P"
        echo "  -> Applying ${p}"
        patch -p1 -F 3 --forward < "$TMP_P"
        rm -f "$TMP_P"
    done
    echo "[02-gaming] WildKernels NTSync patches applied cleanly."
else
    echo "[02-gaming] Skipping NTSync (ENABLE_NTSYNC=false)."
fi

# 2. KMI-safe CONFIG_SYSVIPC via ravindu644/Droidspaces-OSS (ANDROID_KABI_RESERVE 6/7/8)
if [ "$ENABLE_SYSVIPC" = "true" ]; then
    echo "[02-gaming] Applying Droidspaces-OSS KMI-safe SYSVIPC kABI patch (android13-5.15)..."
    SYSV_PATCH="$(mktemp)"
    curl -fsSL \
        "https://raw.githubusercontent.com/ravindu644/Droidspaces-OSS/main/Documentation/resources/kernel-patches/GKI/below-kernel-6.12/001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch" \
        -o "$SYSV_PATCH"
    patch -p1 -F 3 --forward < "$SYSV_PATCH"
    rm -f "$SYSV_PATCH"
    echo "[02-gaming] Droidspaces-OSS SYSVIPC kABI patch applied cleanly."
else
    echo "[02-gaming] Skipping SYSVIPC kABI patch (ENABLE_SYSVIPC=false)."
fi

# 3. Default usbhid.jspoll=1 for 1000 Hz wired USB controllers (still runtime-overridable)
if [ "$ENABLE_USBHID_1000HZ" = "true" ]; then
    HID_CORE="drivers/hid/usbhid/hid-core.c"
    if [ -f "$HID_CORE" ]; then
        if grep -q 'static unsigned int hid_jspoll_interval;' "$HID_CORE"; then
            sed -i 's/static unsigned int hid_jspoll_interval;/static unsigned int hid_jspoll_interval = 1;/' "$HID_CORE"
            echo "[02-gaming] Set default usbhid.jspoll=1 in ${HID_CORE}."
        else
            echo "[02-gaming] Note: hid_jspoll_interval pattern not found in ${HID_CORE} (still configurable via cmdline)."
        fi
    fi
fi

# 4. GKI 5.15 ptrace compatibility fix (WildKernels/kernel_patches - helps Wine/FEX/Winlator)
if [ "$ENABLE_GKI_PTRACE" = "true" ]; then
    echo "[02-gaming] Applying GKI 5.15 ptrace fix (WildKernels/kernel_patches)..."
    PTRACE_PATCH="$(mktemp)"
    curl -fsSL "https://raw.githubusercontent.com/WildKernels/kernel_patches/main/gki_ptrace.patch" -o "$PTRACE_PATCH"
    patch -p1 -F 3 --forward < "$PTRACE_PATCH"
    rm -f "$PTRACE_PATCH"
    echo "[02-gaming] GKI ptrace fix applied."
fi

echo "[02-gaming] Done."
