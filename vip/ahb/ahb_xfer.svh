// One address phase with its data phase. Used by the driver and the monitor.
class ahb_xfer extends uvm_object;

    `uvm_object_utils(ahb_xfer)

    bit         sel;
    ahb_trans_e trans;
    bit         write;
    bit [2:0]   size;
    bit [2:0]   burst;
    bit [31:0]  addr;
    bit [6:0]   prot;
    bit         nonsec;
    bit         lock;
    bit [31:0]  data;
    bit [3:0]   strb;

    // Driver only
    bit burst_end;      // pulse burst_end in the data phase
    bit stop_on_error;  // drop the rest of the burst after ERROR
    bit last;           // last beat of the burst

    // Monitor only
    bit         resp;
    bit [31:0]  rdata;
    int         waits;

    function new(string name = "ahb_xfer");
        super.new(name);
    endfunction

    function bit is_transfer();
        return trans inside {TR_NONSEQ, TR_SEQ};
    endfunction

    function ahb_bad_e bad_reason();
        if (lock)
            return BAD_LOCK;
        if (prot[6])
            return BAD_SHAREABLE;
        if (ahb_mem_type(prot) == MEM_ILLEGAL)
            return BAD_PROT;
        if (size > 2)
            return BAD_SIZE;
        if ((size == 1 && addr[0]) || (size == 2 && addr[1:0] != 0))
            return BAD_ALIGN;
        return BAD_NONE;
    endfunction

    virtual function string convert2string();
        return $sformatf("%s %s addr=%08h size=%0d burst=%0d prot=%07b ns=%0b lock=%0b data=%08h strb=%04b rdata=%08h resp=%0b waits=%0d",
                         write ? "WR" : "RD", trans.name(), addr, size, burst, prot, nonsec, lock,
                         data, strb, rdata, resp, waits);
    endfunction

endclass
