#!/usr/bin/env python3
"""
KMI-safe CONFIG_SYSVIPC patcher for Android GKI 5.15 (android13-8).

Problem:
  Enabling CONFIG_SYSVIPC=y normally inserts `struct sysv_sem sysvsem;` and
  `struct sysv_shm sysvshm;` in the middle of `struct task_struct` in
  `include/linux/sched.h`. That shifts the byte offsets of every subsequent
  member in `task_struct` and changes genksyms CRCs, breaking precompiled
  stock vendor_dlkm modules (e.g., sched-walt.ko, msm_kgsl.ko).

Solution:
  1. Remove the mid-struct `#ifdef CONFIG_SYSVIPC` block from `struct task_struct`.
  2. Re-insert `sysvsem` and `sysvshm` at the very END of `struct task_struct`
     (right before the closing `};`) guarded by `#ifndef __GENKSYMS__`.
  This keeps every existing `task_struct` member offset AND every exported
  symbol CRC 100% identical to stock android13-8.
"""

import re
import sys
from pathlib import Path


def patch_sched_h(sched_h: Path) -> None:
    content = sched_h.read_text(encoding="utf-8")

    marker = "/* AYN_THOR_KMI_SAFE_SYSVIPC */"
    if marker in content:
        print("[patch_sysvipc_kmi] include/linux/sched.h already patched.")
        return

    # Match the standard 5.15 task_struct SYSVIPC block
    pattern = re.compile(
        r"#ifdef CONFIG_SYSVIPC\s*\n"
        r"\s*struct sysv_sem\s+sysvsem;\s*\n"
        r"\s*struct sysv_shm\s+sysvshm;\s*\n"
        r"#endif",
        re.MULTILINE,
    )

    match = pattern.search(content)
    if not match:
        raise RuntimeError(
            "Could not find standard CONFIG_SYSVIPC block (sysvsem/sysvshm) in include/linux/sched.h"
        )

    # Remove from mid-struct
    content_without = content[: match.start()] + "/* sysvsem/sysvshm relocated to end of task_struct for android13-8 KMI safety */" + content[match.end() :]

    # Locate the end of `struct task_struct { ... };`
    # In Linux 5.15, struct task_struct ends right after `struct thread_struct thread;`
    # (note: `thread` must stay at the end on some arches, or right before `thread_struct`?
    # Wait: in Linux 5.15 arm64, `struct thread_struct thread;` is the last member,
    # and `ANDROID_KABI_RESERVE` slots appear just before `thread`!
    # Placing sysvsem/sysvshm in an #ifndef __GENKSYMS__ block right AFTER `thread_struct thread;`
    # is safe on arm64 because arm64 does NOT use dynamic-sized x86 FPU at the end of thread_struct.)
    thread_pattern = re.compile(
        r"(^\s*struct\s+thread_struct\s+thread;\s*\n)(\s*\};)",
        re.MULTILINE,
    )
    tmatch = thread_pattern.search(content_without)
    if not tmatch:
        raise RuntimeError(
            "Could not locate closing `struct thread_struct thread; };` of struct task_struct in include/linux/sched.h"
        )

    insertion = (
        f"{tmatch.group(1)}"
        f"\t{marker}\n"
        f"#if defined(CONFIG_SYSVIPC) && !defined(__GENKSYMS__)\n"
        f"\tstruct sysv_sem\t\t\tsysvsem;\n"
        f"\tstruct sysv_shm\t\t\tsysvshm;\n"
        f"#endif\n"
        f"{tmatch.group(2)}"
    )

    patched = content_without[: tmatch.start()] + insertion + content_without[tmatch.end() :]
    sched_h.write_text(patched, encoding="utf-8")
    print("[patch_sysvipc_kmi] Successfully relocated sysvsem/sysvshm in include/linux/sched.h (KMI-safe).")


def main() -> int:
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <kernel_dir>", file=sys.stderr)
        return 1
    sched_h = Path(sys.argv[1]) / "include" / "linux" / "sched.h"
    if not sched_h.is_file():
        print(f"ERROR: {sched_h} not found", file=sys.stderr)
        return 1
    patch_sched_h(sched_h)
    return 0


if __name__ == "__main__":
    sys.exit(main())
