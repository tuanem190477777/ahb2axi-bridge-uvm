typedef enum bit [1:0] {
    AXI_FIXED = 2'b00,
    AXI_INCR  = 2'b01,
    AXI_WRAP  = 2'b10
} axi_burst_e;

typedef enum bit [1:0] {
    RESP_OKAY   = 2'b00,
    RESP_EXOKAY = 2'b01,
    RESP_SLVERR = 2'b10,
    RESP_DECERR = 2'b11
} axi_resp_e;

typedef enum { CH_AW, CH_W, CH_B, CH_AR, CH_R } axi_channel_e;

// Dependency between the two write channels that a subordinate may have
typedef enum {
    ORDER_FREE,
    ORDER_AW_WAITS_W,  // AWREADY only after WVALID
    ORDER_W_WAITS_AW   // WREADY only after the address
} axi_order_e;
