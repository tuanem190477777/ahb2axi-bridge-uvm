# Bug Report: Early End of a Buffered Burst

| Item | Value |
|---|---|
| Design | `006_AHB2AXI_Bridge`, commit `1255d0370dcff9a3a65349274675da3932391a88` |
| File | `rtl/m_ahb2axi_ctrl.sv`, state `ENUM_ST_WR_CAPTURE` |
| Requirement | REQ-FUNC-009: after `i_ahb_burst_end`, all accepted beats are written as single writes, and the pending beat is answered after all write responses |
| Found by | `bridge_end_test`, seed 1 |
| Status | The original design fails. With the suggested fix, all tests pass |

## Symptom

A fixed write burst is ended with `i_ahb_burst_end`. The bridge answers the last accepted beat with OKAY before this beat is written to AXI. The beat is written later as a separate write, so its error response would be lost for the manager. The extra response then shifts the answers of the following transfers, and in the longer test the bus stops.

Example, WRAP4 from address `0x24`, ended at the third beat:

| Time | Event |
|---|---|
| 1695 ns | AXI response for `0x24` |
| 1735 ns | AXI response for `0x28` |
| 1765 ns | AHB OKAY for the beat at `0x2C`, no AXI write for it yet |
| 1785 ns | AXI write for `0x2C` |
| 1795 ns | AXI response for `0x2C`, no AHB transfer waits for it |

## When It Happens

`bridge_late_end_test` sends one burst and reads the words back. INCR4 and WRAP4 give the same result:

| Ended at | No BUSY before this beat | 1 or 2 BUSY cycles before it |
|---|---|---|
| First beat | Pass | Pass |
| Second beat | Pass | **Fail** |
| Third beat | **Fail** | **Fail** |

## Cause

The address of an accepted beat goes through the command FIFO. `o_empty` of this FIFO is a register, so the address becomes visible one clock late. When `i_ahb_burst_end` comes in the first data cycle and the earlier addresses are already taken out, the FIFO still looks empty. The controller sees no address to take and enough data for the beats it knows, so it starts the single writes without the last beat.

## Suggested Fix

`reg_in_burst_count` already holds the number of accepted beats. The controller must wait until it has taken all of them:

```diff
         end else if ((reg_burst_term_seen | w_cap_stop) & ~w_cap_pop &
+                     (reg_burst_count >= reg_in_burst_count) &
                      (reg_data_count >= reg_burst_count)) begin
```

The change is in [`sim/early_end_fix.patch`](../sim/early_end_fix.patch). All 18 cases of the table and the full regression pass with it. The author of the design has not reviewed it.

## Reproduce

```bash
cd sim
bash get_rtl.sh                                       # original design
bash run_xrun.sh late_end 1 1 1 +BURST=3 +LAST=2 +BUSY=0   # fails
bash get_rtl.sh fix                                   # with the patch
bash run_xrun.sh late_end 1 1 1 +BURST=3 +LAST=2 +BUSY=0   # passes
```
