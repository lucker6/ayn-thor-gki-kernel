# AYN Thor Safe Backup, RAM Test, Flash & Verification Protocol

This guide covers safe backup, risk-free temporary testing, permanent flashing, post-flash verification, and optional Adreno 740 GPU undervolting on the **AYN Thor (SM8550 / `kalama`)** running **Stock Android 13**.

> **Warning:** Never flash `init_boot`, `vendor_boot`, or `vendor_dlkm` with this kernel package. On AYN Thor (GKI 2.0), the kernel `Image` lives exclusively in `boot_a` / `boot_b`.

---

## 1. Prerequisites & Stock Backup (Mandatory)

Connect the AYN Thor via USB with **USB Debugging** enabled.

### 1.1 Pull Stock Kernel Config (`/proc/config.gz`)

```bash
mkdir -p device
adb pull /proc/config.gz device/stock_config.gz
```

### 1.2 Back Up Stock `boot_a.img` (and Safety Partitions)

If you already have root (`su`) on Stock Android 13:

```bash
adb shell "su -c 'dd if=/dev/block/by-name/boot_a of=/sdcard/stock_boot_a.img bs=4M'"
adb shell "su -c 'dd if=/dev/block/by-name/dtbo_a of=/sdcard/stock_dtbo_a.img bs=4M'"
adb shell "su -c 'dd if=/dev/block/by-name/vendor_boot_a of=/sdcard/stock_vendor_boot_a.img bs=4M'"
adb pull /sdcard/stock_boot_a.img device/stock_boot_a.img
adb pull /sdcard/stock_dtbo_a.img device/stock_dtbo_a.img
adb pull /sdcard/stock_vendor_boot_a.img device/stock_vendor_boot_a.img
```

> If you do **not** have root yet, extract `boot.img` from the official AYN Thor Stock Android 13 OTA/firmware package (matching `TKQ1.231222.001`) or dump via EDL/custom recovery before proceeding. Keep `stock_boot_a.img` safe on your PC!

---

## 2. Risk-Free Temporary RAM Test (`fastboot boot`)

Before writing anything permanently to flash, test the compiled raw `Image` from GitHub Actions in RAM. If anything goes wrong, holding Power for 10 seconds reboots straight back into your untouched stock `boot_a`.

### 2.1 Repack `stock_boot_a.img` with the Custom `Image`

Download the workflow artifact from GitHub Actions (`Image`, `AnyKernel3-AYN-Thor-*.zip`, `ayn-thor-tuner.zip`).

Using `magiskboot` (on Linux or Termux):

```bash
mkdir -p /tmp/thor_boot && cd /tmp/thor_boot
cp /path/to/device/stock_boot_a.img ./boot.img
magiskboot unpack boot.img
cp /path/to/artifacts/Image ./kernel
magiskboot repack boot.img test_boot.img
```

### 2.2 Boot Temporarily into RAM

```bash
adb reboot bootloader
fastboot devices
fastboot boot /tmp/thor_boot/test_boot.img
```

Wait for Android 13 to boot completely, then immediately run the verification script in Section 4 while running from RAM. Verify Wi-Fi, audio, both displays, fan/overlay controls, and `lsmod` before flashing permanently.

---

## 3. Permanent Flashing & Companion Module Installation

### 3.1 Flash Kernel Permanently

Choose **one** of these two methods:

- **Method A (Fastboot – using the verified `test_boot.img`):**
  ```bash
  adb reboot bootloader
  fastboot flash boot_a /tmp/thor_boot/test_boot.img
  fastboot reboot
  ```
- **Method B (AnyKernel3 ZIP – if already rooted):**
  1. Copy `AnyKernel3-AYN-Thor-*.zip` to `/sdcard/Download/`.
  2. Flash it using **Kernel Flasher** or **Horizon Kernel Flasher** (select active slot `boot_a`).
  3. Reboot.

### 3.2 Install KernelSU-Next Manager, `zram-lkm` (LZ4KD) & `ayn-thor-tuner.zip`

1. Install the official **KernelSU-Next Manager** APK from `KernelSU-Next/KernelSU-Next` GitHub Releases.
2. Open KernelSU-Next Manager and confirm status shows **Working** (GKI / Kprobes).
3. Copy `ayn-thor-tuner.zip` and `zram-lkm-v0.1.6-android13-5.15-arm64.zip` (both bundled in the GitHub Actions artifacts) to `/sdcard/Download/`.
4. In KernelSU-Next Manager: **Modules -> Install**:
   - Install `zram-lkm-v0.1.6-android13-5.15-arm64.zip` (optional, adds `lz4kd`/`lz4k` ZRAM compressors as KMI-safe `.ko` modules via `misaka5202/zram-lkm`).
   - Install `ayn-thor-tuner.zip` (automatically detects and activates `lz4kd` if `zram-lkm` is installed, otherwise falls back to built-in LZ4 1.10.0 + `lz4armv8`).
5. **Reboot**.

### 3.3 Optional Gaming Profile (OFF by Default)

`ayn-thor-tuner.zip` boots with **thermally neutral defaults** to prevent thermal runaway in long Switch/Winlator sessions. You can toggle the optional aggressive GPU/WALT profile on demand via root shell:

```bash
adb shell "su -c 'sh /data/adb/modules/ayn-thor-tuner/gaming-profile.sh status'"
adb shell "su -c 'sh /data/adb/modules/ayn-thor-tuner/gaming-profile.sh on'"
adb shell "su -c 'sh /data/adb/modules/ayn-thor-tuner/gaming-profile.sh off'"
```

---

## 4. Post-Flash ADB Verification

Run the bundled verification script from your PC:

```bash
bash scripts/adb_verify_thor.sh
```

### Expected Healthy Output

| Check | Expected Value |
| :--- | :--- |
| `uname -r` | `5.15.xxx-android13-8` (no `-dirty`) |
| Loaded `vendor_dlkm` modules | ~250–298 modules loaded (`msm_kgsl`, `sched_walt`, `cnss2`, etc.) |
| `/dev/ntsync` | Present (`crw-rw-rw-`) |
| THP mode | `always [madvise] never` |
| `vm.max_map_count` | `1048576` |
| MGLRU (`/sys/kernel/mm/lru_gen/enabled`) | `0x0007` |
| ZRAM algorithm | `[lz4]` or `[lz4kd]` (no longer `[lzo-rle]`) |
| UFS `sda` scheduler | `[ssg]`, `[adios]`, or `[mq-deadline]` (no longer `[bfq]`) |
| TCP congestion control | `bbr` |
| Default qdisc | `cake` (or `fq_codel`) |

Check the companion module boot log if any tuning did not apply:

```bash
adb shell "cat /data/local/tmp/ayn-thor-tuner.log"
```

---

## 5. Emergency Recovery (Restore Stock Boot)

If anything ever fails to boot:

```bash
fastboot flash boot_a device/stock_boot_a.img
fastboot reboot
```

---

## 6. Optional: Safe Adreno 740 GPU Undervolting via KonaBess Next

CPU undervolting is hardware-locked by SM8550 RPMh/EPSS firmware, and GPU voltages are intentionally **not** hardcoded in this kernel. Once the kernel is verified stable, you can safely tune the Adreno 740 GPU voltage/frequency table using **KonaBess Next**:

1. **Backup first:** Inside KonaBess Next, tap **Backup old image** before making any edit (and keep `device/stock_vendor_boot_a.img` on your PC).
2. **Respect the SM8550 TrustZone limit:** Do **not** exceed **692 MHz** (680 MHz stock peak / 692 MHz TZ ceiling on SM8550) unless you know your silicon's exact behavior; undervolting existing bins yields better sustained thermals than pushing past TZ limits.
3. **Step down conservatively:** Lower each GPU frequency bin (`680 MHz`, `580 MHz`, `490 MHz`, `390 MHz`, `220 MHz`) by **1 voltage level** at a time (e.g., `NOM_L1 -> NOM`, `TURBO -> NOM_L2`).
4. **Repack & Flash** in KonaBess Next, reboot, and stress-test with **3DMark Wild Life Extreme Stress Test** (20 loops) plus a heavy **Winlator / Switch** session.
5. If artifacts or GPU hangs (`kgsl` resets) occur, bump the affected bin back up by 1 level.
