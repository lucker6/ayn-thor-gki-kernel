# AYN Thor Custom GKI 2.0 Kernel (`android13-8`) & Companion Tuner

Production-ready, **KMI-verified** Android GKI 2.0 (`5.15.*-android13-8`) custom kernel CI pipeline and KernelSU companion tuning module for the **AYN Thor** (Qualcomm Snapdragon 8 Gen 2 / SM8550 / `kalama`) running **Stock Android 13**.

## Why This Project Exists

The AYN Thor ships with Stock Android 13 (`5.15.123-android13-8`) and **298 precompiled Qualcomm/vendor kernel modules** in `/vendor_dlkm/lib/modules` (`msm_kgsl.ko`, `sched-walt.ko`, `qca_cld3_kiwi_v2.ko`, `cnss2.ko`, dual-screen, audio, thermal/fan). Staying on Stock Android 13 preserves full dual-screen UI, AYN overlay controls, and stock fan behavior — while this kernel fixes the stock kernel's biggest gaming, emulation, memory, and streaming bottlenecks **without breaking `android13-8` KMI compatibility**:

- Adds **`/dev/ntsync`** (missing on stock) for Winlator, Proton, Wine, FEX, and DroidDeck
- Replaces slow **`lzo-rle`** ZRAM with **LZ4 1.10.0 + `lz4armv8`** ARM64 assembly (and optional **`lz4kd` LKM**)
- Enables **MGLRU** (`0x0007`, disabled on stock) and raises `vm.max_map_count` to `1048576` (prevents Steam/Proton/Winlator VMA crashes)
- Moves UFS storage (`sda`–`sdf`) off high-overhead **`bfq`** to low-latency blk-mq schedulers
- Upgrades networking from `cubic` to **Google BBRv3 + CAKE** for low-latency Moonlight / Artemis / Chiaki streaming

---

## Upstream Projects, Patches & Why We Use Them

Every enhancement in this repository builds directly on **verified, battle-tested open-source projects** rather than ad-hoc hacks:

| Component / Enhancement | Upstream Project & Source | Why We Use It |
| :--- | :--- | :--- |
| **GKI 5.15 LTS Kernel Base** | [AOSP `kernel/common`](https://android.googlesource.com/kernel/common) (`android13-5.15-lts`) | Official Google LTS stream maintaining `KMI_GENERATION=8` (`5.15.xxx-android13-8`) for 100% compatibility with all 298 stock `vendor_dlkm` modules. |
| **AOSP Clang 20 + ThinLTO** | [AOSP Prebuilt Clang](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86) (`clang-r547379`) | Modern LLVM 20 codegen with `ThinLTO` + `LLVM_IAS=1` + safe `-mtune=cortex-x3` for Snapdragon 8 Gen 2. |
| **NTSync (`/dev/ntsync`)** | [`WildKernels/kernel_patches`](https://github.com/WildKernels/kernel_patches) (`common/ntsync/ntsync_compat_android13-5.15.patch` + `ntsync_base.patch`) | Native Windows NT synchronization primitives in kernel space — drastically reduces CPU overhead and stutter vs. esync/fsync in Winlator, Wine, Proton, and DroidDeck. |
| **KMI-Safe `CONFIG_SYSVIPC`** | [`ravindu644/Droidspaces-OSS`](https://github.com/ravindu644/Droidspaces-OSS) (`001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch`) | Enables System V IPC (required by X11-SHM, Winlator, and Linux containers) using `ANDROID_KABI_USE` padding slots so `struct task_struct` ABI and module CRCs remain untouched. |
| **GKI 5.15 Ptrace Fix** | [`WildKernels/kernel_patches`](https://github.com/WildKernels/kernel_patches) (`gki_ptrace.patch`) | Fixes GKI 5.15 `ptrace` compatibility issues encountered by Wine, FEX, Winlator, and debuggers. |
| **LZ4 1.10.0 + `lz4armv8`** | [`nothingnesscore/BruhKernel`](https://github.com/nothingnesscore/BruhKernel) (`zram/lz4` + `zram/5.15/lz4_1.10.0.patch`) | Replaces legacy kernel LZ4 with LZ4 1.10.0 + ARM64 NEON/assembly decompression (`LZ4_arm64_decompress_safe`) for dramatically faster ZRAM page-ins during heavy dual-screen multitasking & Switch/PC emulation. |
| **LZ4KD ZRAM LKM (`.ko`)** | [`misaka5202/zram-lkm`](https://github.com/misaka5202/zram-lkm) (`zram-lkm-v0.1.6-android13-5.15-arm64.zip`) | Adds Huawei `lz4kd` / `lz4k` ZRAM compressors as loadable `.ko` modules with **zero core kernel KMI risk**; bundled directly with our CI artifacts and auto-detected by `ayn-thor-tuner`. |
| **ARM64 Mem & F2FS Perf** | [`WildKernels/kernel_patches`](https://github.com/WildKernels/kernel_patches) (`optimized_mem_operations.patch`, `clear_page_16bytes_align.patch`, `f2fs_reduce_congestion.patch`, `reduce_gc_thread_sleep_time.patch`) | Strictly KMI-safe ARM64 memory/page-clear speedups and reduced F2FS GC/I/O congestion (struct-altering patches like `file_struct_8bytes_align` are intentionally excluded). |
| **Google BBRv3** | [`WildKernels/kernel_patches`](https://github.com/WildKernels/kernel_patches) (`common/bbrv3/0001-net-tcp-backport-BBRv3-to-android13-5.15-lts.patch`) | Latest BBRv3 TCP congestion control paired with `CONFIG_NET_SCH_CAKE=y` & `FQ_CODEL` to eliminate bufferbloat and frame-pacing spikes in Moonlight / Artemis / Chiaki game streaming. |
| **Container Kconfig** | [`1orz/android-gki-custom`](https://github.com/1orz/android-gki-custom) & [`ravindu644/Droidspaces-OSS`](https://github.com/ravindu644/Droidspaces-OSS) | Adds `CONFIG_USER_NS=y`, `CONFIG_CGROUP_DEVICE=y`, `IPC_NS`, `PID_NS`, `UTS_NS`, `POSIX_MQUEUE` for rootless Linux containers and DroidSpaces. |
| **Baseband-Guard (`CONFIG_BBG`)** | [`vc-teahouse/Baseband-guard`](https://github.com/vc-teahouse/Baseband-guard) | Lightweight LSM protecting critical baseband/boot partitions from accidental or malicious writes (brick protection). |
| **KernelSU-Next** | [`KernelSU-Next/KernelSU-Next`](https://github.com/KernelSU-Next/KernelSU-Next) | KMI-safe Kprobes-based GKI 2.0 root solution. |
| **Offline KMI ABI CRC Gate** | Inspired by [`trivl-dev/nuwa-gki-ksu-susfs`](https://github.com/trivl-dev/nuwa-gki-ksu-susfs) (`scripts/verify_kmi_abi.py`) | Compares every shared symbol CRC in `out/vmlinux.symvers` against Google's official `android/abi_gki_aarch64.xml` **before packaging**, guaranteeing all 298 stock `vendor_dlkm` modules load cleanly. |
| **AnyKernel3 Packaging** | [`osm0sis/AnyKernel3`](https://github.com/osm0sis/AnyKernel3) | Clean GKI kernel-only `boot_a`/`boot_b` flashable ZIP without touching `init_boot` or `vendor_boot`. |
| **Optional ADIOS I/O** | [`firelzrd/adios`](https://github.com/firelzrd/adios) | Opt-in toggle (`enable_adios_io`) in GitHub Actions; defaults use KMI-safe `mq-deadline` / `kyber`. |

---

## Strict KMI & Safety Invariants (What We Intentionally Exclude)

To guarantee zero bootloops and thermally safe long gaming sessions on Stock Android 13:
- **Preserved:** `CONFIG_CFI_CLANG=y`, `CONFIG_SHADOW_CALL_STACK=y`, `CONFIG_HZ=250`, `CONFIG_LTO_CLANG_THIN=y`, `# CONFIG_MODULE_SIG_FORCE is not set` (so stock `qca_cld3_kiwi_v2.ko` / `rfkill.ko` Wi-Fi modules load cleanly).
- **Enforced:** Transparent Huge Pages strictly `madvise`-only (`# CONFIG_TRANSPARENT_HUGEPAGE_ALWAYS is not set`).
- **Excluded:** Unpadded `BORE` scheduler (SM8550 uses Qualcomm `walt` in `vendor_dlkm`), `per-VMA` locking, `file_struct_8bytes_align`, `CONFIG_HZ=1000`, `futex_waitv` (superseded by NTSync), hardcoded GPU/CPU undervolting (use **KonaBess Next** up to 692 MHz after flashing).

---

## Two-Layer Architecture & Artifacts

Each successful GitHub Actions run produces **4 ready-to-use artifacts**:
1. **`AnyKernel3-AYN-Thor-<UTS_RELEASE>.zip`** – Flashable GKI kernel for `boot_a`/`boot_b`.
2. **`Image`** – Raw kernel image for risk-free RAM testing via `fastboot boot`.
3. **`ayn-thor-tuner.zip`** – Layer-2 KernelSU companion module ([companion/ayn-thor-tuner/](companion/ayn-thor-tuner/)): tunes UFS I/O (`sda`–`sdf`), ZRAM (`lz4kd` → `lz4` + `zstd` recompression), MGLRU (`0x0007`), `vm.max_map_count=1048576`, BBRv3 + CAKE sysctls, `/dev/ntsync` (`0666`), and includes an optional toggleable `gaming-profile.sh` (OFF by default).
4. **`zram-lkm-v0.1.6-android13-5.15-arm64.zip`** – Optional `misaka5202/zram-lkm` KernelSU module adding `lz4kd`/`lz4k` compressors with zero KMI risk.

---

## Flashing, Verification & Backup

Follow the step-by-step protocol in [docs/FLASH_AND_BACKUP.md](docs/FLASH_AND_BACKUP.md) (mandatory `boot_a.img` backup → risk-free `fastboot boot` RAM test → permanent flash → `scripts/adb_verify_thor.sh` verification → optional **KonaBess Next** Adreno 740 GPU undervolting).
