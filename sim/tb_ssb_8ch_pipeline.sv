`timescale 1ns/1ps
module tb_ssb_8ch_pipeline;
 reg clk128=0;always #3.90625 clk128=~clk128;
 reg [7:0] in_valid=0;
 reg [255:0] in_i=0,in_q=0;
 wire mv,fv,pv,dv,av,mo,fo,dover,pc,ac;
 wire [2:0] mch,fch,pch,dch,ach,pcch;
 wire signed [31:0] mi,mq;
 wire signed [23:0] fi,fq,pi,pq,usb,lsb;
 wire signed [15:0] pcm;
 wire [31:0] pg,ag;
 wire [7:0] lsb_modes=8'haa;
 for(genvar c=0;c<8;c=c+1)begin
  assign pg[c*4 +: 4]=c%3;
  assign ag[c*4 +: 4]=c%4;
 end
 ddc_channel_mux_bd mux(.clk128(clk128),.in_valid(in_valid),.in_i(in_i),.in_q(in_q),
 .out_valid(mv),.out_channel(mch),.out_i(mi),.out_q(mq),.overrun(mo));
 shared_fir_bd #(.CHANNELS(8),.CH_BITS(3)) fir(.clk128(clk128),.in_valid(mv),.in_channel(mch),.in_i(mi),.in_q(mq),
 .out_valid(fv),.out_channel(fch),.out_i(fi),.out_q(fq),.overrun(fo));
 ssb_post_gain_8ch_bd post(.clk128(clk128),.in_valid(fv),.in_channel(fch),.in_i(fi),.in_q(fq),.gain_shifts(pg),
 .out_valid(pv),.out_i(pi),.out_q(pq),.out_channel(pch),.clip(pc),.clip_channel(pcch));
 shared_ssb_demod #(.CHANNELS(8),.CH_BITS(3)) demod(.clk(clk128),.in_valid(pv),.in_channel(pch),.in_i(pi),.in_q(pq),
 .out_valid(dv),.out_channel(dch),.usb_audio(usb),.lsb_audio(lsb),.overrun(dover));
 ssb_audio_gain_8ch_bd audio(.clk128(clk128),.in_valid(dv),.in_channel(dch),.usb_audio(usb),.lsb_audio(lsb),
 .gain_shifts(ag),.lsb_modes(lsb_modes),.audio_out(pcm),.out_valid(av),.audio_clip(ac),.out_channel(ach));
 reg [31:0] vector_i[0:14399],vector_q[0:14399];
 reg [23:0] expected_i[0:1543],expected_q[0:1543];
 reg [15:0] expected_audio[0:527];
 integer fcount[0:7],acount[0:7],last_audio[0:7];
 integer cycle=0,idx,n,ch;
 reg test_passed=0,intentional_overload=0;
 always @(posedge clk128)begin
  cycle=cycle+1;
  #1;
  if(!intentional_overload && (mo || fo || dover))$fatal(1,"Eight-channel scheduler overrun");
  if(fv)begin
   idx=fch*193+fcount[fch];
   if(fi!==expected_i[idx] || fq!==expected_q[idx])$fatal(1,"FIR mismatch channel %d sample %d",fch,fcount[fch]);
   fcount[fch]=fcount[fch]+1;
  end
  if(av)begin
   idx=ach*66+acount[ach];
   if(pcm!==expected_audio[idx])$fatal(1,"Audio mismatch channel=%d sample=%d got=%d expected=%d",ach,acount[ach],pcm,$signed(expected_audio[idx]));
   if(acount[ach]>0 && cycle-last_audio[ach]!=16000)$fatal(1,"Audio cadence mismatch");
   last_audio[ach]=cycle;acount[ach]=acount[ach]+1;
  end
 end
 initial begin
  for(ch=0;ch<8;ch=ch+1)begin fcount[ch]=0;acount[ch]=0;last_audio[ch]=0;end
  $readmemh("input_i.mem",vector_i);$readmemh("input_q.mem",vector_q);
  $readmemh("expected_i.mem",expected_i);$readmemh("expected_q.mem",expected_q);
  $readmemh("expected_audio.mem",expected_audio);
  for(n=0;n<1800;n=n+1)begin
   @(negedge clk128);in_valid=8'hff;
   for(ch=0;ch<8;ch=ch+1)begin in_i[ch*32 +: 32]=vector_i[n*8+ch];in_q[ch*32 +: 32]=vector_q[n*8+ch];end
   @(negedge clk128);in_valid=0;
   repeat(1998)@(negedge clk128);
  end
  repeat(20000)@(negedge clk128);
  for(ch=0;ch<8;ch=ch+1)if(fcount[ch]!=193 || acount[ch]!=66)$fatal(1,"Missing outputs channel %d FIR=%d audio=%d",ch,fcount[ch],acount[ch]);
  // Violate the mux contract and verify that data loss cannot be silent.
  intentional_overload=1;in_valid=8'hff;repeat(20)@(negedge clk128);in_valid=0;
  if(!mo)$fatal(1,"Missing mux overload flag");
  $display("PASS: 1544 FIR and 528 PCM16 outputs match independent convolution; eight-channel isolation, gains, USB/LSB, 8k cadence and overload detection");
  test_passed=1;#1;$finish;
 end
 initial begin #35000000;$fatal(1,"Eight-channel pipeline timeout");end
endmodule
