#!/system/bin/sh
# =============================================================================
# AYN Thor Optional Gaming Profile (OFF by default!)
# Usage (as root via adb shell / Termux / Shortcut):
#   sh /data/adb/modules/ayn-thor-tuner/gaming-profile.sh on
#   sh /data/adb/modules/ayn-thor-tuner/gaming-profile.sh off
#   sh /data/adb/modules/ayn-thor-tuner/gaming-profile.sh status
#
# WARNING: Enabling aggressive GPU/WALT settings increases heat and battery
#          draw. Only use with adequate fan cooling during short/intensive
#          sessions; leave OFF for normal daily use.
# =============================================================================

set -u

MODE="${1:-status}"
KGSL="/sys/class/kgsl/kgsl-3d0"

write_if_exists() {
    local path="$1"
    local val="$2"
    if [ -w "$path" ]; then
        printf '%s' "$val" > "$path" 2>/dev/null || true
    fi
}

apply_on() {
    echo "Applying AYN Thor Gaming Profile (aggressive GPU/WALT responsiveness)..."
    # Reduce GPU nap latency (keep thermal throttling ENABLED for hardware safety!)
    write_if_exists "${KGSL}/force_no_nap" "1"
    write_if_exists "${KGSL}/bus_split" "0"
    write_if_exists "${KGSL}/idle_timer" "100"

    # Faster WALT frequency ramp-up on all CPU policies
    for p in 0 3 7; do
        write_if_exists "/sys/devices/system/cpu/cpufreq/policy${p}/walt/up_rate_limit_us" "0"
        write_if_exists "/sys/devices/system/cpu/cpufreq/policy${p}/walt/down_rate_limit_us" "2000"
    done

    # Disable power-efficient workqueues while gaming
    write_if_exists "/sys/module/workqueue/parameters/power_efficient" "N"
    echo "Gaming Profile: ON"
}

apply_off() {
    echo "Restoring AYN Thor thermally neutral defaults..."
    write_if_exists "${KGSL}/force_no_nap" "0"
    write_if_exists "${KGSL}/bus_split" "1"
    write_if_exists "${KGSL}/idle_timer" "64"

    for p in 0 3 7; do
        write_if_exists "/sys/devices/system/cpu/cpufreq/policy${p}/walt/up_rate_limit_us" "500"
        write_if_exists "/sys/devices/system/cpu/cpufreq/policy${p}/walt/down_rate_limit_us" "1000"
    done

    write_if_exists "/sys/module/workqueue/parameters/power_efficient" "Y"
    echo "Gaming Profile: OFF (thermally neutral)"
}

show_status() {
    echo "=== AYN Thor Gaming Profile Status ==="
    echo "KGSL force_no_nap   : $(cat "${KGSL}/force_no_nap" 2>/dev/null || echo N/A)"
    echo "KGSL throttling     : $(cat "${KGSL}/throttling" 2>/dev/null || echo N/A)"
    echo "WQ power_efficient  : $(cat /sys/module/workqueue/parameters/power_efficient 2>/dev/null || echo N/A)"
    for p in 0 3 7; do
        echo "policy${p} up_rate_us : $(cat "/sys/devices/system/cpu/cpufreq/policy${p}/walt/up_rate_limit_us" 2>/dev/null || echo N/A)"
    done
}

case "$MODE" in
    on)     apply_on ;;
    off)    apply_off ;;
    status) show_status ;;
    *)
        echo "Usage: $0 {on|off|status}" >&2
        exit 1
        ;;
esac
