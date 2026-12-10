// Two independent eight-channel FIR engines sharing one tagged output.
// Channel tags 0..7 go to the first engine and 8..15 to the second.
module dual_shared_fir_bd(
 input wire clk128, in_valid,
 input wire [3:0] in_channel,
 input wire signed [31:0] in_i, in_q,
 output wire out_valid,
 output wire [3:0] out_channel,
 output wire signed [23:0] out_i, out_q,
 output wire overrun
);
 wire [1:0] valid, fir_overrun;
 wire [2:0] channel0, channel1;
 wire signed [23:0] i0,q0,i1,q1;
 shared_fir_bd #(.CHANNELS(8)) lower(
  .clk128(clk128),.in_valid(in_valid && !in_channel[3]),.in_channel(in_channel[2:0]),
  .in_i(in_i),.in_q(in_q),.out_valid(valid[0]),.out_channel(channel0),
  .out_i(i0),.out_q(q0),.overrun(fir_overrun[0]));
 shared_fir_bd #(.CHANNELS(8)) upper(
  .clk128(clk128),.in_valid(in_valid && in_channel[3]),.in_channel(in_channel[2:0]),
  .in_i(in_i),.in_q(in_q),.out_valid(valid[1]),.out_channel(channel1),
  .out_i(i1),.out_q(q1),.overrun(fir_overrun[1]));
 wire merge_overrun;
 fir_output_merge_bd merge(.clk128(clk128),.valid(valid),
  .channel0(channel0),.channel1(channel1),.i0(i0),.q0(q0),.i1(i1),.q1(q1),
  .out_valid(out_valid),.out_channel(out_channel),.out_i(out_i),.out_q(out_q),
  .overrun(merge_overrun));
 assign overrun=|fir_overrun | merge_overrun;
endmodule

// One holding register per source; source zero wins ties. A simultaneous
// dequeue and enqueue replaces that source's holding register safely.
module fir_output_merge_bd(
 input wire clk128,
 input wire [1:0] valid,
 input wire [2:0] channel0,channel1,
 input wire signed [23:0] i0,q0,i1,q1,
 output reg out_valid=0,
 output reg [3:0] out_channel=0,
 output reg signed [23:0] out_i=0,out_q=0,
 output reg overrun=0
);
 reg [1:0] pending=0;
 reg [2:0] held_channel[0:1];
 reg signed [23:0] held_i[0:1],held_q[0:1];
 wire choose0=pending[0];
 wire choose1=!pending[0] && pending[1];
 always @(posedge clk128) begin
  out_valid<=choose0 || choose1;
  if(choose0) begin
   out_channel<={1'b0,held_channel[0]};out_i<=held_i[0];out_q<=held_q[0];pending[0]<=0;
  end else if(choose1) begin
   out_channel<={1'b1,held_channel[1]};out_i<=held_i[1];out_q<=held_q[1];pending[1]<=0;
  end
  if(valid[0]) begin
   if(pending[0] && !choose0) overrun<=1;
   held_channel[0]<=channel0;held_i[0]<=i0;held_q[0]<=q0;pending[0]<=1;
  end
  if(valid[1]) begin
   if(pending[1] && !choose1) overrun<=1;
   held_channel[1]<=channel1;held_i[1]<=i1;held_q[1]<=q1;pending[1]<=1;
  end
 end
endmodule
