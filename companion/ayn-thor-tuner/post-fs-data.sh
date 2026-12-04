#!/system/bin/sh
# AYN Thor Kernel Companion - Early Boot (post-fs-data)
# Ensures /dev/ntsync is accessible to non-root emulator apps (Winlator / DroidDeck / Wine).

MODDIR=${0%/*}

if [ -c /dev/ntsync ]; then
    chmod 0666 /dev/ntsync 2>/dev/null || true
fi
