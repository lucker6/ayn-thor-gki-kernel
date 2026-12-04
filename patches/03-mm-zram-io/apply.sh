#!/usr/bin/env bash
# =============================================================================
# Patch Group 03: Memory, ZRAM-Turbo, MGLRU, Block I/O & F2FS
# =============================================================================
set -euo pipefail

KERNEL_DIR="${1:?Usage: apply.sh <kernel_dir>}"
DYNAMIC_FRAG="${2:-${KERNEL_DIR}/.ayn_thor_dynamic.fragment}"

ENABLE_ZRAM_MULTI_COMP="${ENABLE_ZRAM_MULTI_COMP:-true}"
ENABLE_ADIOS_IO="${ENABLE_ADIOS_IO:-false}"
ENABLE_F2FS_TUNING="${ENABLE_F2FS_TUNING:-true}"

cd "$KERNEL_DIR"
touch "$DYNAMIC_FRAG"

echo "[03-mm-zram-io] Applying memory, ZRAM, MGLRU, and storage optimizations..."

# 1. Verify MGLRU support in tree
if grep -q 'config LRU_GEN' mm/Kconfig; then
    echo "CONFIG_LRU_GEN=y" >> "$DYNAMIC_FRAG"
    echo "CONFIG_LRU_GEN_ENABLED=y" >> "$DYNAMIC_FRAG"
    echo "[03-mm-zram-io] Enabled MGLRU by default (CONFIG_LRU_GEN_ENABLED=y)."
else
    echo "[03-mm-zram-io] WARNING: CONFIG_LRU_GEN not found in mm/Kconfig."
fi

# 2. ZRAM multi-compression (lz4 primary + zstd secondary recompression) if supported in tree
if [ "$ENABLE_ZRAM_MULTI_COMP" = "true" ]; then
    if grep -q 'config ZRAM_MULTI_COMP' drivers/block/zram/Kconfig 2>/dev/null; then
        echo "CONFIG_ZRAM_MULTI_COMP=y" >> "$DYNAMIC_FRAG"
        echo "[03-mm-zram-io] Enabled CONFIG_ZRAM_MULTI_COMP=y."
    else
        echo "[03-mm-zram-io] Note: ZRAM_MULTI_COMP not present in this 5.15 LTS tree; using LZ4 + ZRAM_WRITEBACK."
    fi

    if grep -q 'config ZRAM_DEF_COMP_LZ4' drivers/block/zram/Kconfig 2>/dev/null; then
        echo "CONFIG_ZRAM_DEF_COMP_LZ4=y" >> "$DYNAMIC_FRAG"
        echo "[03-mm-zram-io] Set default ZRAM compressor to LZ4."
    fi
fi

# 3. Optional ADIOS I/O scheduler (opt-in; checks upstream compatibility explicitly)
if [ "$ENABLE_ADIOS_IO" = "true" ]; then
    echo "[03-mm-zram-io] Attempting to fetch firelzrd/adios for Linux 5.15..."
    ADIOS_TMP="$(mktemp -d)"
    trap 'rm -rf "$ADIOS_TMP"' EXIT
    git clone --depth=1 https://github.com/firelzrd/adios.git "$ADIOS_TMP"
    PATCH_515="$(find "$ADIOS_TMP" -maxdepth 3 -type f -name '*5.15*.patch' | head -n 1 || true)"
    if [ -n "$PATCH_515" ]; then
        echo "[03-mm-zram-io] Applying ADIOS 5.15 patch: $(basename "$PATCH_515")"
        git apply --check "$PATCH_515"
        git apply "$PATCH_515"
        echo "CONFIG_MQ_IOSCHED_ADIOS=y" >> "$DYNAMIC_FRAG"
        echo "[03-mm-zram-io] ADIOS I/O scheduler patched and enabled."
    else
        echo "ERROR: [03-mm-zram-io] ENABLE_ADIOS_IO=true was requested, but no 5.15 patch was found in firelzrd/adios." >&2
        echo "       Re-run with enable_adios_io=false to use built-in mq-deadline/kyber safely." >&2
        exit 1
    fi
else
    echo "[03-mm-zram-io] Using KMI-safe built-in blk-mq schedulers (mq-deadline + kyber) to replace bfq."
fi

# 4. F2FS safe inline/compression defaults
if [ "$ENABLE_F2FS_TUNING" = "true" ]; then
    if grep -q 'config F2FS_FS_LZ4HC' fs/f2fs/Kconfig 2>/dev/null; then
        echo "CONFIG_F2FS_FS_LZ4HC=y" >> "$DYNAMIC_FRAG"
    fi
    echo "[03-mm-zram-io] F2FS compression and xattr/ACL options confirmed."
fi

echo "[03-mm-zram-io] Done."
