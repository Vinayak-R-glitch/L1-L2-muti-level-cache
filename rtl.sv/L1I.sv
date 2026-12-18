module l1i_cache(
    input logic clk, reset,

    input logic [31:0] cpu_pc,   //cpu-side ports
    output logic [31:0] cpu_instr,

    input logic cpu_req,cpu_stall_global,
    output logic l1i_hit,l1i_ready,cpu_stall_l1i,   //cpu side signals

    output logic l2_req_l1i,
    input logic l2_req_ack_l1i,l2_hit_l1i,l2_ready_l1i

    output logic [27:0] l2_req_addr,
    input logic [127:0] l2_read_block_l1d,       
    input logic [29:0] l2_read_block_tagline_l1d
);