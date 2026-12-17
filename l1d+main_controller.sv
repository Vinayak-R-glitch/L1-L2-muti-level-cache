module l1d_cache(
    //cpu side ports
    input logic[31:0] cpu_addr,cpu_addr_from_ex,cpu_data_from_ex, 
    output logic[31:0]cpu_write_data,                    
    input logic [1:0] cpu_store_type,//cpu_store_type=00 for byte,01 for hw, 10 for word

    //victim side ports
    input logic [127:0] victim_block,           
    input logic [29:0] victim_bloc_tagline,
    output logic [127:0] l1d_evicted_block, 
    output logic [29:0] l1_evict_addr,
    output logic [27:0] l1d_lookup_addr, 

     //l2 side ports   
    input logic [127:0] l2_read_block,       
    input logic [29:0] l2_read_block_tagline
    output logic [29:0] l2_req_addr,

    //cpu side signals
    input logic cpu_store_from_ex,cpu_store_from_mem//from EX STAGE FOR FORWARDING            
    input logic cpu_read_req,  //since cpu_store handles writes, this is only for reads
    input logic cpu_stall_global //CPU_STALL_GLOBAL=CPU_STALL_L1D||CPU_STALL_L1I
    output logic l1d_hit,cpu_stall_l1d,l1d_ready   //add more conditions as the rest of the blocks are defined
    //l1d_hit means cache hit, l1d_ready means after a miss, and victim/l2 fetch l1d now is ready with proper return data

    //victim side signals
    input logic victim_hit,    
    output logic l1d_evict_req,victim_req,victim_swap,  /*to request a check*/

    //l2 side signals
    input logic l2_hit,/*write req incoming from l2*/l2_req_ack,wb_buffer_full,
    output logic l2_req,
);

assign l1d_state=current_state;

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
      
assign cpu_stall_l1d=(((state != IDLE) && !l1d_ready) || ((state == IDLE) && cpu_read_req && !l1dhit));

logic lru_tracker [0:63];  //set structure-- [BLOCK1][BLOCK0], if lru bit for set=1, BLOCK1 is the LRU, else BLOCK 0 is the lru
always@(posedge clk or negedege reset) begin
    if (!reset) begin
        for (int i=0; i<64; i++) begin
            lru[i]<=1'b0;
        end
    end
    else begin
        if ((state!=IDLE&&l1d_ready)||(state==IDLE&&l1d_hit&&cpu_read_req&&(!cpu_stall_global))) begin
            if (state!=IDLE) begin lru[set_index]<=~lru[set_index]; end
            else begin lru[set_index]<=way_1hit?1'b0:1'b1; end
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
                        l1d_lookup_addr<=cpu_addr[31:4];
                    end
                
            CHECK_VC: begin
                if victim_hit==1'b1 begin

                    