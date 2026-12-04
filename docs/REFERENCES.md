# AYN Thor (SM8550 / `kalama`) Master Reference & Ecosystem Guide

Curated reference list of repositories, companion tools, LKM modules, and sysfs diagnostics relevant to the **AYN Thor** on **Stock Android 13 (`android13-8` KMI)**.

---

## 1. AYN Thor Platform & Root References

| Repository | Purpose | Notes for Stock Android 13 |
| :--- | :--- | :--- |
| `meltingscales/ayn-thor-root-guide` | Linux root & fastboot guide for AYN Thor | Directly applicable |
| `LineageOS/android_device_ayn_odin2thor` | Device tree reference (`odin2thor`) | Hardware/DT reference only (staying on Stock Android 13) |
| `LineageOS/android_kernel_qcom_sm8550` | Official SM8550 5.15 kernel tree | Reference for SM8550 quirks |
| `LineageOS/android_kernel_qcom_sm8550-modules` | Out-of-tree SM8550 vendor modules | Reference for `vendor_dlkm` interface |

---

## 2. AYN Thor Tools, Dual-Screen & GPU Tuning Apps

- **PULSE** (`keiretrogaming/pulse`): AutoTDP & CPU/GPU tuning (also works without root via PServer).
- **Dual-Screen Mods & Companion App** (`JoeCorrell/AYN-Thor-Dualscreen-Mods`): Dual-screen workflow enhancements.
- **AYN Thor Assistant** (`mastercook777/Heimdall-AYN-Thor-Assistant`): Device utility companion.
- **KonaBess Next** (`KonaBess-Next/KonaBess-Next`) & **Configs** (`KonaBess-Next/KonaBess-Configs`, reference only): Safe Adreno 740 GPU undervolting after flashing (respect **690–692 MHz** TrustZone ceiling).

---

## 3. Patched 5.15 Kernel & Backport Sources (Cherry-Pick Reference)

| Repository | Highlights | KMI Compatibility Note (`android13-8`) |
| :--- | :--- | :--- |
| `Bouteillepleine/OnePlus-KsuNext_NMS` | NTSync, BBRv3, ADIOS, KMI-safe SYSVIPC, Baseband-Guard | Cherry-pick BBRv3/ADIOS/SYSVIPC; **exclude** unpadded BORE on Stock Android 13 |
| `WildKernels/GKI_KernelSU_SUSFS` | GKI 2.0 `android13-5.15`, NTSync, DroidSpaces, BBRv3, KernelSU-Next, SUSFS | High compatibility reference for GKI 5.15 |
| `WildKernels/OnePlus_KernelSU_SUSFS` | SM8550 / OnePlus GKI patterns | Useful CI & patch reference |
| `GoRhanHee/android_kernel_samsung_sm8550` | SM8550 NTSync, BBRv3, F2FS/MM, modern Clang + ThinLTO | Good source for BBRv3 & F2FS backports |
| `nullptr-t-oss/Dragonw1nd-Kernels` | KernelSU-Next, WireGuard, BBR, Ptrace-Fix | Useful for Ptrace / WireGuard reference |
| `crdroidandroid/android_kernel_samsung_sm8550` | SM8550 thermal limiter & WALT reference | Reference only (WALT lives in stock `vendor_dlkm`) |
| `nothingnesscore/BruhKernel` | GKI 5.15 pipeline with LZ4 1.10.0 | Useful for ZRAM/LZ4 upgrades |
| `AzusaMyo/OPSM8550-Kernel-Builder` | GitHub Actions CI + AnyKernel3 template | CI pattern reference |

---

## 4. Loadable Kernel Modules (LKM – No Kernel Rebuild Required)

- **Fast ZRAM Compressors (`misaka5202/zram-lkm`)**: Prebuilt/loadable `lz4k`, `lz4kd`, and `lz4k_oplus` `.ko` modules. Ideal for adding `lz4kd` alongside a clean KMI-safe GKI kernel without touching core kernel ABI.
- **DroidSpaces LKM (`droidspaces-lkm-android13-5.15-arm64`)**: Linux container runtime with Adreno GPU (`/dev/kgsl-3d0`) access.

---

## 5. Key AYN Thor Files, Sysfs Paths & KMI Build Switches

- **Mandatory Backups Before Any Flash:** `boot_a.img` (`boot.img`), `vendor_boot_a.img` (`vendor_boot.img`), and `dtbo_a.img`.
- **Module Signature Protection (Critical for Boot-Only GKI Builds):**
  - Keep `# CONFIG_MODULE_SIG_FORCE is not set` (and `CONFIG_MODULE_SIG_PROTECT` preserved from `gki_defconfig`) so stock `vendor_dlkm` Wi-Fi drivers (`qca_cld3_kiwi_v2.ko`, `rfkill.ko`, `cnss2.ko`) load cleanly.
- **Useful Sysfs Diagnostics:**
  - Prime core max frequency: `/sys/devices/system/cpu/cpufreq/policy7/cpuinfo_max_freq`
  - NTSync device node: `/dev/ntsync`
  - TCP congestion control: `/proc/sys/net/ipv4/tcp_available_congestion_control`
  - Fan state (LineageOS bug reference only; not needed on Stock Android 13): `/sys/class/thermal/cooling_device34/cur_state`
