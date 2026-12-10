// Saturating gain before the mixer; raw ADC snapshots bypass this stage.
module ddc_gain_frontend_bd(
 input wire clk128,
 input wire signed [13:0] sample_in,
 input wire sample_valid,
 input wire [47:0] phase_increment_in,
 input wire [3:0] pre_gain_shift,
 output reg clip=0,
 output wire signed [31:0] i_out,q_out,
 output wire output_valid
);
 reg signed [13:0] sample_reg=0;
 reg [3:0] gain_reg=0;
 reg sample_valid_reg=0;
 always @(posedge clk128) begin
  sample_valid_reg<=sample_valid;
  if(sample_valid) begin
   sample_reg<=sample_in;
   gain_reg<=pre_gain_shift;
  end
 end
 wire signed [28:0] scaled = $signed({{15{sample_reg[13]}},sample_reg}) <<< gain_reg;
 wire signed [13:0] amplified = scaled > 29'sd8191 ? 14'sd8191 :
                               scaled < -29'sd8192 ? -14'sd8192 : scaled[13:0];
 reg signed [13:0] amplified_reg=0;
 reg valid_reg=0;
 always @(posedge clk128) begin
  valid_reg <= sample_valid_reg;
  if(sample_valid_reg) amplified_reg <= amplified;
  clip <= sample_valid_reg && ((scaled > 29'sd8191)||(scaled < -29'sd8192));
 end
 ddc_64m_to_64k core(.clk128(clk128),.sample_in(amplified_reg),.sample_valid(valid_reg),
  .phase_increment_in(phase_increment_in),.i_out(i_out),.q_out(q_out),.output_valid(output_valid));
endmodule
