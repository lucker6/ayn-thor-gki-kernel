#!/system/bin/sh
# =============================================================================
# AYN Thor Kernel Companion Tuner - Boot Service (service.sh)
# Target: AYN Thor (SM8550 / kalama) running Stock Android 13 + Custom GKI 5.15
# Policy: Thermally neutral defaults. Does NOT touch /vendor_dlkm or disable
#         thermal throttling. See gaming-profile.sh for optional aggressive mode.
# =============================================================================

MODDIR=${0%/*}
LOGFILE="/data/local/tmp/ayn-thor-tuner.log"

log_msg() {
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" >> "$LOGFILE"
}

write_if_exists() {
    local path="$1"
    local val="$2"
    if [ -w "$path" ]; then
        printf '%s' "$val" > "$path" 2>/dev/null && return 0
    fi
    return 1
}

# Wait for Android boot completion so vendor init scripts finish first
wait_for_boot() {
    local tries=0
    while [ "$(getprop sys.boot_completed)" != "1" ] && [ "$tries" -lt 60 ]; do
        sleep 2
        tries=$((tries + 1))
    done
    sleep 3
}

# 1. NTSync device permissions (in case ueventd resets permissions after post-fs-data)
tune_ntsync() {
    if [ -c /dev/ntsync ]; then
        chmod 0666 /dev/ntsync 2>/dev/null || true
        log_msg "NTSync: /dev/ntsync present (chmod 0666 applied)"
    else
        log_msg "NTSync: /dev/ntsync not present in running kernel"
    fi
}

# 2. UFS Block-Layer Tuning (sda..sdf): move off bfq -> ssg -> adios -> mq-deadline
tune_ufs_io() {
    local dev sched_file avail chosen q
    for dev in sda sdb sdc sdd sde sdf; do
        q="/sys/block/${dev}/queue"
        sched_file="${q}/scheduler"
        [ -d "$q" ] || continue

        if [ -r "$sched_file" ]; then
            avail="$(cat "$sched_file" 2>/dev/null || true)"
            chosen=""
            for candidate in ssg adios mq-deadline none; do
                case " $avail " in
                    *" $candidate "*|*" [$candidate] "*)
                        chosen="$candidate"
                        break
                        ;;
                esac
            done
            if [ -n "$chosen" ]; then
                write_if_exists "$sched_file" "$chosen" || true
            fi
        fi

        write_if_exists "${q}/iostats" "0" || true
        write_if_exists "${q}/add_random" "0" || true
        write_if_exists "${q}/rq_affinity" "2" || true
        write_if_exists "${q}/nomerges" "1" || true
        write_if_exists "${q}/read_ahead_kb" "512" || true
        write_if_exists "${q}/nr_requests" "128" || true
    done
    log_msg "UFS I/O: tuned sda-sdf (sda scheduler: $(cat /sys/block/sda/queue/scheduler 2>/dev/null || echo unknown))"
}

# 3. ZRAM & Virtual Memory Tuning (lz4kd -> lz4 fallback, zstd recompression, MGLRU, max_map_count)
tune_zram_and_vm() {
    local zram="/sys/block/zram0"
    local cur_alg avail_alg target_alg=""
    local disksize_bytes

    if [ -d "$zram" ]; then
        avail_alg="$(cat "${zram}/comp_algorithm" 2>/dev/null || true)"
        for candidate in lz4kd lz4; do
            case " $avail_alg " in
                *" $candidate "*|*" [$candidate] "*)
                    target_alg="$candidate"
                    break
                    ;;
            esac
        done

        cur_alg="$(printf '%s' "$avail_alg" | sed -n 's/.*\[\([^]]*\)\].*/\1/p')"
        if [ -n "$target_alg" ] && [ "$cur_alg" != "$target_alg" ]; then
            disksize_bytes="$(cat "${zram}/disksize" 2>/dev/null || echo 4294967296)"
            [ "$disksize_bytes" -gt 0 ] 2>/dev/null || disksize_bytes=4294967296

            swapoff /dev/block/zram0 2>/dev/null || true
            write_if_exists "${zram}/reset" "1" || true
            write_if_exists "${zram}/comp_algorithm" "$target_alg" || true

            # Configure zstd secondary recompression if multi-comp is supported
            if [ -w "${zram}/recomp_algorithm" ]; then
                write_if_exists "${zram}/recomp_algorithm" "algo=zstd priority=1" || true
            fi

            write_if_exists "${zram}/disksize" "$disksize_bytes" || true
            mkswap /dev/block/zram0 >/dev/null 2>&1 || true
            swapon /dev/block/zram0 -p 32758 >/dev/null 2>&1 || swapon /dev/block/zram0 >/dev/null 2>&1 || true
            log_msg "ZRAM: switched algorithm ${cur_alg:-unknown} -> ${target_alg} (size=${disksize_bytes})"
        else
            log_msg "ZRAM: keeping current algorithm (${cur_alg:-unknown})"
        fi
    fi

    # Enable MGLRU (0x0007: page table walks + non-leaf young + clear accessed)
    if write_if_exists /sys/kernel/mm/lru_gen/enabled "0x0007"; then
        log_msg "MGLRU: enabled (0x0007)"
    fi

    # Prevent Steam / Proton / FEX / Winlator VMA exhaustion crashes
    write_if_exists /proc/sys/vm/max_map_count "1048576" || true

    # Enforce THP strictly in madvise mode (never always)
    write_if_exists /sys/kernel/mm/transparent_hugepage/enabled "madvise" || true
    write_if_exists /sys/kernel/mm/transparent_hugepage/defrag "defer+madvise" || true

    # Balanced VM reclaim parameters for dual-screen + emulation
    write_if_exists /proc/sys/vm/swappiness "100" || true
    write_if_exists /proc/sys/vm/page-cluster "0" || true
    write_if_exists /proc/sys/vm/vfs_cache_pressure "80" || true
    log_msg "VM: max_map_count=$(cat /proc/sys/vm/max_map_count 2>/dev/null || echo unknown)"
}

# 4. Low-Latency Game Streaming Network Sysctl (Moonlight / Artemis / Chiaki)
tune_network() {
    local avail_cc
    avail_cc="$(cat /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null || true)"
    case " $avail_cc " in
        *" bbr "*)
            write_if_exists /proc/sys/net/ipv4/tcp_congestion_control "bbr" || true
            ;;
    esac

    # Prefer CAKE qdisc, fallback to fq_codel -> fq
    if ! write_if_exists /proc/sys/net/core/default_qdisc "cake"; then
        if ! write_if_exists /proc/sys/net/core/default_qdisc "fq_codel"; then
            write_if_exists /proc/sys/net/core/default_qdisc "fq" || true
        fi
    fi

    write_if_exists /proc/sys/net/ipv4/tcp_fastopen "3" || true
    write_if_exists /proc/sys/net/ipv4/tcp_low_latency "1" || true
    write_if_exists /proc/sys/net/ipv4/tcp_ecn "1" || true

    # Socket buffers tuned for high-bitrate 60/120fps Wi-Fi streaming
    write_if_exists /proc/sys/net/core/rmem_max "16777216" || true
    write_if_exists /proc/sys/net/core/wmem_max "16777216" || true
    write_if_exists /proc/sys/net/core/rmem_default "1048576" || true
    write_if_exists /proc/sys/net/core/wmem_default "1048576" || true
    write_if_exists /proc/sys/net/ipv4/tcp_rmem "4096 262144 16777216" || true
    write_if_exists /proc/sys/net/ipv4/tcp_wmem "4096 262144 16777216" || true

    log_msg "Network: cc=$(cat /proc/sys/net/ipv4/tcp_congestion_control 2>/dev/null), qdisc=$(cat /proc/sys/net/core/default_qdisc 2>/dev/null)"
}

# 5. Optional Gaming Profile (OFF by default to prevent thermal runaway)
maybe_apply_gaming_profile() {
    if [ -f "${MODDIR}/enable_gaming_profile" ] && [ -x "${MODDIR}/gaming-profile.sh" ]; then
        log_msg "Gaming Profile: flag detected, applying optional profile"
        sh "${MODDIR}/gaming-profile.sh" on >> "$LOGFILE" 2>&1 || true
    fi
}

: > "$LOGFILE"
log_msg "=== AYN Thor Kernel Companion Tuner starting ==="
wait_for_boot
tune_ntsync
tune_ufs_io
tune_zram_and_vm
tune_network
maybe_apply_gaming_profile
log_msg "=== AYN Thor Kernel Companion Tuner complete ==="
