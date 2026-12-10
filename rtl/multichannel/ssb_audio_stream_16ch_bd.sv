// Four-byte tagged records: PCM low, PCM high, channel (0..15), marker A8.
// One consumer must demultiplex read_8; this is NOT the mono PCM protocol.
module ssb_audio_stream_16ch_bd(
 input wire clk128,bus_clk,locked,audio_valid,
 input wire signed [15:0] audio_out,
 input wire [3:0] audio_channel,
 input wire stream_open,rden,
 output reg [7:0] data=0,
 output wire empty,
 output reg overflow=0
);
 (* ASYNC_REG="TRUE" *) reg sopen_meta=0,sopen_sync=0;
 reg [7:0] settled[0:15];
 integer c;
 initial for(c=0;c<16;c=c+1)settled[c]=0;
 always @(posedge clk128)begin
  sopen_meta<=stream_open;sopen_sync<=sopen_meta;
  if(!sopen_sync)for(c=0;c<16;c=c+1)settled[c]<=0;
  else if(audio_valid && settled[audio_channel]<192)settled[audio_channel]<=settled[audio_channel]+1'b1;
 end
 wire full,fifo_empty,wr_busy,rd_busy;
 wire [31:0] fifo_data;
 reg [1:0] byte_index=0;
 assign empty=!stream_open || rd_busy || fifo_empty;
 wire accept=audio_valid && sopen_sync && settled[audio_channel]==192;
 always @(posedge clk128)begin
  if(!sopen_sync)overflow<=0;
  else if(accept && full && !wr_busy)overflow<=1;
 end
 xpm_fifo_async #(.FIFO_MEMORY_TYPE("block"),.FIFO_WRITE_DEPTH(4096),
 .WRITE_DATA_WIDTH(32),.READ_DATA_WIDTH(32),.READ_MODE("fwft"),.FIFO_READ_LATENCY(0),
 .CDC_SYNC_STAGES(2),.DOUT_RESET_VALUE("0"),.ECC_MODE("no_ecc"),.USE_ADV_FEATURES("0000"),
 .WR_DATA_COUNT_WIDTH(13),.RD_DATA_COUNT_WIDTH(13)) samples(
 .rst(!locked || !sopen_sync),.wr_clk(clk128),.wr_en(accept && !full && !wr_busy),
 .din({8'ha8,4'b0,audio_channel,audio_out}),.full(full),.wr_rst_busy(wr_busy),
 .rd_clk(bus_clk),.rd_en(rden && !empty && byte_index==3),.dout(fifo_data),
 .empty(fifo_empty),.rd_rst_busy(rd_busy),.sleep(1'b0),.injectsbiterr(1'b0),.injectdbiterr(1'b0));
 always @(posedge bus_clk)begin
  if(!stream_open || rd_busy)byte_index<=0;
  else if(rden && !empty)begin data<=fifo_data[byte_index*8 +: 8];byte_index<=byte_index+1'b1;end
 end
endmodule
