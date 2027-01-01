// One handshake on one AXI channel. Also used for expected handshakes.
class axi_event extends uvm_sequence_item;

    `uvm_object_utils(axi_event)

    axi_channel_e channel;
    bit [2:0]     id;
    bit [31:0]    addr;
    bit [7:0]     len;
    bit [2:0]     size;
    bit [1:0]     burst;
    bit           lock;
    bit [3:0]     cache;
    bit [2:0]     prot;
    bit [31:0]    data;
    bit [3:0]     strb;
    bit           last;
    axi_resp_e    resp;
    longint       valid_cycle;  // first clock with VALID
    longint       cycle;        // clock of the handshake

    function new(string name = "axi_event");
        super.new(name);
    endfunction

    virtual function string convert2string();
        case (channel)
            CH_AW, CH_AR: return $sformatf("%s id=%0d addr=%08h len=%0d size=%0d burst=%0d lock=%0b cache=%04b prot=%03b",
                                           channel.name(), id, addr, len, size, burst, lock, cache, prot);
            CH_W:         return $sformatf("CH_W data=%08h strb=%04b last=%0b", data, strb, last);
            CH_B:         return $sformatf("CH_B id=%0d resp=%s", id, resp.name());
            default:      return $sformatf("CH_R id=%0d data=%08h resp=%s last=%0b", id, data, resp.name(), last);
        endcase
    endfunction

endclass
