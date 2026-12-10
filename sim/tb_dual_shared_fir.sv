`timescale 1ns/1ps
module tb_dual_shared_fir;
 reg clk=0; always #3.90625 clk=~clk;
 reg in_valid=0;reg [3:0] in_channel=0;
 reg signed [31:0] in_i=0,in_q=0;
 wire out_valid,overrun;wire [3:0] out_channel;
 wire signed [23:0] out_i,out_q;
 dual_shared_fir_bd dut(.clk128(clk),.in_valid(in_valid),.in_channel(in_channel),
  .in_i(in_i),.in_q(in_q),.out_valid(out_valid),.out_channel(out_channel),
  .out_i(out_i),.out_q(out_q),.overrun(overrun));
 reg [31:0] vi[0:14399],vq[0:14399];
 reg [23:0] ei[0:1543],eq[0:1543];
 integer count[0:15];integer n,ch,idx;
 reg test_passed=0;
 always @(posedge clk) begin
  #1;
  if(overrun)$fatal(1,"Unexpected dual FIR overrun");
  if(out_valid) begin
   if(count[out_channel]>=193)$fatal(1,"Extra output channel %d",out_channel);
   idx=(out_channel%8)*193+count[out_channel];
   if(out_i!==ei[idx] || out_q!==eq[idx])
    $fatal(1,"FIR mismatch channel %d sample %d",out_channel,count[out_channel]);
   count[out_channel]=count[out_channel]+1;
  end
 end

 // Exercise coincident results independently of FIR phase alignment.
 reg [1:0] merge_valid=0;wire mv,mo;wire [3:0] mc;
 wire signed [23:0] mi,mq;integer merged=0;
 fir_output_merge_bd merge_test(.clk128(clk),.valid(merge_valid),.channel0(3'd2),
  .channel1(3'd5),.i0(24'sd12),.q0(-24'sd12),.i1(24'sd34),.q1(-24'sd34),
  .out_valid(mv),.out_channel(mc),.out_i(mi),.out_q(mq),.overrun(mo));
 reg [1:0] overload_valid=0;wire overload_fault;
 fir_output_merge_bd overload_test(.clk128(clk),.valid(overload_valid),.channel0(3'd0),
  .channel1(3'd0),.i0(24'sd0),.q0(24'sd0),.i1(24'sd0),.q1(24'sd0),
  .out_valid(),.out_channel(),.out_i(),.out_q(),.overrun(overload_fault));
 always @(posedge clk) begin
  #1;
  if(mo)$fatal(1,"Unexpected merger overrun");
  if(mv) begin
   if(merged==0 && (mc!==4'd2 || mi!==24'sd12 || mq!==-24'sd12))$fatal(1,"First merge output incorrect");
   if(merged==1 && (mc!==4'd13 || mi!==24'sd34 || mq!==-24'sd34))$fatal(1,"Second merge output incorrect");
   merged=merged+1;
  end
 end
 initial begin
  for(ch=0;ch<16;ch=ch+1)count[ch]=0;
  $readmemh("input_i.mem",vi);$readmemh("input_q.mem",vq);
  $readmemh("expected_i.mem",ei);$readmemh("expected_q.mem",eq);
  @(negedge clk);merge_valid=2'b11;
  @(negedge clk);merge_valid=0;
  repeat(4)@(negedge clk);
  if(merged!=2)$fatal(1,"Missing simultaneous merger output");
  overload_valid=2'b11;
  repeat(3)@(negedge clk);
  overload_valid=0;
  if(!overload_fault)$fatal(1,"Missing merger overload flag");
  for(n=0;n<1800;n=n+1)begin
   for(ch=0;ch<16;ch=ch+1)begin
    @(negedge clk);in_valid=1;in_channel=ch;
    in_i=vi[n*8+(ch%8)];in_q=vq[n*8+(ch%8)];
   end
   @(negedge clk);in_valid=0;
   repeat(1983)@(negedge clk);
  end
  repeat(20000)@(negedge clk);
  for(ch=0;ch<16;ch=ch+1)if(count[ch]!=193)$fatal(1,"Missing outputs channel %d count %d",ch,count[ch]);
  $display("PASS: 16 channels, 3088 FIR outputs match independent reference; simultaneous outputs preserved");
  test_passed=1;#1;$finish;
 end
 initial begin #35000000;$fatal(1,"Simulation timeout");end
endmodule
