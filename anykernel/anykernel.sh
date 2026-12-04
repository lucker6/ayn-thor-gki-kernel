### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers
## Configured for AYN Thor (SM8550 / kalama) Stock Android 13 (GKI 2.0, A/B boot)

### AnyKernel setup
# global properties
properties() { '
kernel.string=AYN Thor GKI 5.15 LTS (android13-8) - Gaming & Low-Latency Edition
do.devicecheck=1
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=kalama
device.name2=thor
device.name3=AYN Thor
device.name4=odin2thor
device.name5=
supported.versions=13
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties

### AnyKernel install
## boot shell variables
# AYN Thor uses separate boot_a/boot_b, init_boot_a/init_boot_b, vendor_boot_a/vendor_boot_b.
# GKI 2.0 kernel Image lives exclusively in the boot partition; init_boot & vendor_boot stay untouched.
block=boot;
is_slot_device=1;
ramdisk_compression=auto;
patch_vbmeta_flag=auto;

# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh;

## boot install (GKI kernel-only replacement; preserves existing boot header/ramdisk if any)
split_boot; # skip unpack/repack ramdisk since GKI boot_a holds kernel Image only

flash_boot;
## end boot install
