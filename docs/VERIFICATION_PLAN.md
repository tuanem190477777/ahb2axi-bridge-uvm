# Verification Plan

Design under test: `m_ahb2axi_top`, a 32-bit AHB5 subordinate to AXI4 manager bridge. The requirements (`REQ-...`) come from the specification in the repository of the design. Expected results come from that specification only, never from the RTL.

## Scope

| Area | Status |
|---|---|
| Reads, single writes, buffered write bursts of 4, 8 and 16 beats | Verified |
| Address attributes: HPROT and HNONSEC to AxCACHE and AxPROT | Verified |
| Early end of a burst | Defect found, see the [bug report](BUG_REPORT.md); verified with the suggested fix |
| Changed attributes, 4 KiB split | Verified |
| Refused transfers and AXI error responses | Verified |
| AXI back pressure, channel order, response delay | Verified |
| ID counts 1/1, 8/8 and 3/5 | Verified |
| Reset during traffic | Verified |
| HPROT[3:2] or HSIZE changed inside a buffered burst | Not covered, unclear in the specification |
| ID counts outside 1 to 8 (build error expected) | Not covered |
| Wrong AXI responses (wrong ID, missing RLAST) | Not covered, undefined in the specification |
| A buffered burst that stops without `burst_end` | Not covered, outside the specification |
| Lint, synthesis, timing, code coverage | Not covered |

## Requirements

| Requirement | Meaning | Stimulus | Check |
|---|---|---|---|
| REQ-FUNC-001 | Nothing lost, doubled or changed | All sequences | Scoreboard queues, memory compare on reads |
| REQ-FUNC-002 | Transfers count only with HSEL, HREADY and NONSEQ or SEQ | BUSY, IDLE with random controls, traffic to another subordinate | Unexpected request check |
| REQ-FUNC-003 | One AXI read per AHB read, never ahead | `access_seq` | Scoreboard, `a_ar_single` |
| REQ-FUNC-004 | SINGLE, INCR and all reads give single beats | `access_seq` | Scoreboard |
| REQ-FUNC-005 | Complete buffered burst gives one matching AXI burst | `access_seq`, `end_seq` | Scoreboard (length, type, attributes) |
| REQ-FUNC-006 | Data, strobes and WLAST | All writes | Scoreboard |
| REQ-FUNC-007 | Write errors are reported on the last beat | 30% error responses | Response check |
| REQ-FUNC-008 | Device writes are never merged and wait for the response | `access_seq` | Scoreboard, early answer check |
| REQ-FUNC-009 | An ended burst becomes ordered single writes | `end_seq`: every beat of every burst type; `late_end_seq`; `refuse_seq` | Scoreboard, response check |
| REQ-FUNC-010 | No AXI burst crosses 4 KiB | `end_seq`: every possible position | Scoreboard, `a_aw_page` |
| REQ-RESET-001 | Reset clears everything | `bridge_reset_test` | `a_reset`, scoreboard after reset |
| REQ-ERR-001 | SLVERR, DECERR and EXOKAY become ERROR | Random responses | Response check |
| REQ-ERR-002 | Illegal transfers get a two-cycle ERROR and no AXI request | `refuse_seq`: lock, shareable, reserved HPROT, size, alignment | Scoreboard, `a_error_first`, `a_error_second` |
| REQ-PARAM-001 | IDs rotate after each transaction | ID counts 1/1, 8/8, 3/5 | ID compare |
| REQ-PERF-002 | Request at most six clocks after the address | All sequences | Latency check |
| REQ-PERF-003 | No timeout inside the bridge | Slow memory | Stability assertions |

AXI rules are checked with assertions: VALID and payload stay until READY, no unknown values, no exclusive access, legal wrap lengths. The subordinate can also hold AWREADY until it sees WVALID, or WREADY until it has the address, as AXI4 allows.

## Environment

- The **AHB agent** is a pipelined manager. One item is one burst, with optional faults: an illegal beat, a changed attribute, an early end, BUSY cycles, or `burst_end` at a time when it must be ignored.
- The **AXI agent** is a memory with random READY, delays and error responses.
- The **reference model** turns AHB events into the AXI handshakes that must follow.
- The **scoreboard** compares each handshake, checks that AHB is not answered too early, and keeps its own memory to check read data end to end.
- A small second AHB subordinate adds wait states, so that HREADY can be low while the bridge is selected.

## Coverage

| Group | Content |
|---|---|
| `cg_xfer` | Direction x burst x size, direction x memory type x burst |
| `cg_attr` | Each attribute value for reads and writes |
| `cg_buffered`, `cg_ended`, `cg_varied`, `cg_split` | How a buffered burst ended, after how many beats, which attribute changed, one or two AXI bursts |
| `cg_refused` | Reason x read, write or inside a buffered burst |
| `cg_resp` | Kind of operation x AXI response |
| `cg_pair` | Every two kinds of operation in a row (`pair_seq`) |
| `cg_axi_write`, `cg_axi_read` | Order of address and data, wait time, response delay |
| `cg_id` | Each ID |

## Pass Criteria

- No UVM error and no assertion failure for three seeds and three ID configurations.
- 100% functional coverage in the full test.
- Each fault put into a copy of the RTL makes the full test fail.

## Status

All criteria are met for the design with the suggested fix. The original design fails REQ-FUNC-009. Results are in the [README](../README.md#results).
