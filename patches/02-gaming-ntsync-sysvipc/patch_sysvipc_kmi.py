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
  2. Find the exact closing `};` of `struct task_struct` via brace depth tracking.
  3. Re-insert `sysvsem` and `sysvshm` immediately before that closing `};`,
     guarded by `#if defined(CONFIG_SYSVIPC) && !defined(__GENKSYMS__)`.
"""

import re
import sys
from pathlib import Path


def find_task_struct_end(content: str) -> int:
    start_match = re.search(r"^struct\s+task_struct\s*\{", content, re.MULTILINE)
    if not start_match:
        raise RuntimeError("Could not find `struct task_struct {` in include/linux/sched.h")

    pos = start_match.end() - 1  # points at '{'
    depth = 0
    in_line_comment = False
    in_block_comment = False
    n = len(content)

    while pos < n:
        ch = content[pos]
        nxt = content[pos + 1] if pos + 1 < n else ""

        if in_line_comment:
            if ch == "\n":
                in_line_comment = False
            pos += 1
            continue

        if in_block_comment:
            if ch == "*" and nxt == "/":
                in_block_comment = False
                pos += 2
                continue
            pos += 1
            continue

        if ch == "/" and nxt == "/":
            in_line_comment = True
            pos += 2
            continue

        if ch == "/" and nxt == "*":
            in_block_comment = True
            pos += 2
            continue

        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return pos
        pos += 1

    raise RuntimeError("Unbalanced braces while scanning struct task_struct in include/linux/sched.h")


def patch_sched_h(sched_h: Path) -> None:
    content = sched_h.read_text(encoding="utf-8")

    marker = "/* AYN_THOR_KMI_SAFE_SYSVIPC */"
    if marker in content:
        print("[patch_sysvipc_kmi] include/linux/sched.h already patched.")
        return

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

    content_without = (
        content[: match.start()]
        + "/* sysvsem/sysvshm relocated to end of task_struct for android13-8 KMI safety */"
        + content[match.end() :]
    )

    close_brace_pos = find_task_struct_end(content_without)

    insertion = (
        f"\n\t{marker}\n"
        f"#if defined(CONFIG_SYSVIPC) && !defined(__GENKSYMS__)\n"
        f"\tstruct sysv_sem\t\t\tsysvsem;\n"
        f"\tstruct sysv_shm\t\t\tsysvshm;\n"
        f"#endif\n"
    )

    patched = content_without[:close_brace_pos] + insertion + content_without[close_brace_pos:]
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
