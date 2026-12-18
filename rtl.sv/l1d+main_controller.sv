module l1d_cache(
    input logic clk,reset,
    //cpu side ports
    input logic[31:0] cpu_addr,cpu_addr_from_ex,cpu_data_from_ex, 
    output logic[31:0]cpu_write_data,                    
    input logic [1:0] cpu_store_type,//cpu_store_type=01 for byte,10 for hw, 11 for word

    //victim side ports
    input logic [127:0] victim_block,           
    input logic [29:0] victim_block_tagline,
    output logic [127:0] l1d_evicted_block, 
    output logic [29:0] l1d_evict_addr,
    output logic [27:0] l1d_lookup_addr, 

     //l2 side ports   
    input logic [127:0] l2_read_block_l1d,       
    input logic [29:0] l2_read_block_tagline_l1d,
    output logic [27:0] l2_req_addr_l1d,

    //cpu side signals
    input logic cpu_store_from_ex,cpu_store_from_mem,//from EX STAGE FOR FORWARDING            
    input logic cpu_read_req,  //since cpu_store handles writes, this is only for reads
    input logic cpu_stall_global, //CPU_STALL_GLOBAL=CPU_STALL_L1D||CPU_STALL_L1I
    output logic l1d_hit,cpu_stall_l1d,l1d_ready,   //add more conditions as the rest of the blocks are defined
    //l1d_hit means cache hit, l1d_ready means after a miss, and victim/l2 fetch l1d now is ready with proper return data

    //victim side signals
    input logic victim_hit,    
    output logic l1d_evict_req,victim_req,victim_swap,  /*to request a check*/

    //l2 side signals
    input logic l2_hit_l1d,/*write req incoming from l2*/l2_req_ack_l1d,l2_ready_l1d,
    input logic vicl2wb_buffer_full,
    output logic l2_req_l1d,

    input logic [127:0] snoop_block,
    input logic [29:0] snoop_tagline,         //snoop hit ports
    input logic snoop_hit
);

assign l1d_state=current_state;

typedef logic [127:0] block;
typedef block[1:0] data_set;     //declaring data memory array for cache
data_set l1d_datamem [0:63];

typedef enum {IDLE,CHECK_VC,CHECK_L2,CHECK_MAIN} state;    //define the rest of the states
state current_state;

typedef struct packed {
    logic valid;
    logic dirty;        //declaring tag array for cache
    logic[21:0] tag;
} tagline ;
typedef tagline[1:0] tag_set;
tag_set tag_mem_l1d [0:63];

logic[63:0] store_buffer;         //store buffer built into l1d cache  //contains both data to be written and address
always @(posedge clk) begin
    if (cpu_store_from_ex&&(!cpu_stall_global)) begin
        store_buffer[63:32]<=cpu_addr_from_ex;
        store_buffer[31:0]<=cpu_data_from_ex;
    end
end
      
assign cpu_stall_l1d=(((current_state != IDLE) && !l1d_ready) || ((current_state == IDLE) && cpu_read_req && !l1d_hit));

logic lru_tracker [0:63];  //set structure-- [BLOCK1][BLOCK0], if lru bit for set=1, BLOCK1 is the LRU, else BLOCK 0 is the lru
always_ff@(posedge clk or negedge reset) begin
    if (!reset) begin
        for (int i=0; i<64; i++) begin
            lru_tracker[i]<=1'b0;
        end
    end
    else begin
        if ((current_state!=IDLE&&l1d_ready)||(current_state==IDLE&&l1d_hit&&(cpu_read_req||cpu_store_from_mem)&&(!cpu_stall_global))) begin
            if (current_state!=IDLE) begin lru_tracker[set_index]<=~lru_tracker[set_index]; end
            else begin lru_tracker[set_index]<=hit_w1?1'b0:1'b1; end
        end
    end
end

logic [21:0] tag; logic [5:0] set_index; logic [1:0] byteoffset; logic [1:0] wordoffset;
assign tag=cpu_addr[31:10]; assign set_index=cpu_addr[9:4]; assign wordoffset=cpu_addr[3:2]; assign byteoffset=cpu_addr[1:0];


logic hit_w0, hit_w1;
logic [31:0] word_w0, word_w1;

assign hit_w0  = tag_mem_l1d[set_index][0].valid && (tag_mem_l1d[set_index][0].tag == tag);    //l1 hit conditions
assign hit_w1  = tag_mem_l1d[set_index][1].valid && (tag_mem_l1d[set_index][1].tag == tag);

assign word_w0 = l1d_datamem[set_index][0][wordoffset*32 +: 32];
assign word_w1 = l1d_datamem[set_index][1][wordoffset*32 +: 32];

assign l1d_hit=(hit_w0||hit_w1);  
//assign conditions for cpu_stall based on rest of the blocks as well
assign victim_req=(current_state==CHECK_VC);

assign victim_swap=(victim_req&&victim_hit);

assign l1d_ready=((current_state==IDLE)&&l1d_hit)||((current_state==CHECK_VC)&&(victim_hit))|| //add conditions for every case--l1d hit, l1d miss and victim hit etc, this is the final ready signal

assign l1d_evict_addr=(current_state!=IDLE)?(lru_tracker[set_index]?{tag_mem_l1d[set_index][1],set_index}:{tag_mem_l1d[set_index][0],set_index}):30'b0;
assign l1d_evicted_block=(current_state!=IDLE)?(lru_tracker[set_index]?l1d_datamem[set_index][1]:l1d_datamem[set_index][0]):128'b0;

assign l2_req_l1d=(current_state==CHECK_L2);

logic [23:0] tag_effective;  /*since both writes from the store buffer and write from the other caches happens
happens simultaneously, we need to mask the bits of the incoming blocks from the other cache depending on the type of cache hit,
create teh effective block that can be written into the l1d memory, and then push that into the memory, instead of duplicating the write
cases multiple times in the main state control block*/
logic [127:0] block_used; /*from which source--l1d itself,victim cache,l2/main mem-- from which block arrives*/
logic [31:0] word_used;

always_comb begin            //creates the block to be written into the suitable slot for stores, which require modification of blocks
    block_used=128'b0;
    word_used=32'b0; 
    if ((current_state==IDLE)&&(l1d_hit)&&(cpu_store_from_mem)) begin 
        block_used=hit_w0?l1d_datamem[set_index][0]:l1d_datamem[set_index][1];
    end
    else if ((current_state==CHECK_VC)&&(victim_hit)&&(cpu_store_from_mem)) begin
        block_used=victim_block;
    end
    else if ((current_state==CHECK_L2)&&(l2_hit)&&(cpu_store_from_mem)||(current_state==CHECK_MAIN)&&(cpu_store_from_mem)&&(l2_ready)) begin
        block_used=l2_read_block;
    end
    if (cpu_store_type==2'b11) begin   //words
        block_used[wordoffset*32+:32]=store_buffer[31:0];
    end
    else if (cpu_store_type==2'b10) begin //half-words
        word_used=block_used[wordoffset*32+:32];
        word_used[byteoffset[1]*16+:16]=store_buffer[15:0];
        block_used[wordoffset*32+:32]=word_used;
    end
    else if (cpu_store_type==2'b01) begin  //bytes
        word_used=block_used[wordoffset*32+:32];
        word_used[byteoffset*8+:8]=store_buffer[7:0];
        block_used[wordoffset*32+:32]=word_used;
    end
end

always_comb begin
    cpu_write_data=32'b0;
    if(current_state==IDLE&&cpu_read_req&&l1d_hit) begin cpu_write_data=hit_w0?word_w0:word_w1; end
    else if (current_state==CHECK_VC&&cpu_read_req&&victim_hit) begin
        cpu_write_data=victim_block[wordoffset*32+:32];
    end //define rest


always_ff@(posedge clk or negedge reset) begin
    if(!reset) begin
        current_state<=IDLE;            //ai mode says reset logic is incomplete look into that something about a done signal and sb_valid signal
        for (int i=0; i<64; i++) begin
            tag_mem_l1d[i][1].dirty<=1'b0; tag_mem_l1d[i][0].dirty<=1'b0;
            tag_mem_l1d[i][1].valid<=1'b0; tag_mem_l1d[i][0].valid<=1'b0;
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
                end
                else if (cpu_store_from_mem) begin
                    if (l1d_hit) begin 
                        if (hit_w0) begin l1d_datamem[set_index][0]<=block_used; tag_mem_l1d[set_index][0].dirty<=1'b1; end
                        else begin l1d_datamem[set_index][1]<=block_used; tag_mem_l1d[set_index][1].dirty<=1'b1; end
                    end
                    else begin 
                        current_state<=CHECK_VC;
                        l1d_lookup_addr<=cpu_addr[31:4];
                    end
                end
                else begin current_state<=IDLE; end
            end
                
            CHECK_VC: begin
                if (cpu_read_req) begin
                    if (victim_hit) begin
                        if (lru_tracker[set_index]==1'b1) begin          //dont forget to set valid and dirty bits during writes
                            l1d_datamem[set_index][1]<=victim_block;
                            tag_mem_l1d[set_index][1]<=victim_block_tagline[29:6]; 
                            current_state<=IDLE;
                        end else begin
                            l1d_datamem[set_index][0]<=victim_block;
                            tag_mem_l1d[set_index][0]<=victim_block_tagline[29:6];
                            current_state<=IDLE;
                        end
                    end
                    else begin
                        current_state<=CHECK_L2;
                        l2_req_addr_l1d<=cpu_addr[]


                    