// Post-DDC I/Q gain with signed 24-bit saturation. No data/valid latency.
module post_gain_clip_bd(
 input wire clk128,in_valid,
 input wire signed [23:0] in_i,in_q,
 input wire [3:0] post_gain_shift,
 output reg clip=0,
 output wire signed [23:0] amplified_i,amplified_q,
 output wire demod_valid
);
 function automatic signed [23:0] amplify(input signed [23:0] sample,input [3:0] shift);
  reg signed [39:0] scaled;
  begin
   scaled=$signed({{16{sample[23]}},sample}) <<< shift;
   if(scaled > 40'sd8388607) amplify=24'sd8388607;
   else if(scaled < -40'sd8388608) amplify=-24'sd8388608;
   else amplify=scaled[23:0];
  end
 endfunction
 assign amplified_i=amplify(in_i,post_gain_shift);
 assign amplified_q=amplify(in_q,post_gain_shift);
 assign demod_valid=in_valid;
 wire signed [39:0] scaled_i=$signed({{16{in_i[23]}},in_i}) <<< post_gain_shift;
 wire signed [39:0] scaled_q=$signed({{16{in_q[23]}},in_q}) <<< post_gain_shift;
 always @(posedge clk128) begin
  clip<=in_valid && ((scaled_i>40'sd8388607)||(scaled_i< -40'sd8388608)||(scaled_q>40'sd8388607)||(scaled_q< -40'sd8388608));
 end
endmodule
