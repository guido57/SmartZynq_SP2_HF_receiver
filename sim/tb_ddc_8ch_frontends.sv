`timescale 1ns/1ps
module tb_ddc_8ch_frontends;
 reg clk128=0;always #3.90625 clk128=~clk128;
 reg sample_valid=0;
 reg signed [13:0] sample_in=0;
 reg [383:0] phases=0;
 wire [7:0] valid,clip;
 wire [255:0] out_i,out_q;
 reg test_passed=0;
 integer samples=0,received[0:7],checked[0:7],cycle=0,last_cycle[0:7];
 for(genvar c=0;c<8;c=c+1)begin:rx
  ddc_frontend_8ch_bd ddc(.clk128(clk128),.sample_in(sample_in),.sample_valid(sample_valid),
  .phase_increment_in(phases[c*48 +: 48]),.pre_gain_shift(4'b0),.clip(clip[c]),
  .i_out(out_i[c*32 +: 32]),.q_out(out_q[c*32 +: 32]),.output_valid(valid[c]));
 end
 integer c,source_channel;
 real ri,rq,amplitude,want,total;
 always @(posedge clk128)begin
  cycle=cycle+1;#1;
  if(|clip)$fatal(1,"Unexpected frontend clipping");
  for(integer ch=0;ch<8;ch=ch+1)if(valid[ch])begin
   if(received[ch]>0 && cycle-last_cycle[ch]!=2000)$fatal(1,"Frontend cadence mismatch");
   last_cycle[ch]=cycle;received[ch]=received[ch]+1;
   if(samples>8000 && (samples<32000 || samples>40000))begin
    source_channel=(ch==3 && samples>32000)?5:ch;
    ri=$signed(out_i[ch*32 +: 32]);rq=$signed(out_q[ch*32 +: 32]);
    amplitude=$sqrt(ri*ri+rq*rq);want=(200+source_channel*100)*0.5*((1000.0/1024.0)**3);
    if(amplitude<want*0.96 || amplitude>want*1.04)$fatal(1,"Independent tuner mismatch ch=%d samples=%d got=%f want=%f",ch,samples,amplitude,want);
    checked[ch]=checked[ch]+1;
   end
  end
 end
 initial begin
  for(c=0;c<8;c=c+1)begin
   phases[c*48 +: 48]=48'((1+2*c)*64'd4398046511104);
   received[c]=0;checked[c]=0;last_cycle[c]=0;
  end
  for(samples=0;samples<64000;samples=samples+1)begin
   if(samples==32000)phases[3*48 +: 48]=phases[5*48 +: 48];
   total=0;
   for(c=0;c<8;c=c+1)total=total+(200+c*100)*$cos(6.283185307179586*(1+2*c)*samples/64.0);
   @(negedge clk128);sample_valid=1;sample_in=$rtoi(total);
   @(negedge clk128);sample_valid=0;
  end
  repeat(100)@(negedge clk128);
  for(c=0;c<8;c=c+1)if(received[c]!=64 || checked[c]<40)$fatal(1,"Missing frontend samples ch=%d count=%d",c,received[c]);
  $display("PASS: eight concurrent RF tones, independent NCO tuning, channel-3-only retune, continuous 64k output cadence");
  test_passed=1;#1;$finish;
 end
 initial begin #2000000;$fatal(1,"Frontend test timeout");end
endmodule
