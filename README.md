# AHB to AXI4 Bridge Verification

A UVM 1.2 environment that verifies an open-source AHB5 to AXI4 bridge. An AHB manager sends the traffic, and a memory model with random delays and errors answers on AXI4.

The design is [006_AHB2AXI_Bridge](https://github.com/nguyenquanicd/006_AHB2AXI_Bridge) by Nguyen Hung Quan (Apache License 2.0). It uses the FIFO of [002_SyncFIFO](https://github.com/nguyenquanicd/002_SyncFIFO). Both are not part of this repository; `sim/get_rtl.sh` downloads the verified versions. This repository contains the testbench and a one-line suggested fix.

**A defect was found in the design:** a write burst that is ended early can be answered before its last beat is written. See the [bug report](docs/BUG_REPORT.md) for the cause, the fix and a short test that shows it.

## What Is Checked

| Area | Checks |
|---|---|
| Reads and single writes | One AXI transfer for each AHB transfer, address, size, data, strobes |
| Buffered write bursts | INCR and WRAP of 4, 8 and 16 beats become one AXI burst |
| Attributes | HPROT and HNONSEC to AxCACHE and AxPROT |
| Bursts that cannot stay together | Early end, changed attributes, 4 KiB boundary |
| Illegal transfers | Lock, shareable, reserved HPROT, size, alignment: ERROR and no AXI request |
| Responses | SLVERR, DECERR and EXOKAY become a two-cycle ERROR at the right beat |
| AXI rules | VALID and payload stay stable, WLAST, WRAP length, IDs, independent address and data channels |
| Other | AHB wait states, BUSY, a second subordinate on the bus, request latency, reset during traffic |

The [verification plan](docs/VERIFICATION_PLAN.md) links the requirements of the specification to tests, checks and coverage.

## Architecture

```text
bridge_*_test
  sequences
  bridge_env
    ahb_agent                                     axi_agent
      sequencer -> driver -> ahb_if -> DUT -> axi_if <- memory model
      monitor  <------------ ahb_if           axi_if -> monitor
         |                                                 |
         +--> scoreboard (reference model, memory) <-------+
         +--> coverage <-----------------------------------+
  bridge_sva, second AHB subordinate
```

- The AHB driver is pipelined: the next address phase overlaps the current data phase.
- The reference model sees only the AHB pins. It predicts every AXI address and data handshake.
- The scoreboard also checks that the bridge does not answer AHB before the AXI transfer is finished.

## Files

```text
vip/ahb/   ahb_if, burst item, driver, monitor, agent
vip/axi/   axi_if, memory model, monitor, agent
env/       reference model, scoreboard, coverage, environment
seq/       sequences: access, early end, illegal, pairs, random
tests/     base test and seven tests
tb/        tb_top.sv, bridge_sva.sv, ahb_other_sub.sv, reset_if.sv
sim/       get_rtl.sh, early_end_fix.patch, filelist.f, run_xrun.sh, eda_testbench.sv
docs/      VERIFICATION_PLAN.md, BUG_REPORT.md
```

## Tests

| Test | Purpose |
|---|---|
| `bridge_access_test` | All burst types, sizes, memory types and attributes |
| `bridge_end_test` | Early end at every beat, changed attributes, 4 KiB boundary |
| `bridge_late_end_test` | One early end, selected by `+BURST`, `+LAST` and `+BUSY`; shows the defect |
| `bridge_refuse_test` | Illegal transfers, alone and inside bursts |
| `bridge_random_test` | Random bursts, number set by `+NUM_ITEMS=<n>` (600) |
| `bridge_reset_test` | Reset during random traffic |
| `bridge_full_test` | All of the above except `bridge_late_end_test`, in one run (default) |

## Run

With Cadence Xcelium:

```bash
cd sim
bash get_rtl.sh fix          # without "fix": original design, the full test fails
bash run_xrun.sh full 1      # test, seed
bash run_xrun.sh full 1 3 5  # 3 read IDs, 5 write IDs
```

On EDA Playground: select UVM 1.2 and Xcelium, paste `sim/eda_testbench.sv` into `testbench.sv`, upload the other files as tabs, and use the run options `-access +rw -coverage functional +UVM_TESTNAME=bridge_full_test`. Without `-coverage functional` the coverage is reported as 0%.

## Results

Cadence Xcelium 25.03 on EDA Playground, January 1, 2027.

Design with the suggested fix:

| Test | Seed | AHB transfers | AXI writes | AXI reads | UVM errors | Functional coverage |
|---|---:|---:|---:|---:|---:|---:|
| full | 1 | 21303 | 11708 | 5419 | 0 | 100% |
| full | 2 | 21139 | 11778 | 5196 | 0 | 100% |
| full | 3 | 21718 | 11973 | 5417 | 0 | 100% |
| random, 10000 bursts | 7 | 66684 | 32438 | 18494 | 0 | 100% |

The full test passed for the three seeds with 1/1, 8/8 and 3/5 read/write IDs. The random test ran with 1/1. Code coverage was not collected.

Original design: the full test fails at the first early end that meets the defect.

### Injected Faults

Sixteen faults were put into a copy of the fixed RTL, one at a time. The full test failed for each one.

| # | Fault | Found by |
|---:|---|---|
| 1 | AxPROT[2] not inverted | Scoreboard (address) |
| 2 | Allocate bits of reads swapped | Scoreboard (address) |
| 3 | No split at 4 KiB | Scoreboard (address), assertion |
| 4 | WLAST one beat early | Scoreboard (data, answer time) |
| 5 | Error of the first part of a split burst lost | Scoreboard (response) |
| 6 | Error of an earlier single write lost | Scoreboard (response) |
| 7 | EXOKAY on a read not reported | Scoreboard (response) |
| 8 | Early end at the first beat ignored | Scoreboard (answer time) |
| 9 | Burst data waits for the address handshake | Monitor (bus stops) |
| 10 | Halfword alignment not checked | Scoreboard (address) |
| 11 | Change of HNONSEC in a burst not noticed | Scoreboard (address) |
| 12 | Write ID counts one too far | Scoreboard (address) |
| 13 | ERROR with one cycle only | Assertion, scoreboard |
| 14 | HSEL ignored | Assertion, scoreboard |
| 15 | HREADY ignored | Scoreboard (data) |
| 16 | WRAP8 sent as INCR | Scoreboard (address, read data) |
