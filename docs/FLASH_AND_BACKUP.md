# AYN Thor Safe Backup, Tuner Install & GPU Undervolting Guide

This guide covers the **verified, safe workflow** for the **AYN Thor (SM8550 / `kalama`)** running **Stock Android 13 (`5.15.123-android13-8-gafd857749d1f`)**.

---

## 1. Mandatory Full Partition Backup (Before Any Modification)

With **USB Debugging** and **Magisk / KernelSU root** active:

```bash
mkdir -p device/backup_stock
adb pull /proc/config.gz device/backup_stock/stock_config.gz

adb shell "su -c '
set -e
mkdir -p /data/local/tmp/thor_bak
for part in boot_a boot_b init_boot_a init_boot_b vendor_boot_a vendor_boot_b dtbo_a dtbo_b vbmeta_a vbmeta_b vbmeta_system_a; do
  [ -e /dev/block/by-name/\${part} ] && dd if=/dev/block/by-name/\${part} of=/data/local/tmp/thor_bak/\${part}.img bs=4M 2>/dev/null && chmod 0644 /data/local/tmp/thor_bak/\${part}.img
done
'"

adb pull /data/local/tmp/thor_bak/. device/backup_stock/
adb shell "su -c 'rm -rf /data/local/tmp/thor_bak'"
(cd device/backup_stock && sha256sum *.img stock_config.gz > SHA256SUMS.txt)
```

### Emergency 3-Second Recovery (Fastboot)

Hold **Power + Volume Down** to enter Fastboot mode, then restore:

```bash
fastboot flash boot_a device/backup_stock/boot_a.img
fastboot flash init_boot_a device/backup_stock/init_boot_a.img
fastboot reboot
```

---

## 2. Installing `ayn-thor-tuner.zip` (Verified Working on Stock Android 13)

1. Download **`ayn-thor-tuner.zip`** from the [GitHub Releases](https://github.com/lucker6/ayn-thor-gki-kernel/releases) page (or copy it via `adb push ayn-thor-tuner.zip /sdcard/Download/`).
2. Open **Magisk** (or **KernelSU-Next Manager**) -> **Modules -> Install from storage -> select `ayn-thor-tuner.zip`**.
3. **Reboot**.

### Verify Live on Device

```bash
bash scripts/adb_verify_thor.sh
adb shell "cat /data/local/tmp/ayn-thor-tuner.log"
```

Expected verified output on Stock Android 13 (`5.15.123-android13-8`):
- UFS `sda` scheduler: **`[mq-deadline]`** (no longer `[bfq]`)
- ZRAM algorithm: **`[lz4]`** (no longer `[lzo-rle]`)
- MGLRU: **`0x0003`** (enabled)
- THP mode: **`[madvise]`**
- `vm.max_map_count`: **`1048576`**
- Default qdisc / TCP fastopen: **`fq_codel`** / **`3`**

### Optional Gaming Profile (OFF by Default)

```bash
adb shell "su -c 'sh /data/adb/modules/ayn-thor-tuner/gaming-profile.sh status'"
adb shell "su -c 'sh /data/adb/modules/ayn-thor-tuner/gaming-profile.sh on'"
adb shell "su -c 'sh /data/adb/modules/ayn-thor-tuner/gaming-profile.sh off'"
```

---

## 3. Recommended Next Step: Adreno 740 GPU Undervolting via KonaBess Next

CPU undervolting is hardware-locked by SM8550 RPMh/EPSS firmware, but **Adreno 740 GPU undervolting** via **KonaBess Next** delivers 15–25% lower GPU power draw and less thermal throttling in long Switch / Winlator sessions:

1. **Backup first:** Keep `device/backup_stock/vendor_boot_a.img` on your PC and tap **Backup old image** inside KonaBess Next before making any edits.
2. **Respect the SM8550 TrustZone limit:** Do **not** exceed **692 MHz** (680 MHz stock peak / 692 MHz TZ ceiling).
3. **Step down conservatively:** Lower each GPU frequency bin (`680`, `580`, `490`, `390`, `220 MHz`) by **1 voltage level** at a time.
4. **Repack & Flash** in KonaBess Next, reboot, and stress-test with **3DMark Wild Life Extreme Stress Test** (20 loops) + a heavy **Winlator / Switch** session.
5. If artifacts or GPU resets occur, raise the affected bin back by 1 level.
