#!/usr/bin/env bash
# =============================================================================
# Patch Group 02: Gaming & Emulation (NTSync, KMI-safe SYSVIPC, usbhid.jspoll)
# =============================================================================
set -euo pipefail

KERNEL_DIR="${1:?Usage: apply.sh <kernel_dir>}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

ENABLE_NTSYNC="${ENABLE_NTSYNC:-true}"
ENABLE_SYSVIPC="${ENABLE_SYSVIPC:-true}"
ENABLE_USBHID_1000HZ="${ENABLE_USBHID_1000HZ:-true}"
ENABLE_GKI_PTRACE="${ENABLE_GKI_PTRACE:-true}"

cd "$KERNEL_DIR"

# 1. NTSync (/dev/ntsync) backport
if [ "$ENABLE_NTSYNC" = "true" ]; then
    echo "[02-gaming] Installing /dev/ntsync driver (Linux 5.15 CFI-safe backport)..."
    install -m 0644 "${SCRIPT_DIR}/ntsync.h" include/uapi/linux/ntsync.h
    install -m 0644 "${SCRIPT_DIR}/ntsync.c" drivers/misc/ntsync.c

    if ! grep -q 'config NTSYNC' drivers/misc/Kconfig; then
        python3 - << 'PYEOF'
from pathlib import Path
p = Path("drivers/misc/Kconfig")
text = p.read_text(encoding="utf-8")
entry = """
config NTSYNC
\ttristate "NT synchronization primitive emulation"
\thelp
\t  This module provides kernel support for emulation of Windows NT
\t  synchronization primitives via /dev/ntsync (used by Wine, Proton,
\t  FEX, Winlator, and DroidDeck).

"""
idx = text.rfind("endmenu")
if idx == -1:
    raise SystemExit("ERROR: could not find endmenu in drivers/misc/Kconfig")
p.write_text(text[:idx] + entry + text[idx:], encoding="utf-8")
PYEOF
    fi

    if ! grep -q 'CONFIG_NTSYNC' drivers/misc/Makefile; then
        echo 'obj-$(CONFIG_NTSYNC)		+= ntsync.o' >> drivers/misc/Makefile
    fi
    echo "[02-gaming] NTSync wired into drivers/misc/{Kconfig,Makefile}."
else
    echo "[02-gaming] Skipping NTSync (ENABLE_NTSYNC=false)."
fi

# 2. KMI-safe CONFIG_SYSVIPC (relocates sysvsem/sysvshm behind #ifndef __GENKSYMS__)
if [ "$ENABLE_SYSVIPC" = "true" ]; then
    echo "[02-gaming] Applying KMI-safe CONFIG_SYSVIPC guard to include/linux/sched.h..."
    python3 "${SCRIPT_DIR}/patch_sysvipc_kmi.py" "$KERNEL_DIR"
else
    echo "[02-gaming] Skipping SYSVIPC KMI patch (ENABLE_SYSVIPC=false)."
fi

# 3. Default usbhid.jspoll=1 for 1000 Hz wired USB controllers (still runtime-overridable)
if [ "$ENABLE_USBHID_1000HZ" = "true" ]; then
    HID_CORE="drivers/hid/usbhid/hid-core.c"
    if [ -f "$HID_CORE" ]; then
        if grep -q 'static unsigned int hid_jspoll_interval;' "$HID_CORE"; then
            sed -i 's/static unsigned int hid_jspoll_interval;/static unsigned int hid_jspoll_interval = 1;/' "$HID_CORE"
            echo "[02-gaming] Set default usbhid.jspoll=1 in ${HID_CORE}."
        else
            echo "[02-gaming] Note: hid_jspoll_interval declaration pattern not found in ${HID_CORE} (still configurable via cmdline usbhid.jspoll=1)."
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
