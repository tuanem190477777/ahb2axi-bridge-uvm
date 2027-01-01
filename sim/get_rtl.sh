#!/usr/bin/env bash
# Downloads the design under test at the verified commits into ../rtl.
# Usage: bash get_rtl.sh [fix]     fix: also apply early_end_fix.patch
# Author of the RTL: Nguyen Hung Quan (nguyenquanicd), Apache-2.0.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

BASE="https://github.com/nguyenquanicd"

# fetch <repository> <commit>
fetch() {
  local tmp
  tmp="$(mktemp -d)"
  git -C "$tmp" init -q
  git -C "$tmp" fetch -q --depth 1 "$BASE/$1" "$2"
  git -C "$tmp" -c core.autocrlf=false checkout -q FETCH_HEAD
  mkdir -p ../rtl
  cp "$tmp"/rtl/*.sv ../rtl/
  cp "$tmp/LICENSE" "../rtl/LICENSE_$1"
  rm -rf "$tmp"
  echo "$1 @ $2"
}

fetch 006_AHB2AXI_Bridge 1255d0370dcff9a3a65349274675da3932391a88
fetch 002_SyncFIFO       f7ec0257017fea733d7949adeb65a84612f8187b

if [ "${1:-}" = "fix" ]; then
  cd ..
  patch -p1 < sim/early_end_fix.patch
  echo "early_end_fix.patch applied"
fi
