module victim_cache(
    input logic clk,reset,

    input logic l1d_evict_req,victim_req,victim_swap,
    input logic reset,
    output logic victim_hit,
    output logic [127:0] victim_block,           //l1d side ports
    output logic [29:0] victim_block_tagline,
    input logic [127:0] l1d_evicted_block, 
    input logic [29:0] l1d_evict_addr,  
    input logic [27:0] l1d_lookup_addr

    output logic[127:0] victim_evict_block,    //wb buffer side ports
    output logic [29:0] victim_evict_tagline,
    input logic vicl2wb_buffer_full,victim_evict_ack,
    output logic victim_evict_req,
);

logic [127:0] block_mem [0:3];
typedef struct packed {
    logic valid,
    logic dirty,
    logic [27:0] tag
} tagline;

tagline tag_mem_victim [0:3];

logic [1:0] target_way; //determines which way got  hit for doing recency stack operation
assign target_way[0]=(way_1hit||way_3hit)?1'b1:1'b0;
assign target_way[1]=(way_2hit||way_3hit)?1'b1:1'b0;

logic way_0hit,way_1hit,way_2hit,way_3hit;
assign way_0hit=(victim_req)&&(tag_mem_victim[0].valid==1'b1)&&(tag_mem_victim[0].tag==l1d_lookup_addr);
assign way_1hit=(victim_req)&&(tag_mem_victim[1].valid==1'b1)&&(tag_mem_victim[1].tag==l1d_lookup_addr);
assign way_2hit=(victim_req)&&(tag_mem_victim[2].valid==1'b1)&&(tag_mem_victim[2].tag==l1d_lookup_addr);
assign way_3hit=(victim_req)&&(tag_mem_victim[3].valid==1'b1)&&(tag_mem_victim[3].tag==l1d_lookup_addr);

assign victim_hit= way_0hit||way_1hit||way_2hit||way_3hit;

always_comb begin
    victim_block='0;
    victim_block_tagline='0;
    if (way_0hit) begin victim_block=block_mem[0]; victim_block_tagline=tag_mem_victim[0]; end
    else if (way_1hit) begin victim_block=block_mem[1]; victim_block_tagline=tag_mem_victim[1]; end
    else if (way_2hit) begin victim_block=block_mem[2]; victim_block_tagline=tag_mem_victim[2]; end
    else if (way_3hit) begin victim_block=block_mem[3]; victim_block_tagline=tag_mem_victim[3]; end
end

logic [1:0] recency_stack [0:3]; 

always_ff @(posedge clk or negedge reset) begin   //recency stack logic
    if (!reset) begin
        recency_stack[0]<=2'b00; recency_stack[1]<=2'b01; recency_stack[2]<=2'b10; recency_stack[3]<=2'b11;
    end
    elseif (l1d_evict_req) begin
        recency_stack[0]<=recency_stack[3]; recency_stack[1]<=recency_stack[0];
        recency_stack[2]<=recency_stack[1]; recency_stack[3]<=recency_stack[2];
    end
    else if (victim_swap) begin
        if (target_way==recency_stack[0]) begin end
        else if (target_way==recency_stack[1]) begin
            recency_stack[1]<=recency_stack[0];
            recency_stack[0]<=target_way;
        end
        else if(target_way==recency_stack[2]) begin
            recency_stack[2]<=recency_stack[1]; recency_stack[1]<=recency_stack[0];
            recency_stack[0]<=target_way;
        end
        else begin
            recency_stack[3]<=recency_stack[2]; recency_stack[2]<=recency_stack[1];
            recency_stack[1]<=recency_stack[0]; recency_stack[0]<=target_way;
        end
    end
end

always_ff(@posedge clk or negedge reset) begin
    if (!reset) begin
        for (int i; i<4; i++) begin
            tag_mem_victim[i].tag<=28'b0; tag_mem_victim.valid<=1'b0;
        end
    end
    else if(victim_swap) begin
            block_mem[target_way]<=l1d_evicted_block;
            tag_mem_victim[target_way]<=l1d_evict_addr;
    end







