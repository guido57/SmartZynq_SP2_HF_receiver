// Local, unconditional input registers keep the source-select/valid mux off
// the clock-enable fanout of eight DDCs. Preserve one register bank per RX.
module ddc_frontend_8ch_bd(
 input wire clk128,
 input wire signed [13:0] sample_in,
 input wire sample_valid,
 input wire [47:0] phase_increment_in,
 input wire [3:0] pre_gain_shift,
 output wire clip,
 output wire signed [31:0] i_out,q_out,
 output wire output_valid
);
 (* DONT_TOUCH="TRUE" *) reg signed [13:0] local_sample=0;
 (* DONT_TOUCH="TRUE" *) reg local_valid=0;
 always @(posedge clk128)begin
  local_sample<=sample_in;
  local_valid<=sample_valid;
 end
 ddc_gain_frontend_bd core(.clk128(clk128),.sample_in(local_sample),.sample_valid(local_valid),
 .phase_increment_in(phase_increment_in),.pre_gain_shift(pre_gain_shift),
 .clip(clip),.i_out(i_out),.q_out(q_out),.output_valid(output_valid));
endmodule
