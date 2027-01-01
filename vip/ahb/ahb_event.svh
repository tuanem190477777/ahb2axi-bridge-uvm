// What the monitor reports, in bus order
class ahb_event extends uvm_sequence_item;

    `uvm_object_utils(ahb_event)

    ahb_event_e kind;
    ahb_xfer    x;      // null for EV_RESET and for burst_end without a data phase
    longint     cycle;

    function new(string name = "ahb_event");
        super.new(name);
    endfunction

endclass
