#!/usr/bin/env python3
"""
Offline KMI ABI CRC verifier for AYN Thor (android13-5.15 / android13-8).

Inspired by `trivl-dev/nuwa-gki-ksu-susfs/scripts/verify_kmi_abi.py`.
Compares exported symbol CRCs in `out/vmlinux.symvers` (or `out/Module.symvers`)
against Google's official `android/abi_gki_aarch64.xml` in the AOSP ACK tree.

Why this matters:
  genksyms hashes kernel structs transitively. A single unguarded struct layout
  change shifts CRCs and causes stock `/vendor_dlkm/lib/modules/*.ko` modules
  (like `msm_kgsl.ko`, `sched-walt.ko`, `qca_cld3_kiwi_v2.ko`) to be rejected.
"""

import argparse
import lzma
import re
import sys
from pathlib import Path


def parse_abi_xml(path: Path) -> dict[str, int]:
    if path.suffix == ".xz":
        text = lzma.decompress(path.read_bytes()).decode("utf-8", errors="replace")
    else:
        text = path.read_text(encoding="utf-8", errors="replace")
    symbols: dict[str, int] = {}
    for name, crc in re.findall(r"<elf-symbol name='([^']+)'[^>]*crc='(0x[0-9a-fA-F]+)'", text):
        symbols[name] = int(crc, 16)
    return symbols


def parse_symvers(path: Path) -> dict[str, int]:
    symbols: dict[str, int] = {}
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        parts = line.split("\t")
        if len(parts) >= 2:
            try:
                symbols[parts[1]] = int(parts[0], 16)
            except ValueError:
                pass
    return symbols


def main() -> int:
    ap = argparse.ArgumentParser(description="Verify built kernel KMI CRCs against android/abi_gki_aarch64.xml")
    ap.add_argument("--kernel-src", required=True, type=Path, help="Path to AOSP kernel source tree")
    ap.add_argument("--out-dir", required=True, type=Path, help="Path to kernel build output directory")
    ap.add_argument("--strict", action="store_true", help="Fail (exit 1) if any shared KMI symbol CRC mismatches")
    args = ap.parse_args()

    xml_candidates = [
        args.kernel_src / "android" / "abi_gki_aarch64.xml",
        args.kernel_src / "android" / "abi_gki_aarch64.xml.xz",
    ]
    xml_path = next((p for p in xml_candidates if p.is_file()), None)
    if xml_path is None:
        print("[KMI-ABI] WARNING: android/abi_gki_aarch64.xml not found in kernel_src; skipping CRC diff.")
        return 0

    symvers_candidates = [
        args.out_dir / "vmlinux.symvers",
        args.out_dir / "Module.symvers",
    ]
    symvers_path = next((p for p in symvers_candidates if p.is_file()), None)
    if symvers_path is None:
        print("[KMI-ABI] WARNING: vmlinux.symvers / Module.symvers not found in out_dir; skipping CRC diff.")
        return 0

    ref_syms = parse_abi_xml(xml_path)
    built_syms = parse_symvers(symvers_path)

    shared = sorted(set(ref_syms) & set(built_syms))
    mismatched = [(name, ref_syms[name], built_syms[name]) for name in shared if ref_syms[name] != built_syms[name]]

    print("=================================================================")
    print(" AYN Thor Offline KMI ABI Symbol CRC Verification")
    print(f" Reference XML : {xml_path} ({len(ref_syms)} symbols)")
    print(f" Built symvers : {symvers_path} ({len(built_syms)} symbols)")
    print(f" Shared symbols: {len(shared)}")
    print(f" CRC matches   : {len(shared) - len(mismatched)} / {len(shared)}")
    print(f" CRC mismatches: {len(mismatched)}")
    print("=================================================================")

    if mismatched:
        print("First 25 mismatched KMI symbols:")
        for name, ref_crc, got_crc in mismatched[:25]:
            print(f"  [MISMATCH] {name}: expected 0x{ref_crc:08x}, got 0x{got_crc:08x}")
        if args.strict:
            print("ERROR: KMI ABI CRC mismatch detected! Refusing to publish unsafe kernel.", file=sys.stderr)
            return 1
        print("WARNING: Mismatches detected (non-strict mode).")
    else:
        print("[PASS] 100% of shared KMI symbol CRCs match Google android13-5.15 ABI!")

    return 0


if __name__ == "__main__":
    sys.exit(main())
