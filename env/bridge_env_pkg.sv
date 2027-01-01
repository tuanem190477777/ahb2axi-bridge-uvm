`timescale 1ns/1ps

package bridge_env_pkg;

    import uvm_pkg::*;
    import ahb_pkg::*;
    import axi_pkg::*;
    `include "uvm_macros.svh"

    `include "bridge_cfg.svh"
    `include "bridge_op.svh"
    `include "bridge_ref_model.svh"
    `include "bridge_scoreboard.svh"
    `include "bridge_coverage.svh"
    `include "bridge_env.svh"

endpackage
