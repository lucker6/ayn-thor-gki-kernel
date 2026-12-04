# AYN Thor Custom GKI 2.0 Kernel (`android13-8`) & Companion Tuner

Production-ready, KMI-safe Android GKI 2.0 (`5.15.*-android13-8`) build repository and KernelSU companion tuning module for the **AYN Thor** (Snapdragon 8 Gen 2 / SM8550 / `kalama`) running **Stock Android 13**.

## Two-Layer Architecture

1. **Layer 1 – KMI-Safe GKI Kernel (`boot_a` / `boot_b`)**
   - Base: AOSP `common-android13-5.15-lts` preserving `KMI_GENERATION=8` (`5.15.xxx-android13-8`) for full compatibility with all 298 stock `/vendor_dlkm/lib/modules/*.ko` modules.
   - Strict KMI invariants enforced by CI gate: `CONFIG_CFI_CLANG=y`, `CONFIG_SHADOW_CALL_STACK=y`, `CONFIG_HZ=250`, `CONFIG_LTO_CLANG_THIN=y`, `# CONFIG_MODULE_SIG_FORCE is not set`.
   - Gaming & Emulation: built-in `/dev/ntsync` driver (Linux 5.15 CFI-safe backport), KMI-safe `CONFIG_SYSVIPC=y` + container namespaces, GKI 5.15 `ptrace` fix (`WildKernels/kernel_patches`), THP strictly `madvise`-only, `usbhid.jspoll=1`.
   - Memory, Storage & Streaming: **LZ4 1.10.0 + `lz4armv8`** ARM64 assembly (`nothingnesscore/BruhKernel`), MGLRU enabled by default, ZRAM LZ4/ZSTD + multi-comp, KMI-safe ARM64 `mem`/`clear_page` & F2FS congestion/GC patches (`WildKernels/kernel_patches`), blk-mq schedulers (`mq-deadline`/`kyber`, optional ADIOS), **Google BBRv3** (`WildKernels/kernel_patches`) + CAKE + FQ_CODEL, Baseband-Guard, and KernelSU-Next (Kprobes GKI 2.0).

2. **Layer 2 – KernelSU Companion Module (`ayn-thor-tuner.zip`)**
   - Boot-time sysfs/sysctl tuning without touching `/vendor_dlkm`:
     - UFS block-layer tuning (`sda`–`sdf`) moving off `bfq`
     - ZRAM algorithm tuning (`lz4kd` -> `lz4` + `zstd` recompression) & MGLRU (`0x0007`)
     - `vm.max_map_count=1048576` for Steam / Proton / FEX / Winlator
     - Low-latency Wi-Fi streaming (`bbr`, `cake`, `tcp_fastopen=3`, 16 MiB socket buffers)
     - Thermally neutral defaults + optional `gaming-profile.sh` (OFF by default)

## Repository Layout

- [configs/ayn_thor_gki.fragment](configs/ayn_thor_gki.fragment): KMI-safe Kconfig fragment merged onto `gki_defconfig`.
- [patches/](patches/): Modular, toggleable patch groups (`01-lts-toolchain` through `05-kernelsu-next`).
- [scripts/](scripts/): Patch orchestrator, strict KMI/config verification gate, and post-flash ADB verifier.
- [anykernel/anykernel.sh](anykernel/anykernel.sh): Osm0sis AnyKernel3 template for AYN Thor `boot` A/B.
- [companion/ayn-thor-tuner/](companion/ayn-thor-tuner/): KernelSU companion tuning module.
- [.github/workflows/build-kernel.yml](.github/workflows/build-kernel.yml): Cloud CI build pipeline with `workflow_dispatch` toggles and `ccache`.
- [docs/FLASH_AND_BACKUP.md](docs/FLASH_AND_BACKUP.md): Safe backup, `fastboot boot` RAM test, flashing, verification, and optional KonaBess Next GPU undervolting guide.
