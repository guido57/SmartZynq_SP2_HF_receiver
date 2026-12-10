`timescale 1ns/1ps
module tb_ssb_8ch_gains;
 reg clk128=0;always #3.90625 clk128=~clk128;
 reg in_valid=0;
 reg [2:0] in_channel=0;
 reg signed [23:0] in_i=0,in_q=0,usb_audio=0,lsb_audio=0;
 wire [31:0] pg,ag;
 wire [7:0] lsb_modes=8'haa;
 wire signed [23:0] out_i,out_q;
 wire signed [15:0] audio_out;
 wire pv,av,clip,audio_clip;
 wire [2:0] pch,clip_channel,ach;
 reg test_passed=0;
 for(genvar c=0;c<8;c=c+1)begin
  assign pg[c*4 +: 4]=c%4;assign ag[c*4 +: 4]=c%5;
 end
 ssb_post_gain_8ch_bd post(.clk128(clk128),.in_valid(in_valid),.in_channel(in_channel),
 .in_i(in_i),.in_q(in_q),.gain_shifts(pg),.out_i(out_i),.out_q(out_q),.out_valid(pv),
 .clip(clip),.clip_channel(clip_channel),.out_channel(pch));
 ssb_audio_gain_8ch_bd audio(.clk128(clk128),.in_valid(in_valid),.in_channel(in_channel),
 .usb_audio(usb_audio),.lsb_audio(lsb_audio),.gain_shifts(ag),.lsb_modes(lsb_modes),
 .audio_out(audio_out),.out_valid(av),.audio_clip(audio_clip),.out_channel(ach));
 reg signed [23:0] want_i[0:1023],want_q[0:1023];
 reg signed [15:0] want_audio[0:1023];
 reg want_pc[0:1023],want_ac[0:1023];
 reg [2:0] want_channel[0:1023];
 reg [1:0] valid_history=0;
 integer wp=0,rp=0,ra=0,n;
 reg signed [63:0] vi,vq,vs;
 function automatic signed [23:0] clip24(input signed [63:0] value);
  if(value>8388607)clip24=24'sh7fffff;
  else if(value< -8388608)clip24=24'sh800000;
  else clip24=value[23:0];
 endfunction
 always @(posedge clk128)begin
  if(in_valid)begin
   vi=$signed(in_i);vq=$signed(in_q);vs=lsb_modes[in_channel]?$signed(lsb_audio):$signed(usb_audio);
   vi=vi <<< (in_channel%4);vq=vq <<< (in_channel%4);vs=(vs >>> 2) <<< (in_channel%5);
   want_i[wp]=clip24(vi);want_q[wp]=clip24(vq);
   want_pc[wp]=vi>8388607 || vi< -8388608 || vq>8388607 || vq< -8388608;
   want_ac[wp]=vs>32767 || vs< -32768;
   want_audio[wp]=vs>32767 ? 16'sh7fff : (vs< -32768 ? 16'sh8000 : vs[15:0]);
   want_channel[wp]=in_channel;wp=wp+1;
  end
  #1;
  if(pv!==valid_history[0] || av!==valid_history[1])$fatal(1,"Gain pipeline valid latency mismatch");
  valid_history={valid_history[0],in_valid};
  if(pv)begin
   if(out_i!==want_i[rp] || out_q!==want_q[rp] || pch!==want_channel[rp] || clip_channel!==pch || clip!==want_pc[rp])$fatal(1,"Post-gain data/tag/clip mismatch record %d",rp);
   rp=rp+1;
  end
  if(av)begin
   if(audio_out!==want_audio[ra] || ach!==want_channel[ra] || audio_clip!==want_ac[ra])$fatal(1,"Audio-gain data/tag/clip mismatch record %d",ra);
   ra=ra+1;
  end
 end
 initial begin
  for(n=0;n<1000;n=n+1)begin
   @(negedge clk128);in_valid=n%5!=0;in_channel=n%8;
   in_i=n%3==0 ? -24'sd8388608 : (n%3==1 ? 24'sd8388607 : n*13);
   in_q=-in_i;usb_audio=n%2 ? -n*123 : n*133;
   lsb_audio=n%2 ? n*151 : -n*171;
  end
  @(negedge clk128);in_valid=0;
  repeat(5)@(negedge clk128);
  if(wp!=800 || rp!=wp || ra!=wp)$fatal(1,"Gain pipeline lost samples");
  $display("PASS: 800 changing-channel gain records, back-to-back samples and bubbles, exact data/valid/tag/clip alignment");
  test_passed=1;#1;$finish;
 end
 initial begin #20000;$fatal(1,"Gain pipeline test timeout");end
endmodule
