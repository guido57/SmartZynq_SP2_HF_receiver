`timescale 1ns/1ps
module tb_dual_shared_ssb_demod;
 reg clk=0;always #3.90625 clk=~clk;
 reg in_valid=0;reg [3:0] in_channel=0;reg signed [23:0] in_i=0,in_q=0;
 wire valid,overrun;wire [3:0] channel;wire signed [23:0] usb,lsb;
 dual_shared_ssb_demod_bd dut(.clk(clk),.in_valid(in_valid),.in_channel(in_channel),
  .in_i(in_i),.in_q(in_q),.out_valid(valid),.out_channel(channel),
  .usb_audio(usb),.lsb_audio(lsb),.overrun(overrun));
 reg [23:0] vi[0:4159],vq[0:4159],eu[0:2127],el[0:2127];
 integer count[0:15];integer n,ch,idx;reg test_passed=0;
 always @(posedge clk)begin
  #1;
  if(overrun)$fatal(1,"Unexpected demodulator overrun");
  if(valid)begin
   if(count[channel]>=133)$fatal(1,"Extra output channel %d",channel);
   idx=channel*133+count[channel];
   if(usb!==eu[idx] || lsb!==el[idx])
    $fatal(1,"SSB mismatch channel %d sample %d USB %d/%d LSB %d/%d",channel,count[channel],usb,$signed(eu[idx]),lsb,$signed(el[idx]));
   count[channel]=count[channel]+1;
  end
 end
 initial begin
  for(ch=0;ch<16;ch=ch+1)count[ch]=0;
  $readmemh("ssb_input_i.mem",vi);$readmemh("ssb_input_q.mem",vq);
  $readmemh("ssb_expected_usb.mem",eu);$readmemh("ssb_expected_lsb.mem",el);
  for(n=0;n<260;n=n+1)begin
   for(ch=0;ch<16;ch=ch+1)begin
    @(negedge clk);in_valid=1;in_channel=ch;in_i=vi[n*16+ch];in_q=vq[n*16+ch];
   end
   @(negedge clk);in_valid=0;
   repeat(15983)@(negedge clk);
  end
  repeat(10000)@(negedge clk);
  for(ch=0;ch<16;ch=ch+1)if(count[ch]!=133)$fatal(1,"Missing output channel %d count %d",ch,count[ch]);
  $display("PASS: 16 channels, 2128 USB/LSB sample pairs match independent convolution");
  test_passed=1;#1;$finish;
 end
 initial begin #35000000;$fatal(1,"Simulation timeout");end
endmodule
