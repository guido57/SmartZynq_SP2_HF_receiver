`timescale 1ns/1ps
module tb_ssb_8ch_stream;
 reg clk128=0,bus_clk=0;always #3.90625 clk128=~clk128;always #5 bus_clk=~bus_clk;
 reg locked=0,audio_valid=0,stream_open=0,rden=0,drain=0;
 reg signed [15:0] audio_out=0;
 reg [2:0] audio_channel=0;
 wire [7:0] data;
 wire empty,overflow;
 reg test_passed=0;
 ssb_audio_stream_8ch_bd dut(.*);
 reg [31:0] expected[0:8191];
 integer wp=0,bp=0,bc=0;
 reg [7:0] want;
 always @(posedge clk128)if(dut.accept && !dut.full && !dut.wr_busy)begin
  expected[wp]={8'ha8,5'b0,audio_channel,audio_out};wp=wp+1;
 end
 always @(negedge bus_clk)begin bc=bc+1;if(drain)rden=(bc%7!=0 && bc%13!=0);end
 always @(posedge bus_clk)if(rden && !empty)begin
  if(bp/4>=wp)$fatal(1,"Unexpected stream byte");
  want=expected[bp/4][(bp%4)*8 +: 8];
  #1;if(data!==want)$fatal(1,"Tagged stream mismatch byte=%d got=%h expected=%h",bp,data,want);
  bp=bp+1;
 end
 task send(input integer frames,input integer gap);
  integer n,c;
  begin
   for(n=0;n<frames;n=n+1)for(c=0;c<8;c=c+1)begin
    @(negedge clk128);audio_valid=1;audio_channel=c;audio_out=(n%2?-1:1)*(n*23+c);
    @(negedge clk128);audio_valid=0;repeat(gap)@(negedge clk128);
   end
  end
 endtask
 task closed;
  begin
   @(negedge bus_clk);stream_open=0;drain=0;rden=0;
   repeat(40)@(negedge clk128);wp=0;bp=0;
  end
 endtask
 task opened;
  begin
   stream_open=1;repeat(40)@(negedge clk128);
   while(dut.wr_busy!==0 || dut.rd_busy!==0)@(negedge clk128);
  end
 endtask
 initial begin
  #100;locked=1;opened();drain=1;send(800,48);
  wait(bp==wp*4);if(wp!=(800-192)*8 || overflow)$fatal(1,"Startup settling/count/overflow mismatch");closed();
  opened();send(193,2);@(negedge bus_clk);rden=1;
  @(posedge bus_clk);#2;@(negedge bus_clk);rden=0;
  if(bp!=1)$fatal(1,"Partial record close test failed");closed();
  opened();drain=1;send(200,48);wait(bp==256);if(overflow)$fatal(1,"Reopen overflow");closed();
  opened();send(800,0);repeat(10)@(negedge clk128);
  if(!overflow)$fatal(1,"Overflow was not flagged");closed();if(overflow)$fatal(1,"Close failed to clear overflow");
  $display("PASS: 8-channel PCM/tag/marker bytes, settling per channel, async FIFO wrap, backpressure, partial-record reopen, overflow detection");
  test_passed=1;#1;$finish;
 end
 initial begin #5000000;$fatal(1,"Stream timeout wp=%d bp=%d",wp,bp);end
endmodule
