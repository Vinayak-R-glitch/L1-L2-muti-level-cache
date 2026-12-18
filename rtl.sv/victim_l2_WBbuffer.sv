module victim_l2_WBbuffer(
    input logic clk,reset,

    input logic[127:0] victim_evict_block,    //victim side ports
    input logic [29:0] victim_evict_tagline,
    output logic wb_buffer_full,victim_evict_ack,
    input logic victim_evict_req,

    output logic [127:0] vicl2wb_buffer_evict_block,
    output logic [29:0] vicl2wb_buffer_evict_tagline,  //l2 side ports
    output logic l2_evict_req,                 
    input logic l2_arbit_grant,

    input logic snoop_req, 
    input logic [27:0] snoop_addr,
    output logic [127:0] snoop_block,          //SNOOPING IS OFFICIALLY AN L2 FUNCTION, L2 RECEIVES AN ARBITRATD REQUEST, CHECKS WB BUFFER FIRST, THEN CHECKS L2 ITSELF AND THEN CHECKS MAIN MEMORY
    output logic [29:0] snoop_tagline,         //snoop hit ports
    output logic snoop_hit
);

typedef struct packed {
    logic entry_valid,   //checks if the slot has a value or not, is set upon a write and reset on a read
    logic [29:0] tagline_buffer,
    logic [127:0] block_buffer
}buffer_entry;

buffer_entry buffer_mem [0:3];
logic [1:0] wr_ptr,rd_ptr;

assign wb_buffer_full=(buffer_mem[0].entry_valid)&&(buffer_mem[1].entry_valid)&&(buffer_mem[2].entry_valid)&&(buffer_mem[3].entry_valid);
logic entry0hit,entry1hit,entry2hit,entry3hit;
assign entry0hit=snoop_req&&(buffer_entry[0].tagline_buffer[29]==1'b1)&&(snoop_addr==buffer_entry[0].tagline_buffer[27:0]);//snoop requested&&tag valid && address match
assign entry1hit=snoop_req&&(buffer_entry[1].tagline_buffer[29]==1'b1)&&(snoop_addr==buffer_entry[1].tagline_buffer[27:0]);
assign entry2hit=snoop_req&&(buffer_entry[2].tagline_buffer[29]==1'b1)&&(snoop_addr==buffer_entry[2].tagline_buffer[27:0]);
assign entry3hit=snoop_req&&(buffer_entry[3].tagline_buffer[29]==1'b1)&&(snoop_addr==buffer_entry[3].tagline_buffer[27:0]);
assign snoop_hit=(entry0hit||entry1hit||entry2hit||entry3hit);


