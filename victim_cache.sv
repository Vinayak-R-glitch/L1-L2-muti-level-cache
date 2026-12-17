module victim_cache(
    input logic l1d_evict_req,victim_req,victim_swap,
    input logic reset,
    output logic victim_hit,
    output logic [127:0] victim_block,           //l1d side ports
    output logic [29:0] victim_bloc_tagline,
    input logic [127:0] l1d_evicted_block, 
    input logic [29:0] l1_evict_addr,  
    input logic [27:0] l1d_lookup_addr
);

logic [127:0] block_mem [0:3];
typedef struct packed {
    logic valid,
    logic dirty,
    logic [27:0] tag
} tagline;

tagline tag_mem [0:3];

logic way_0hit,way_1hit,way_2hit,way_3hit;
assign way_0hit=(victim_req)&&(tag_mem[0].tag==l1d_lookup_addr);
assign way_1hit=(victim_req)&&(tag_mem[1].tag==l1d_lookup_addr);
assign way_2hit=(victim_req)&&(tag_mem[2].tag==l1d_lookup_addr);
assign way_3hit=(victim_req)&&(tag_mem[3].tag==l1d_lookup_addr);

assign victim_hit= way_0hit||way_1hit||way_2hit||way_3hit;

logic [1:0] recency_stack [0:3];
always @(posedge clk or negedge reset) begin
    if (!reset) begin
        recency_stack[0]<=2'b00; recency_stack[1]<=2'b01; recency_stack[2]<=2'b10; recency_stack[3]<=2'b11;
    end
    else begin




