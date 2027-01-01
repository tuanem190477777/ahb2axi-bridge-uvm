// One AHB burst, with optional faults and an optional early end
class ahb_burst_item extends uvm_sequence_item;

    `uvm_object_utils(ahb_burst_item)

    rand bit          sel;        // 1: bridge, 0: the other subordinate
    rand bit          write;
    rand ahb_burst_e  burst;
    rand int unsigned length;     // beats, free only for INCR
    rand bit [2:0]    size;
    rand bit [31:0]   addr;
    rand ahb_mem_e    mem;
    rand bit          alloc;      // HPROT[5]
    rand bit          priv;       // HPROT[1]
    rand bit          data_access; // HPROT[0]
    rand bit          nonsec;
    rand bit          cross_4k;   // illegal in AHB, the bridge must split it

    rand ahb_bad_e    bad;
    rand int unsigned bad_beat;
    rand ahb_vary_e   vary;
    rand int unsigned vary_beat;
    rand bit          early_end;  // ended by the interconnect with burst_end
    rand int unsigned end_beat;
    rand bit          end_busy;   // BUSY after the early end
    rand int unsigned end_gap;    // BUSY cycles just before the beat that is ended

    rand bit          stop_on_error;
    rand bit          stray_end;  // burst_end where it must be ignored
    rand int unsigned busy_percent;
    rand int unsigned idle_after;

    constraint c_order {
        solve burst before length;
        solve length, size before addr;
        solve cross_4k before addr;
        solve length before bad_beat, vary_beat, end_beat;
    }

    constraint c_legal {
        size <= 2;
        burst == BU_INCR  -> length inside {[1:20]};
        burst != BU_INCR  -> length == ahb_fixed_beats(burst);
        size == 1 -> addr[0] == 0;
        size == 2 -> addr[1:0] == 0;
        mem != MEM_ILLEGAL;
        cross_4k -> burst inside {BU_INCR4, BU_INCR8, BU_INCR16};
        if (cross_4k)
            (addr % 4096) + (length << size) > 4096;
        else if (!ahb_is_wrap(burst))
            (addr % 1024) + (length << size) <= 1024;
    }

    // Small regions, so that reads often hit written data
    constraint c_region {
        addr[31:14] inside {18'h00000, 18'h12345, 18'h3fffe};
        !cross_4k -> addr[13:0] inside {[14'h0000:14'h00ff], [14'h0f00:14'h0fff]};
    }

    constraint c_position {
        bad_beat  < length;
        vary_beat < length;
        vary != VARY_NONE -> vary_beat > 0;
        end_beat  < length;
        bad == BAD_ALIGN -> size > 0;
        vary == VARY_ALLOC -> mem inside {MEM_WRITE_THROUGH, MEM_WRITE_BACK};
        // Only an incomplete buffered write can be ended by burst_end
        early_end -> sel && write && mem == MEM_WRITE_BACK && length > 1 &&
                     burst != BU_INCR && bad == BAD_NONE && end_beat < length - 1;
    }

    constraint c_usual {
        soft sel == 1;
        soft cross_4k == 0;
        soft bad == BAD_NONE;
        soft vary == VARY_NONE;
        soft early_end == 0;
        soft stray_end == 0;
        soft end_gap == 0;
        soft stop_on_error == 0;
        soft busy_percent == 0;
        soft idle_after dist {0 := 6, [1:3] := 2};
    }

    function new(string name = "ahb_burst_item");
        super.new(name);
    endfunction

    // The bridge collects these bursts before it starts the AXI write
    function bit is_buffered();
        return sel && write && mem == MEM_WRITE_BACK && ahb_fixed_beats(burst) > 1 &&
               !(bad != BAD_NONE && bad_beat == 0);
    endfunction

    function bit [31:0] beat_addr(int i);
        bit [31:0] step  = i << size;
        bit [31:0] bytes = length << size;
        if (ahb_is_wrap(burst))
            return (addr & ~(bytes - 1)) | ((addr + step) & (bytes - 1));
        return addr + step;
    endfunction

    function bit [6:0] base_prot();
        bit [6:0] p = {5'b00000, priv, data_access};
        case (mem)
            MEM_DEVICE_E:      p[2]   = 1'b1;
            MEM_NON_CACHEABLE: p[3]   = 1'b1;
            MEM_WRITE_THROUGH: p[5:2] = {alloc, 3'b110};
            MEM_WRITE_BACK:    p[5:2] = {alloc, 3'b111};
            default: ;
        endcase
        return p;
    endfunction

    function ahb_xfer make_beat(int i);
        ahb_xfer x = ahb_xfer::type_id::create("x");
        x.sel           = sel;
        x.trans         = (i == 0) ? TR_NONSEQ : TR_SEQ;
        x.write         = write;
        x.size          = size;
        x.burst         = burst;
        x.addr          = beat_addr(i);
        x.prot          = base_prot();
        x.nonsec        = nonsec;
        x.stop_on_error = stop_on_error;
        x.last          = (i == length - 1);
        x.data          = $urandom();

        // Write strobes only on the active byte lanes
        case (size)
            0:       x.strb = 4'b0001 << x.addr[1:0];
            1:       x.strb = 4'b0011 << x.addr[1:0];
            default: x.strb = 4'b1111;
        endcase
        if ($urandom_range(1))
            x.strb &= 4'($urandom());

        if (vary != VARY_NONE && i == vary_beat)
            case (vary)
                VARY_ALLOC:  x.prot[5] ^= 1'b1;
                VARY_PRIV:   x.prot[1] ^= 1'b1;
                VARY_DATA:   x.prot[0] ^= 1'b1;
                VARY_NONSEC: x.nonsec  ^= 1'b1;
                default: ;
            endcase

        if (bad != BAD_NONE && i == bad_beat)
            case (bad)
                BAD_LOCK:      x.lock    = 1'b1;
                BAD_SHAREABLE: x.prot[6] = 1'b1;
                BAD_PROT:
                    do x.prot[5:2] = 4'($urandom());
                    while (ahb_mem_type(x.prot) != MEM_ILLEGAL);
                BAD_SIZE:      x.size    = 3'($urandom_range(7, 3));
                BAD_ALIGN:     x.addr   |= (size == 1) ? 1 : $urandom_range(3, 1);
                default: ;
            endcase
        return x;
    endfunction

    function ahb_xfer make_gap(ahb_trans_e kind, ahb_xfer like);
        ahb_xfer x = ahb_xfer::type_id::create("x");
        x.trans = kind;
        if (kind == TR_BUSY) begin
            x.sel    = like.sel;
            x.write  = like.write;
            x.size   = like.size;
            x.burst  = like.burst;
            x.addr   = like.addr;
            x.prot   = like.prot;
            x.nonsec = like.nonsec;
            x.lock   = like.lock;
        end else begin
            // Anything may be on the bus while HTRANS is IDLE
            x.sel   = $urandom_range(1);
            x.write = $urandom_range(1);
            x.addr  = $urandom();
            x.size  = 3'($urandom());
            x.prot  = 7'($urandom());
        end
        x.stop_on_error = like.stop_on_error;
        x.burst_end     = stray_end;
        return x;
    endfunction

    // All address phases of this item, in order
    function void expand(ref ahb_xfer phases[$]);
        ahb_xfer x;
        for (int i = 0; i < length; i++) begin
            x = make_beat(i);
            if (i > 0)
                while ($urandom_range(99) < busy_percent)
                    phases.push_back(make_gap(TR_BUSY, x));
            if (early_end && i == end_beat && i > 0)
                repeat (end_gap)
                    phases.push_back(make_gap(TR_BUSY, x));
            if (early_end && i == end_beat) begin
                x.burst_end = 1'b1;
                x.last      = 1'b1;
            end else if (stray_end && (!is_buffered() || x.last))
                x.burst_end = 1'b1;
            phases.push_back(x);
            if (early_end && i == end_beat) begin
                if (end_busy)
                    phases.push_back(make_gap(TR_BUSY, make_beat(i + 1)));
                break;
            end
        end
        repeat (idle_after)
            phases.push_back(make_gap(TR_IDLE, x));
    endfunction

    virtual function string convert2string();
        return $sformatf("%s %s x%0d size=%0d addr=%08h %s bad=%s@%0d vary=%s@%0d end=%0b@%0d cross_4k=%0b sel=%0b",
                         write ? "WR" : "RD", burst.name(), length, size, addr, mem.name(),
                         bad.name(), bad_beat, vary.name(), vary_beat, early_end, end_beat, cross_4k, sel);
    endfunction

endclass
