`timescale 1ns/1ps

package bridge_seq_pkg;

    import uvm_pkg::*;
    import ahb_pkg::*;
    import axi_pkg::*;
    import bridge_env_pkg::*;
    `include "uvm_macros.svh"

    `include "bridge_base_seq.svh"
    `include "bridge_access_seq.svh"
    `include "bridge_end_seq.svh"
    `include "bridge_late_end_seq.svh"
    `include "bridge_pair_seq.svh"
    `include "bridge_refuse_seq.svh"
    `include "bridge_random_seq.svh"

endpackage
