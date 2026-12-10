// Collect simultaneous 64 ksample/s frontend outputs; emit one tagged sample
// per clk128 cycle. Each frontend has a holding slot. No sample is overwritten.
module ddc_channel_mux_16ch_bd(
 input wire clk128,
 input wire [15:0] in_valid,
 input wire [511:0] in_i,in_q,
 output reg out_valid=0,
 output reg [3:0] out_channel=0,
 output reg signed [31:0] out_i=0,out_q=0,
 output reg overrun=0
);
 reg [15:0] pending=0;
 reg [31:0] held_i[0:15],held_q[0:15];
 integer chosen,n;
 always @* begin
  chosen=-1;
  for(integer c=0;c<16;c=c+1)if(pending[c] && chosen<0)chosen=c;
 end
 always @(posedge clk128)begin
  out_valid<=0;
  if(chosen>=0)begin
   out_valid<=1;out_channel<=chosen[3:0];
   out_i<=held_i[chosen];out_q<=held_q[chosen];pending[chosen]<=0;
  end
  for(n=0;n<16;n=n+1)if(in_valid[n])begin
   if(pending[n] && chosen!=n)overrun<=1;
   held_i[n]<=in_i[n*32 +: 32];held_q[n]<=in_q[n*32 +: 32];pending[n]<=1;
  end
 end
endmodule
