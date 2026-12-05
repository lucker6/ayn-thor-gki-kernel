#!/usr/bin/env bash
# Download a pinned AOSP Clang prebuilt into <dest> with fast streaming extraction
# and pruning of non-kernel host tools/runtimes so CI cache restore stays ~450 MB.
# Usage: fetch_toolchain.sh <clang-version e.g. r639965> <dest-dir>
set -euo pipefail

VER="${1:?clang version, e.g. r450784e}"
DEST="${2:?destination directory}"
VER="${VER#clang-}"

BASE="https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive"
# Commits are immutable, so pinning by commit pins the content.
case "$VER" in
  r450784e) COMMIT=9f759dee5cdc5f85d076c642a192f6a9232f7058 ;; # master-kernel-build-2022, Clang 14.0.7 (ACK android13-5.15 default)
  r547379|r584948|r584948b|r596125|r614150|r639965)
            COMMIT=7c8085dabc9b27aa9d9d1b7bcd0879d931255096 ;; # main-kernel-2027
  *) echo "ERROR: clang-$VER is not in the pinned list" >&2; exit 1 ;;
esac

mkdir -p "$DEST"
URL="${BASE}/${COMMIT}/clang-${VER}.tar.gz"
echo "Fetching ${URL} (streaming extract)"
DECOMP="gzip -dc"
command -v pigz >/dev/null 2>&1 && DECOMP="pigz -dc"

for attempt in 1 2 3 4 5; do
  rm -rf "${DEST:?}"/*
  if curl -fsSL --retry 4 --retry-all-errors --retry-delay 5 "$URL" | $DECOMP | tar -xf - -C "$DEST"; then
    break
  fi
  echo "Attempt ${attempt} failed, retrying..." >&2
  [ "$attempt" -lt 5 ] || exit 1
  sleep 10
done

# Strip unused IDE/debugger/userspace-sanitizer assets (never touch clang, lld, llvm-*, lib/*.so*, clang/*/include).
rm -rf \
  "$DEST/share" \
  "$DEST/python3" \
  "$DEST/runtimes_ndk_cxx" \
  "$DEST/bin/clang-tidy" \
  "$DEST/bin/clangd" \
  "$DEST/bin/clang-format" \
  "$DEST/bin/clang-doc" \
  "$DEST/bin/clang-query" \
  "$DEST/bin/clang-rename" \
  "$DEST/bin/git-clang-format" \
  "$DEST/bin/scan-"* \
  "$DEST/bin/lldb"* \
  "$DEST/lib/clang/"*/lib/linux/*san* \
  "$DEST/lib/clang/"*/lib/linux/*fuzzer* \
  "$DEST/lib/clang/"*/lib/linux/*profile* \
  "$DEST/lib/clang/"*/lib/linux/*scudo* \
  2>/dev/null || true

du -sh "$DEST"
"${DEST}/bin/clang" --version | head -1
"${DEST}/bin/ld.lld" --version | head -1
