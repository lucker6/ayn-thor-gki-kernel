# ayn-thor-gki-kernel (`fast-ci-v1.2`)

KMI-safe GKI 2.0 kernel (`android13-5.15-lts`, KMI generation 8) for the **AYN Thor**
(Snapdragon 8 Gen 2 / SM8550 `kalama`) running **stock Android 13**, tuned for PC gaming
(Winlator, DroidDeck), console emulation (Eden, PS2, 3DS, Dolphin, RetroArch, PPSSPP),
dual-screen multitasking and Wi-Fi game streaming (Moonlight, Artemis, Chiaki).

> **Status (2026-12-05, branch `fast-ci-v1.2`):**
> Verified via RAM-only `fastboot boot` on the AYN Thor (`5.15.227-android13-8-g1d074c45c456`,
> [Run #47572560829](https://github.com/lucker6/ayn-thor-gki-kernel/actions/runs/47572560829)):
> **385/385** stock modules loaded (`vendor.all.modules.ready=1`), **0** CRC mismatches,
> **0** CFI/Oops/BUG/WARNING errors, full Wi-Fi/GPU/SD/USB/NTSync/KernelSU/zram operation,
> and SHA-256 verified LZ4 v1.11.1 data integrity.

---

## What is included

- **Kernel base:** ACK `android13-5.15-lts` pinned at `f8168587f2fe` (**Linux 5.15.227**, KMI gen 8),
  built with AOSP Clang 24.0.1 (`r639965`) and ThinLTO (matching stock ABI/CFI/SCS).
- **AYN stock-module compatibility:** `struct mmc_host.cd_debounce_delay_ms`, `wakeup.c` CRC match,
  and the `of/address` PCIe fix so all stock `vendor_dlkm` and `vendor_boot` modules load unchanged.
- **Root & security:** KernelSU-Next v3.4.2 built in; Baseband-guard LSM (`48d9fdea`) blocking
  accidental writes to firmware/modem partitions from root shells.
- **Gaming & emulation:**
  - **NTSync (`/dev/ntsync`)** for Wine/Proton, including two 2026 mainline bugfixes
    (`180a232ea780` monotonic time-namespace timeouts, `61611481f7b5` reject zero owner).
  - **MGLRU** enabled by default (`lru_gen = 0x0003`).
- **Memory & zram:**
  - **zstd 1.5.7** backport from Linux 6.15 (**−22 %** write time, **−12 %** read time vs. 1.3.1).
  - **zram** driver from ACK `android15-6.6` with multi-compression and background recompression
    (built in alongside `zsmalloc`, synchronous `->rw_page` swap path preserved).
  - **LZ4 v1.11.1** (Wilczynski v3 patch series rebased cleanly onto `5.15.227`, `-O3` +
    `LZ4_FAST_DEC_LOOP=1` on `aarch64`, toggleable in CI).
- **Companion module (`thor-tuner` v0.2.0):** `vm.max_map_count=2147483642`, `zram0` 6 GiB
  `lzo-rle` + `zstd` recompression of pages idle for 300 s, `mem_limit` capped at 50 % RAM (3.5 GiB).

---

## Practical benefits & measured results on the Thor

| Area | Change | Measured impact on the AYN Thor |
|---|---|---|
| PC games (Winlator / DroidDeck) | **NTSync** + `max_map_count` | Native kernel NT sync primitives (0 esync memfds under Proton 11) and no VMA exhaustion crashes |
| RAM & 2nd-screen multitasking | **6G `lzo-rle` + `zstd 1.5.7` recompression** + **MGLRU** | Fast `lzo-rle` swap-out with **−19 % to −29 %** less zram RAM for idle background apps (live: 173 → 122 MiB) |
| zram LZ4 (optional) | **LZ4 v1.11.1** (`-O3`, `LZ4_FAST_DEC_LOOP`) | SHA-256 integrity verified; **257 ms** vs. `lzo-rle` **290 ms** (`0.886×` vs. `0.911×` on 1.8.3 → ~2.7 % net zram read delta; `lzo-rle + zstd` remains best default) |
| Security & safety | **ACK 5.15.227-lts** + **Baseband-guard** | Latest LTS security/stability fixes (`memcg`, `hci_qca`, `dwc3`, `ext4`, `udp`) + modem/bootloader write protection |
| Fast CI (zero quality loss) | **ThinLTO cache + 4G zstd ccache + slim Clang 24 cache** | Cold compile+link in **14 min 06 s** (`2.25 GiB` total cached); warm incremental builds **~5–8 min** with identical ABI/KMI/gates |

### Usable memory by workload (512 MiB real-data mixes, 7.0 GiB RAM + 6G zram)

| Workload | Stock (`lzo-rle` 4G) | `lzo-rle` 6G | `zstd` 6G | `lzo-rle + zstd` recomp 6G |
|---|---:|---:|---:|---:|
| PC game (Winlator / DroidDeck) | 9.2 GiB | 10.3 GiB | 10.6 GiB | **10.3 → 10.6 GiB** |
| Switch game (Eden) | 8.5 GiB | 9.1 GiB* | 9.4 GiB* | **9.1 → 9.4 GiB*** |
| PS2 / 3DS / RetroArch | 9.9 GiB | 11.3 GiB | 11.6 GiB | **11.3 → 11.6 GiB** |
| Android game (Unity / Unreal) | 9.0 GiB | 9.9 GiB | 10.2 GiB | **9.9 → 10.2 GiB** |
| Background apps (2nd screen) | 10.5 GiB | 12.2 GiB | 12.4 GiB | **12.2 → 12.4 GiB** |

\* Hits the 50 % `mem_limit` (3.5 GiB) first. GPU memory (`kgsl`) is never swapped.

### Checked and intentionally NOT adopted (verified on live Thor)
- **Already stock-optimal:** `net.core.rmem_max=16 MiB`, `wmem_max=8 MiB`, `persist.sys.fuse.passthrough.enable=true`, `vm.page-cluster=0`, `watermark_boost_factor=0`, `compaction_proactiveness=0`, `aaudio.mmap_policy=2`, `debug.sf.latch_unsignaled=1`, dynamic WALT `UPMIGRATE` via `/vendor/etc/perf/powerhint.xml`.
- **No measurable gain on the Thor:** `CONFIG_ZRAM_WRITEBACK` (live Winlator + multi-app load only showed ~16 MiB `huge_pages`, `mem_used` <180 MiB, PSI ≈ 0), I/O scheduler swaps (`bfq`/`mq-deadline`/`none` within 3 %), THP `madvise` in Skyrim, Wi-Fi `force-low-latency-mode`, `RCU_LAZY` under active gaming/streaming.
- **Kept opt-in (`default: off`):** `erratum_2645198` (Cortex-A715 `mprotect` X→NX workaround, KMI-neutral via `ANDROID_RESERVED_4`) is available as a workflow toggle but disabled by default because it adds system-wide break-before-make TLB flushes on executable `mprotect()` without observed `FAR_ELx` crashes on the Thor.
- **Out of scope (`boot`-only invariant):** `vendor_dlkm` (`sched_walt.ko`, `msm_kgsl.ko`, `kiwi_v2.ko`, `keydetect.ko`), `vendor_boot`, `dtbo` and `vbmeta` stay untouched.

---

## Fast CI workflow (`.github/workflows/build-kernel.yml`)

Manual `workflow_dispatch` builds on `ubuntu-24.04` (no automatic builds) with strict **Config Gate** and **Device CRC Gate** (`600` stock `.ko` files, `4,386` imported symbols):

- `--thinlto-jobs=2` (keeps vmlinux link at ~9 GB RSS without swap thrashing) + incremental `--thinlto-cache-dir` (`prune_after=168h`)
- Rolling 4 GiB `zstd` `ccache` with `ccache.conf` (`hash_dir=false`, safe sloppiness)
- Slimmed AOSP Clang 24 cache (`~935 MiB`) with `pigz` streaming download on cold runs
- Cached pinned ACK source tree + parallel host setup + `pahole -j$(nproc)` parallel BTF encoding
- Pre-check step (`scripts/precheck_changed.sh`) reporting all compile errors before the full build

| Workflow input | Description | Default (`fast-ci-v1.2`) |
|---|---|---|
| `kernel_branch` / `ack_commit` | Pinned ACK branch & full SHA | `android13-5.15-lts` @ `f8168587f2fe` (`5.15.227`) |
| `clang_version` | Pinned AOSP Clang prebuilt | `r639965` (Clang 24.0.1) |
| `zstd` / `zram_recomp` | zstd 1.5.7 + built-in zram 6.6 recompression | `on` / `on` |
| `ntsync` / `mglru` / `bbg` / `kernelsu` | NTSync (+ 2026 fixes), MGLRU, Baseband-guard, KSU-Next | `on` / `on` / `on` / `next` |
| `lz4` | LZ4 v1.11.1 (`lib/lz4` v3 series, rebased for `5.15.227`) | `on` |
| `erratum_2645198` | ARM Cortex-A715 Erratum #2645198 (opt-in toggle) | `off` |

---

## Safe install & testing (unlocked bootloader, stock Android 13 only)

1. Back up your stock `boot` image of the active slot first and keep it on your PC.
2. Verify checksums: `sha256sum -c SHA256SUMS`.
3. **Always test in RAM first (writes nothing to flash):**
   ```sh
   adb reboot bootloader
   fastboot boot boot.img
   ```
4. Verify in Android: `uname -r`, `lsmod | tail -n +2 | wc -l` (expect `385`), `getprop vendor.all.modules.ready` (`1`), and `dmesg` for zero CFI/Oops/BUG errors.
5. Only after verifying, flash to the active slot:
   ```sh
   fastboot getvar current-slot
   fastboot flash boot_<slot> boot.img
   ```
6. Install the KernelSU-Next manager and `thor-tuner-v0.2.0.zip` as a module.

Only `boot` is modified; `init_boot`, `vendor_boot`, `dtbo` and `vbmeta` stay stock.

---

## Contributors & credits

### Contributors
- **lucker6** — Project owner, hardware testing, device baselines, real-workload benchmarking, and architecture decisions.
- **Antigravity (Google DeepMind)** — GKI 5.15 research, `5.15.227-lts` + 2026 `ntsync` fixes + `LZ4 v1.11.1` `5.15.227` rebase, opt-in Cortex-A715 erratum #2645198 backport, zero-loss Fast-CI pipeline (`--thinlto-cache-dir`, slimmed Clang 24 cache, parallel setup, `pahole -j`), live ADB profiling & RAM-boot validation.
- **Claude (Anthropic)** — Core `ayn-thor-gki` v1.0–v1.2 kernel architecture, AYN KMI/BTF deviation analysis (`mmc_host`, `wakeup.c`, `of/address`), `zstd 1.5.7` & `zram 6.6` recompression backports, WALT/thermal source audits, and technical review.

### Upstream projects
- [AOSP Android Common Kernel (`kernel/common`)](https://android.googlesource.com/kernel/common) (`android13-5.15-lts`)
- [KernelSU-Next](https://github.com/KernelSU-Next/KernelSU-Next), [Baseband-guard](https://github.com/vc-teahouse/Baseband-guard), [WildKernels/kernel_patches](https://github.com/WildKernels/kernel_patches)
- [KonaBess-Next](https://github.com/KonaBess-Next/KonaBess-Next) (user-managed GPU undervolting)

---

## Disclaimer
Flashing custom kernels can brick your device. Always test with `fastboot boot` first and keep verified stock backups.
