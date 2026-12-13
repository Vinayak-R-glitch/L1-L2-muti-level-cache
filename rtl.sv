module l1d_cache(
    input logic cpu_dreq,cpu_we,reset            //cpu_we=1 for store, 0 for load
    input logic [31:0] cpu_addr,cpu_data,victim_hit,
    input logic[1:0] request_type,     //store_type=00 for word, 01 for halfword, 10 for byte
    output logic cpu_stall,victim_req,l1d_ready,victim_swap,victim_push,
    input logic[127:0] refill_block,
    output logic [31:0] victim_addr,
    output logic [127:0] evict_block,cpu_data
);

typedef logic [127:0] block;
typedef block[1:0] data_set;     //declaring data memory array for cache
set l1d_datamem [0:63];

typedef struct packed {
    logic valid;
    logic dirty;        //declaring tag array for cache
    logic[21:0] tag;
} tagline ;
typedef tagline[1:0] tag_set;
tag_set tag_mem [0:63];

logic[63:0] store_buffer;         //store buffer built into l1d cache
assign store_buffer[63:32]=cpu_addr; assign store_buffer[31:0]=cpu_data;  //contains both data to be written and address


logic [21:0] tag; logic [5:0] set_index; logic [1:0] byteoffset; logic [1:0] wordoffset;
assign tag=cpu_addr[31:10]; assign set_index=cpu_addr[9:4]; assign wordoffset=cpu_addr[3:2]; assign byteoffset=cpu_addr[1:0];
typedef enum {IDLE,CHECK_VC,CHECK_L2,CHECK_MAIN} state;    //define the rest of the states
state current_state;

always_ff@(posedge clk or negedge reset) begin
    if(!reset) begin
        current_state<=IDLE;            //ai mode says reset logic is incomplete look into that something about a done signal and sb_valid signal
        for (int i=0; i<64; i++) begin
            tag_mem[i][1].dirty=1'b0; tagmem[i][0].dirty=1'b0;
            tag_mem[i][1].valid=1'b0; tagmem[i][0].valid=1'b0;
        end

    end 
    else begin
        case(current_state) begin
            IDLE: begin
                if (cpu_req&&(!cpu_we)) begin
                    if (tag_mem[set_index][1].valid==1&&tag_mem[set_index][1].tag==tag)||(tag_mem[set_index][0].valid==1&&tag_mem[set_index][0].tag==tag) begin
                        cpu_data<=(tag_mem[set_index][1].valid==1&&tag_mem[set_index][1].tag==tag)?l1d_datamem[set_index][1][wordoffset*32+:32]:l1d_datamem[set_index][0][wordoffset*32+:32];


                    
                                                        




module victim_cache(
    output logic victim_hit,victim_miss,
    input logic victim_push,victim_swap,victim_req,
    input logic [31:0] victim_addr,
    input logic [127:0] l1d_evicted_block,
    output logic [127:0] victim_evict_l2,victim_refill_l1
    output []
);

