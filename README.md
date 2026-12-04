# AYN Thor Stock Android 13 Tuner & GKI 5.15 Kernel Research (`kalama` / SM8550)

Verified **Magisk / KernelSU tuning module (`ayn-thor-tuner.zip`)**, live ADB verification tools, backup/recovery protocol, and experimental GKI 2.0 (`5.15.*-android13-8`) CI pipeline for the **AYN Thor** (Snapdragon 8 Gen 2 / SM8550 / Adreno 740) running **Stock Android 13** (`5.15.123-android13-8-gafd857749d1f`).

---

## Project Status (Honest & Live-Tested on AYN Thor)

| Component | Status | Live-Tested Result on Stock Android 13 |
| :--- | :--- | :--- |
| **`ayn-thor-tuner.zip`** ([companion/ayn-thor-tuner/](companion/ayn-thor-tuner/)) | ✅ **Working & Verified** | Tested via Magisk on Stock `5.15.123-android13-8`. Zero bootloops, all 387 stock modules intact. |
| **ADB Verifier** ([scripts/adb_verify_thor.sh](scripts/adb_verify_thor.sh)) | ✅ **Working & Verified** | Confirms live kernel, modules, UFS scheduler, ZRAM, MGLRU, THP, `max_map_count`, and network qdisc. |
| **Backup & KonaBess Guide** ([docs/FLASH_AND_BACKUP.md](docs/FLASH_AND_BACKUP.md)) | ✅ **Working & Verified** | Verified 11-partition backup & 3-second fastboot restore protocol + Adreno 740 GPU undervolting (≤ 692 MHz). |
| **Custom `boot_a` GKI 5.15.227 CI** ([build-kernel.yml](.github/workflows/build-kernel.yml)) | ⚠️ **Experimental / WIP** | Compiles cleanly with `clang-r450784e` and passes `8,704 / 8,704` offline KMI ABI CRC verification (`scripts/verify_kmi_abi.py`), **but** even a 100% vanilla AOSP `5.15.227` `boot_a` image currently bootloops on AYN Thor Stock Android 13 (see [Known Hardware Findings](#known-hardware-findings)). |

---

## What Works Right Now (`ayn-thor-tuner.zip` — Download from Releases)

Download **`ayn-thor-tuner.zip`** from the [GitHub Releases](https://github.com/lucker6/ayn-thor-gki-kernel/releases) page, install it in **Magisk** or **KernelSU-Next** (**Modules -> Install**), and reboot.

### Live-Verified Before / After on AYN Thor Stock Android 13

| Subsystem | Stock Default | With `ayn-thor-tuner.zip` | Why It Helps |
| :--- | :--- | :--- | :--- |
| **UFS Storage (`sda`–`sdf`)** | `[bfq]` | **`[mq-deadline]`** (`iostats=0`, `add_random=0`, `rq_affinity=2`, `nomerges=1`, `nr_requests=128`) | Eliminates BFQ CPU overhead & I/O stutter on fast UFS flash. |
| **ZRAM Compressor** | `[lzo-rle]` | **`[lz4]`** | Faster page decompression during heavy dual-screen multitasking & Switch/PC emulation. |
| **MGLRU** | `0x0000` (off) | **`0x0003` (active)** | Multi-Gen LRU page reclaim reduces background app & emulator OOM kills. |
| **Transparent Huge Pages** | `[never]` | **`[madvise]`** | Strictly opt-in THP (never `always`) prevents RAM bloat while accelerating apps that request it. |
| **`vm.max_map_count`** | `65530` | **`1048576`** | Prevents Steam / Proton / FEX / Winlator VMA exhaustion crashes. |
| **Streaming Network** | `pfifo_fast`, `tcp_fastopen=1` | **`fq_codel`**, **`tcp_fastopen=3`**, **16 MiB socket buffers** | Lower bufferbloat & jitter for Moonlight / Artemis / Chiaki Wi-Fi game streaming. |
| **Optional Gaming Profile** | — | **`gaming-profile.sh`** (OFF by default) | On-demand Adreno 740 (`force_no_nap=1`, `bus_split=0`) + WALT (`up_rate_limit_us=0`) boost; thermal throttling stays ON. |

### Verify & Toggle Optional Gaming Profile

```bash
# Check boot log & live values from PC via ADB
bash scripts/adb_verify_thor.sh
adb shell "cat /data/local/tmp/ayn-thor-tuner.log"

# Toggle optional gaming profile (OFF by default; resets to OFF on reboot)
adb shell "su -c 'sh /data/adb/modules/ayn-thor-tuner/gaming-profile.sh on'"
adb shell "su -c 'sh /data/adb/modules/ayn-thor-tuner/gaming-profile.sh off'"
adb shell "su -c 'sh /data/adb/modules/ayn-thor-tuner/gaming-profile.sh status'"
```

---

## Known Hardware Findings (AYN Thor Stock Android 13)

Documented here so other AYN Thor developers do not repeat the same dead ends:

1. **`fastboot boot` is ignored on AYN Thor ABL:** Qualcomm's Android 13 GKI v4 bootloader (`boot_a` + separate `init_boot_a`) returns `OKAY` over USB for `fastboot boot`, but ignores the RAM image and boots directly from `boot_a` on flash. Always back up `boot_a.img` and `init_boot_a.img` first.
2. **Stock `5.15.123-android13-8-gafd857749d1f` is a private AYN/Qualcomm commit:** Commit `afd857749d1f` does not exist in public AOSP `kernel/common`, and even a 100% vanilla AOSP `android13-5.15-lts` (`5.15.227`, `clang-r450784e`, `8,704/8,704` KMI CRC match, valid `AVBf`/`AVB0` footer) bootloops when flashed to `boot_a` while `vbmeta_a` is enforcing (`flags=0x0`).
3. **Out-of-tree LKMs on Stock `5.15.123-android13-8`:** Stock Android 13 enforces strict Pre-kCFI (`CONFIG_CFI_CLANG=y` without `CONFIG_CFI_PERMISSIVE`), causing out-of-tree `.ko` modules (`ntsync.ko`, `zram-lkm`) to trigger a kernel reboot on `insmod` / Magisk bootloop protection.
4. **Best remaining hardware optimization on Stock Android 13:** Adreno 740 GPU undervolting via **KonaBess Next** (respecting the **692 MHz** SM8550 TrustZone limit) + latest **Mesa Turnip** Vulkan drivers in Winlator/Switch.

---

## Upstream Projects & Credits

- **KernelSU / Magisk Module Ecosystem:** Universal module installer compatible with Magisk v20.4+ and KernelSU-Next.
- **Experimental GKI 5.15 Pipeline References** (in [patches/](patches/) & [scripts/verify_kmi_abi.py](scripts/verify_kmi_abi.py)):
  - [AOSP `kernel/common`](https://android.googlesource.com/kernel/common) (`android13-5.15-lts`) & `master-kernel-build-2022/clang-r450784e`
  - [`WildKernels/kernel_patches`](https://github.com/WildKernels/kernel_patches) (NTSync, BBRv3, GKI 5.15 ptrace)
  - [`ravindu644/Droidspaces-OSS`](https://github.com/ravindu644/Droidspaces-OSS) (KMI-safe `CONFIG_SYSVIPC` kABI patch)
  - [`trivl-dev/nuwa-gki-ksu-susfs`](https://github.com/trivl-dev/nuwa-gki-ksu-susfs) (offline KMI ABI CRC verification design)
  - [`vc-teahouse/Baseband-guard`](https://github.com/vc-teahouse/Baseband-guard), [`KernelSU-Next/KernelSU-Next`](https://github.com/KernelSU-Next/KernelSU-Next), [`osm0sis/AnyKernel3`](https://github.com/osm0sis/AnyKernel3)
  - [`KonaBess-Next/KonaBess-Next`](https://github.com/KonaBess-Next/KonaBess-Next) & [`meltingscales/ayn-thor-root-guide`](https://github.com/meltingscales/ayn-thor-root-guide)
