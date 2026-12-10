// Bank selection and gain/saturation are separated by registers. Every data,
// valid, clip and channel tag follows the same pipeline, including back-to-back
// inputs for different channels. These wrappers are only used by the 8ch design.
module ssb_post_gain_8ch_bd(
 input wire clk128,in_valid,
 input wire [2:0] in_channel,
 input wire signed [23:0] in_i,in_q,
 input wire [31:0] gain_shifts,
 output reg signed [23:0] out_i=0,out_q=0,
 output reg out_valid=0,
 output wire clip,
 output wire [2:0] clip_channel,
 output reg [2:0] out_channel=0
);
 reg signed [23:0] input_i=0,input_q=0;
 reg [3:0] gain=0;
 reg [2:0] channel=0;
 reg valid=0;
 wire signed [23:0] amplified_i,amplified_q;
 wire gain_valid;
 always @(posedge clk128)begin
  input_i<=in_i;input_q<=in_q;
  gain<=gain_shifts[in_channel*4 +: 4];
  channel<=in_channel;valid<=in_valid;
  out_i<=amplified_i;out_q<=amplified_q;
  out_valid<=gain_valid;out_channel<=channel;
 end
 assign clip_channel=out_channel;
 post_gain_clip_bd stage(.clk128(clk128),.in_valid(valid),.in_i(input_i),.in_q(input_q),
 .post_gain_shift(gain),.amplified_i(amplified_i),.amplified_q(amplified_q),
 .demod_valid(gain_valid),.clip(clip));
endmodule

module ssb_audio_gain_8ch_bd(
 input wire clk128,in_valid,
 input wire [2:0] in_channel,
 input wire signed [23:0] usb_audio,lsb_audio,
 input wire [31:0] gain_shifts,
 input wire [7:0] lsb_modes,
 output wire signed [15:0] audio_out,
 output wire out_valid,audio_clip,
 output reg [2:0] out_channel=0
);
 reg signed [23:0] usb=0,lsb=0,selected=0;
 reg [3:0] gain1=0,gain2=0;
 reg mode=0,valid1=0,valid2=0;
 reg [2:0] channel1=0,channel2=0;
 always @(posedge clk128)begin
  usb<=usb_audio;lsb<=lsb_audio;
  gain1<=gain_shifts[in_channel*4 +: 4];mode<=lsb_modes[in_channel];
  valid1<=in_valid;channel1<=in_channel;
  selected<=mode?lsb:usb;gain2<=gain1;
  valid2<=valid1;channel2<=channel1;
  out_channel<=channel2;
 end
 audio_gain_clip_bd stage(.clk128(clk128),.in_valid(valid2),.usb_audio(selected),.lsb_audio(24'sd0),
 .lsb_mode(1'b0),.audio_gain_shift(gain2),
 .audio_out(audio_out),.out_valid(out_valid),.audio_clip(audio_clip));
endmodule
