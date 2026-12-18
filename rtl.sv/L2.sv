module L2_cache(
    input clk, reset,

    output logic [127:0] l2_read_block_l1d,               //l1d interfacing
    output logic [29:0] l2_read_block_tagline_l1d,        //l2_req_l1d--block request from l1d in check_l2 state
    input logic [27:0] l2_req_addr_l1d,                   //l2_req_addr_l1d--block address for checking within l2 sent by l1d
    output logic l2_hit_l1d,l2_req_ack_l1d,l2_ready_l1d,  //l2_hit--block has been found, l2_ready--all operations finished, ready for final transaction
    input logic l2_req_l1d,                               //l2_req_ack--l1d request acknowledge, needed for arbitration

    input logic l2_req_l1i,
    output logic l2_req_ack_l1i,l2_hit_l1i,l2_ready_l1i
    input logic [27:0] l2_req_addr,                         //l1i interfacing
    output logic [127:0] l2_read_block_l1d,       
    output logic [29:0] l2_read_block_tagline_l1d

    input logic [127:0] vicl2wb_buffer_evict_block,
    input logic [29:0] vicl2wb_buffer_evict_tagline,  //l2 side ports
    input logic l2_evict_req,                 
    output logic l2_arbit_grant

    //declare main memory and l2-main wb buffer ports
);

typedef enum{IDLE,L1D_SERVICE,L1I_SERVICE,WB_BUFFER_SERVICE,CHECK_MAIN} state;
typedef struct packed {
    logic valid,
    logic dirty,
    logic [20:0] tag
} tagline;
typedef tagline [3:0] tag_set;
tag_set tag_mem_l2 [0:127];

typedef logic [127:0] block;
typedef block [3:0] block_set;
block_set l2_datamem [0:127];

state l2_state;