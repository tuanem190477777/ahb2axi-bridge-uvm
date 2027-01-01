#!/usr/bin/env bash
# Usage: bash run_xrun.sh [access|end|late_end|refuse|random|reset|full] [seed] [read IDs] [write IDs] [more xrun options]
# Example: bash run_xrun.sh random 5 8 3 +NUM_ITEMS=5000
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

TEST="${1:-full}"
SEED="${2:-1}"
RD_IDS="${3:-1}"
WR_IDS="${4:-1}"

xrun -64bit -sv -uvm -uvmhome CDNS-1.2 -access +rw -timescale 1ns/1ps \
  -coverage functional -covoverwrite \
  -svseed "$SEED" -f filelist.f -top tb_top \
  +define+RD_IDS="$RD_IDS" +define+WR_IDS="$WR_IDS" \
  +UVM_TESTNAME="bridge_${TEST}_test" \
  -l "${TEST}_${RD_IDS}_${WR_IDS}_${SEED}.log" "${@:5}"
