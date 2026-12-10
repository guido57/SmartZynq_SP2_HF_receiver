module tb_digital_gains;
 reg clk=0;
 always #5 clk=~clk;
 reg signed [13:0] sample=0;
 reg sample_valid=0;
 reg [3:0] pre=0,post=0;
 reg signed [23:0] i=0,q=0;
 wire signed [31:0] di,dq;
 wire valid;
 wire signed [15:0] audio_out;
 wire av,overrun;
 ddc_gain_frontend_bd front(.clk128(clk),.sample_in(sample),.sample_valid(sample_valid),
  .phase_increment_in(48'b0),.pre_gain_shift(pre),.i_out(di),.q_out(dq),.output_valid(valid));
 ssb_demod_bd demod(.clk128(clk),.in_valid(1'b0),.in_i(i),.in_q(q),.post_gain_shift(post),
  .lsb_mode(1'b0),.audio_gain_shift(4'b0),.audio_out(audio_out),.out_valid(av),.overrun(overrun));
 initial begin
  sample=123; i=1000; q=-1000; #10;
  if(front.amplified!==14'sd123 || demod.amplified_i!==24'sd1000 || demod.amplified_q!==-24'sd1000) $fatal(1,"unity");
  sample_valid=1; @(posedge clk); #1;
  if(front.amplified_reg!==14'sd123 || !front.valid_reg) $fatal(1,"registered sample and valid are not aligned");
  sample_valid=0; @(posedge clk); #1;
  if(front.valid_reg) $fatal(1,"valid must follow sample_valid");
  pre=3; post=4; #10;
  if(front.amplified!==14'sd984 || demod.amplified_i!==24'sd16000 || demod.amplified_q!==-24'sd16000) $fatal(1,"gain");
  sample=2000; i=1000000; q=-1000000; #10;
  if(front.amplified!==14'sd8191 || demod.amplified_i!==24'sd8388607 || demod.amplified_q!==-24'sd8388608) $fatal(1,"saturation");
  sample=-2000; #10;
  if(front.amplified!==-14'sd8192) $fatal(1,"negative saturation");
  $display("PASS digital gain unity, scale, positive and negative saturation");
  $finish;
 end
endmodule
