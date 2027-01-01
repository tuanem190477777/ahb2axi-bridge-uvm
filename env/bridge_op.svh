typedef enum {
    OP_READ,
    OP_WR_SINGLE,   // one AHB beat, one AXI write
    OP_WR_POSTED,   // buffered beat that is answered before the AXI write
    OP_WR_BURST,    // complete buffered burst
    OP_WR_VARIED,   // complete, but an address attribute changed: AXI singles
    OP_WR_ENDED,    // ended by burst_end: AXI singles
    OP_WR_REJECT,   // ended by an illegal beat: AXI singles, then ERROR
    OP_REFUSED      // illegal transfer without buffered beats
} bridge_op_e;

// What one AHB transfer must cause, and what was seen
class bridge_op extends uvm_sequence_item;

    `uvm_object_utils(bridge_op)

    bridge_op_e kind;
    ahb_xfer    x;
    int         beats = 1;      // AHB beats answered by this operation
    int         segments;       // expected AXI write bursts
    int         b_left;         // AXI write responses still missing
    bit         r_left;         // AXI read response still missing
    bit         error;          // any AXI response other than OKAY
    axi_resp_e  resp;           // last AXI response other than OKAY
    bit [31:0]  rdata;
    bit         in_burst;       // came inside a buffered burst
    ahb_vary_e  varied;

    function new(string name = "bridge_op");
        super.new(name);
    endfunction

    function bit expected_resp();
        return kind inside {OP_REFUSED, OP_WR_REJECT} || error;
    endfunction

endclass
