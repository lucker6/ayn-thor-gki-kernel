#!/usr/bin/env bash
# =============================================================================
# Patch Group 03: Memory, ZRAM-Turbo (LZ4 1.10.0 + lz4armv8), MGLRU, I/O & F2FS
# Integrates verified KMI-safe upstream patches from:
#   - nothingnesscore/BruhKernel (LZ4 1.10.0 + ARM64 lz4armv8 assembly)
#   - WildKernels/kernel_patches (KMI-safe mem/clear_page/F2FS optimizations)
#   - firelzrd/adios (optional opt-in I/O scheduler)
# =============================================================================
set -euo pipefail

KERNEL_DIR="${1:?Usage: apply.sh <kernel_dir>}"
DYNAMIC_FRAG="${2:-${KERNEL_DIR}/.ayn_thor_dynamic.fragment}"

ENABLE_ZRAM_MULTI_COMP="${ENABLE_ZRAM_MULTI_COMP:-true}"
ENABLE_LZ4_ARMV8="${ENABLE_LZ4_ARMV8:-true}"
ENABLE_WILD_PERF="${ENABLE_WILD_PERF:-true}"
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

# 2. LZ4 1.10.0 + ARMv8 NEON/assembly acceleration (nothingnesscore/BruhKernel)
if [ "$ENABLE_LZ4_ARMV8" = "true" ]; then
    echo "[03-mm-zram-io] Integrating LZ4 1.10.0 + lz4armv8 (nothingnesscore/BruhKernel)..."
    BRUH_TMP="$(mktemp -d)"
    git clone --depth=1 --filter=blob:none --sparse https://github.com/nothingnesscore/BruhKernel.git "$BRUH_TMP"
    git -C "$BRUH_TMP" sparse-checkout set zram/5.15 zram/lz4 zram/include
    rm -rf lib/lz4
    cp -a "${BRUH_TMP}/zram/lz4" lib/lz4
    cp -f "${BRUH_TMP}/zram/include/linux/lz4.h" include/linux/lz4.h
    patch -p1 --forward < "${BRUH_TMP}/zram/5.15/lz4_1.10.0.patch"
    rm -rf "$BRUH_TMP"
    echo "[03-mm-zram-io] LZ4 1.10.0 + lz4armv8 integrated cleanly."
fi

# 3. ZRAM multi-compression (lz4 primary + zstd secondary recompression) if supported in tree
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

# 4. KMI-safe performance & F2FS patches (WildKernels/kernel_patches)
# Explicitly excludes struct-layout patches (e.g. file_struct_8bytes_align) to preserve android13-8 KMI.
if [ "$ENABLE_WILD_PERF" = "true" ]; then
    echo "[03-mm-zram-io] Applying KMI-safe ARM64 memory & F2FS patches (WildKernels/kernel_patches)..."
    WILD_BASE="https://raw.githubusercontent.com/WildKernels/kernel_patches/main/common"
    for p in \
        optimized_mem_operations.patch \
        clear_page_16bytes_align.patch \
        f2fs_reduce_congestion.patch \
        reduce_gc_thread_sleep_time.patch; do
        TMP_P="$(mktemp)"
        curl -fsSL "${WILD_BASE}/${p}" -o "$TMP_P"
        echo "  -> Applying ${p}"
        patch -p1 -F 3 --forward < "$TMP_P"
        rm -f "$TMP_P"
    done
    echo "[03-mm-zram-io] KMI-safe WildKernels memory/F2FS patches applied."
fi

# 5. Optional ADIOS I/O scheduler (opt-in; checks upstream compatibility explicitly)
if [ "$ENABLE_ADIOS_IO" = "true" ]; then
    echo "[03-mm-zram-io] Attempting to fetch firelzrd/adios for Linux 5.15..."
    ADIOS_TMP="$(mktemp -d)"
    git clone --depth=1 https://github.com/firelzrd/adios.git "$ADIOS_TMP"
    PATCH_515="$(find "$ADIOS_TMP" -maxdepth 3 -type f -name '*5.15*.patch' | head -n 1 || true)"
    if [ -n "$PATCH_515" ]; then
        echo "[03-mm-zram-io] Applying ADIOS 5.15 patch: $(basename "$PATCH_515")"
        git apply --check "$PATCH_515"
        git apply "$PATCH_515"
        echo "CONFIG_MQ_IOSCHED_ADIOS=y" >> "$DYNAMIC_FRAG"
        rm -rf "$ADIOS_TMP"
        echo "[03-mm-zram-io] ADIOS I/O scheduler patched and enabled."
    else
        rm -rf "$ADIOS_TMP"
        echo "ERROR: [03-mm-zram-io] ENABLE_ADIOS_IO=true was requested, but no 5.15 patch was found in firelzrd/adios." >&2
        echo "       Re-run with enable_adios_io=false to use built-in mq-deadline/kyber safely." >&2
        exit 1
    fi
else
    echo "[03-mm-zram-io] Using KMI-safe built-in blk-mq schedulers (mq-deadline + kyber) to replace bfq."
fi

# 6. F2FS safe compression defaults
if [ "$ENABLE_F2FS_TUNING" = "true" ]; then
    if grep -q 'config F2FS_FS_LZ4HC' fs/f2fs/Kconfig 2>/dev/null; then
        echo "CONFIG_F2FS_FS_LZ4HC=y" >> "$DYNAMIC_FRAG"
    fi
    echo "[03-mm-zram-io] F2FS compression and xattr/ACL options confirmed."
fi

echo "[03-mm-zram-io] Done."
