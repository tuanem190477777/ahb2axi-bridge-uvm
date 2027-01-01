typedef enum bit [1:0] {
    TR_IDLE   = 2'b00,
    TR_BUSY   = 2'b01,
    TR_NONSEQ = 2'b10,
    TR_SEQ    = 2'b11
} ahb_trans_e;

typedef enum bit [2:0] {
    BU_SINGLE = 3'd0,
    BU_INCR   = 3'd1,
    BU_WRAP4  = 3'd2,
    BU_INCR4  = 3'd3,
    BU_WRAP8  = 3'd4,
    BU_INCR8  = 3'd5,
    BU_WRAP16 = 3'd6,
    BU_INCR16 = 3'd7
} ahb_burst_e;

// Memory types of HPROT[6:2]
typedef enum {
    MEM_DEVICE_NE,      // 0_0000
    MEM_DEVICE_E,       // 0_0001
    MEM_NON_CACHEABLE,  // 0_0010
    MEM_WRITE_THROUGH,  // 0_x110
    MEM_WRITE_BACK,     // 0_x111
    MEM_ILLEGAL
} ahb_mem_e;

// Reasons for which the bridge must refuse a transfer
typedef enum {
    BAD_NONE,
    BAD_LOCK,
    BAD_SHAREABLE,
    BAD_PROT,
    BAD_SIZE,
    BAD_ALIGN
} ahb_bad_e;

// Address attribute that changes inside a burst
typedef enum {
    VARY_NONE,
    VARY_ALLOC,
    VARY_PRIV,
    VARY_DATA,
    VARY_NONSEC
} ahb_vary_e;

typedef enum {
    EV_RESET,
    EV_ADDR,       // address phase accepted
    EV_DATA,       // first cycle of a write data phase
    EV_BURST_END,  // burst_end seen
    EV_DONE        // data phase completed
} ahb_event_e;

function automatic int ahb_fixed_beats(bit [2:0] burst);
    case (burst)
        BU_WRAP4,  BU_INCR4:  return 4;
        BU_WRAP8,  BU_INCR8:  return 8;
        BU_WRAP16, BU_INCR16: return 16;
        default:              return 1;
    endcase
endfunction

function automatic bit ahb_is_wrap(bit [2:0] burst);
    return burst inside {BU_WRAP4, BU_WRAP8, BU_WRAP16};
endfunction

function automatic ahb_mem_e ahb_mem_type(bit [6:0] prot);
    casez (prot[6:2])
        5'b0_0000: return MEM_DEVICE_NE;
        5'b0_0001: return MEM_DEVICE_E;
        5'b0_0010: return MEM_NON_CACHEABLE;
        5'b0_?110: return MEM_WRITE_THROUGH;
        5'b0_?111: return MEM_WRITE_BACK;
        default:   return MEM_ILLEGAL;
    endcase
endfunction
