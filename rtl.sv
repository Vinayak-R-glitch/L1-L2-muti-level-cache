module l1d_cache(
    //all data ports
    input logic[31:0] cpu_addr,cpu_addr_from_ex,cpu_data_from_ex, //cpu side ports
    output logic[31:0]cpu_write_data,                    
    input logic [1:0] cpu_store_type,//cpu_store_type=00 for byte,01 for hw, 10 for word
    input logic [127:0] victim_block,           //victim side ports
    input logic [29:0] victim_bloc_tagline,
    output logic [127:0] l1d_evicted_block, 
    output logic [29:0] l1_evict_addr,    
    input logic [127:0] l2_read_block,        //l2 side ports
    input logic [29:0] l2_read_block_tagline
    output logic [29:0] l2_req_addr,
    //all control signals
    input logic cpu_store_from_ex,cpu_store_from_mem//from EX STAGE FOR FORWARDING            //cpu side signals
    input logic cpu_read_req, //since cpu_store handles writes, this is only for reads
    output logic l1d_hit,cpu_stall,   //add more conditions as the rest of the blocks are defined
    input logic victim_hit,    //victim side signals
    output logic l1d_evict_req,victim_req,victim_swap,  /*to request a check*/
    input logic l2_hit,/*write req incoming from l2*/l2_req_ack,wb_buffer_full,
    output logic l2_req,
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

logic[63:0] store_buffer;         //store buffer built into l1d cache  //contains both data to be written and address
always @(posedge clk) begin
    if (cpu_store&&(!cpu_stall)) begin
        store_buffer[63:32]<=cpu_addr_from_ex;
        store_buffer[31:0]<=cpu_data_from_ex;
    end
end
      


logic [21:0] tag; logic [5:0] set_index; logic [1:0] byteoffset; logic [1:0] wordoffset;
assign tag=cpu_addr[31:10]; assign set_index=cpu_addr[9:4]; assign wordoffset=cpu_addr[3:2]; assign byteoffset=cpu_addr[1:0];
typedef enum {IDLE,CHECK_VC,CHECK_L2,CHECK_MAIN} state;    //define the rest of the states
state current_state;


logic hit_w0, hit_w1;
logic [31:0] word_w0, word_w1;

assign hit_w0  = tag_mem[set_index][0].valid && (tag_mem[set_index][0].tag == tag);    //l1 hit conditions
assign hit_w1  = tag_mem[set_index][1].valid && (tag_mem[set_index][1].tag == tag);

assign word_w0 = l1d_datamem[set_index][0][wordoffset*32 +: 32];
assign word_w1 = l1d_datamem[set_index][1][wordoffset*32 +: 32];

assign cpu_write_data=hit_w0?word_w0:word_w1;  //return word to cpu

assign l1d_hit=(hit_w0||hit_w1);  
//assign conditions for cpu_stall based on rest of the blocks as well
assign victim_req=(state==CHECK_VC);

always_ff@(posedge clk or negedge reset) begin
    if(!reset) begin
        current_state<=IDLE;            //ai mode says reset logic is incomplete look into that something about a done signal and sb_valid signal
        for (int i=0; i<64; i++) begin
            tag_mem[i][1].dirty=1'b0; tagmem[i][0].dirty=1'b0;
            tag_mem[i][1].valid=1'b0; tagmem[i][0].valid=1'b0;
        end
    end

    else begin
        case(current_state) 
            IDLE: begin
                if (cpu_read_req) begin
                    if (l1d_hit) begin current_state<=IDLE; end
                    else begin
                        current_state<=CHECK_VC;
                    
                    

                    
                                                        




module victim_cache(
    input logic l1d_evict_req,victim_req,victim_swap,
    output logic victim_hit,victim_miss,

    //output logic victim_hit,victim_miss,
    //input logic victim_push,victim_swap,victim_req,
    //input logic [31:0] victim_addr,
    //input logic [127:0] l1d_evicted_block,
    //output logic [127:0] victim_evict_l2,victim_refill_l1
    //output []
);

