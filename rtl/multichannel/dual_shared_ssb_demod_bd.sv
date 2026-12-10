// Two independent eight-channel SSB demodulators with one tagged output.
// Tags 0..7 represent RX1..RX8; tags 8..15 represent RX9..RX16.
module dual_shared_ssb_demod_bd(
 input wire clk, in_valid,
 input wire [3:0] in_channel,
 input wire signed [23:0] in_i,in_q,
 output wire out_valid,
 output wire [3:0] out_channel,
 output wire signed [23:0] usb_audio,lsb_audio,
 output wire overrun
);
 wire [1:0] valid,demod_overrun;
 wire [2:0] channel0,channel1;
 wire signed [23:0] usb0,lsb0,usb1,lsb1;
 shared_ssb_demod #(.CHANNELS(8)) lower(
  .clk(clk),.in_valid(in_valid && !in_channel[3]),.in_channel(in_channel[2:0]),
  .in_i(in_i),.in_q(in_q),.out_valid(valid[0]),.out_channel(channel0),
  .usb_audio(usb0),.lsb_audio(lsb0),.overrun(demod_overrun[0]));
 shared_ssb_demod #(.CHANNELS(8)) upper(
  .clk(clk),.in_valid(in_valid && in_channel[3]),.in_channel(in_channel[2:0]),
  .in_i(in_i),.in_q(in_q),.out_valid(valid[1]),.out_channel(channel1),
  .usb_audio(usb1),.lsb_audio(lsb1),.overrun(demod_overrun[1]));
 wire merge_overrun;
 // The merger carries two independent signed 24-bit values per record.
 fir_output_merge_bd merge(.clk128(clk),.valid(valid),.channel0(channel0),
  .channel1(channel1),.i0(usb0),.q0(lsb0),.i1(usb1),.q1(lsb1),
  .out_valid(out_valid),.out_channel(out_channel),.out_i(usb_audio),
  .out_q(lsb_audio),.overrun(merge_overrun));
 assign overrun=|demod_overrun | merge_overrun;
endmodule
