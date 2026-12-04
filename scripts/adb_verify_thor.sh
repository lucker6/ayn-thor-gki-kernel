#!/usr/bin/env bash
# =============================================================================
# Post-Flash ADB Verification Script for AYN Thor (SM8550 / Stock Android 13)
# Run on your PC while the AYN Thor is connected via USB with ADB debugging on.
# =============================================================================
set -euo pipefail

if ! command -v adb >/dev/null 2>&1; then
    echo "ERROR: adb not found in PATH. Install android-tools / platform-tools." >&2
    exit 1
fi

echo "=== Connecting to AYN Thor via ADB ==="
adb wait-for-device

adb shell '
echo "-----------------------------------------------------------------"
echo " 1. Kernel & KMI Identity"
echo "-----------------------------------------------------------------"
echo "uname -r         : $(uname -r)"
echo "uname -v         : $(uname -v)"
echo "Active slot      : $(getprop ro.boot.slot_suffix)"
echo "Device / Board   : $(getprop ro.product.device) / $(getprop ro.board.platform)"

echo ""
echo "-----------------------------------------------------------------"
echo " 2. Stock vendor_dlkm Module Health (KMI Check)"
echo "-----------------------------------------------------------------"
MOD_COUNT=$(lsmod | tail -n +2 | wc -l)
echo "Loaded modules   : ${MOD_COUNT}"
for m in msm_kgsl sched_walt cnss2 qca_cld3_kiwi_v2 rfkill; do
    if lsmod | grep -q "^${m} "; then
        echo "  [OK] ${m} loaded"
    else
        echo "  [CHECK] ${m} not matched by exact name (check lsmod manually)"
    fi
done
echo "Prime cpuinfo_max: $(cat /sys/devices/system/cpu/cpufreq/policy7/cpuinfo_max_freq 2>/dev/null || echo N/A) kHz"
echo "Prime scaling_max: $(cat /sys/devices/system/cpu/cpufreq/policy7/scaling_max_freq 2>/dev/null || echo N/A) kHz"

echo ""
echo "-----------------------------------------------------------------"
echo " 3. Gaming & Emulation (/dev/ntsync, THP, max_map_count)"
echo "-----------------------------------------------------------------"
if [ -c /dev/ntsync ]; then
    echo "  [OK] /dev/ntsync present: $(ls -l /dev/ntsync)"
else
    echo "  [FAIL] /dev/ntsync MISSING!"
fi
echo "THP mode         : $(cat /sys/kernel/mm/transparent_hugepage/enabled 2>/dev/null || echo N/A)"
echo "vm.max_map_count : $(cat /proc/sys/vm/max_map_count 2>/dev/null || echo N/A)"

echo ""
echo "-----------------------------------------------------------------"
echo " 4. Memory, ZRAM & MGLRU"
echo "-----------------------------------------------------------------"
echo "MGLRU enabled    : $(cat /sys/kernel/mm/lru_gen/enabled 2>/dev/null || echo N/A)"
echo "ZRAM algorithm   : $(cat /sys/block/zram0/comp_algorithm 2>/dev/null || echo N/A)"
echo "ZRAM disksize    : $(cat /sys/block/zram0/disksize 2>/dev/null || echo N/A)"

echo ""
echo "-----------------------------------------------------------------"
echo " 5. UFS Storage I/O Scheduler (sda)"
echo "-----------------------------------------------------------------"
echo "sda scheduler    : $(cat /sys/block/sda/queue/scheduler 2>/dev/null || echo N/A)"
echo "sda read_ahead   : $(cat /sys/block/sda/queue/read_ahead_kb 2>/dev/null || echo N/A)"

echo ""
echo "-----------------------------------------------------------------"
echo " 6. Low-Latency Game Streaming Network"
echo "-----------------------------------------------------------------"
echo "TCP cong control : $(cat /proc/sys/net/ipv4/tcp_congestion_control 2>/dev/null || echo N/A)"
echo "Available CC     : $(cat /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null || echo N/A)"
echo "Default qdisc    : $(cat /proc/sys/net/core/default_qdisc 2>/dev/null || echo N/A)"
echo "TCP fastopen     : $(cat /proc/sys/net/ipv4/tcp_fastopen 2>/dev/null || echo N/A)"
echo "-----------------------------------------------------------------"
'
