// Standalone RTL equivalent of the SSB_demodulator Block Design hierarchy.
module ssb_demod_bd(
 input wire clk128,in_valid,
 input wire signed [23:0] in_i,in_q,
 input wire [3:0] post_gain_shift,audio_gain_shift,
 input wire lsb_mode,
 output wire clip,
 output wire signed [15:0] audio_out,
 output wire audio_clip,
 output wire out_valid,
 output wire overrun
);
 wire signed [23:0] amplified_i,amplified_q,usb_audio,lsb_audio;
 wire demod_valid,core_valid;
 post_gain_clip_bd post_gain_clip(.*);
 audio_gain_clip_bd audio_gain_clip(.in_valid(core_valid),.clk128(clk128),
  .lsb_mode(lsb_mode),.usb_audio(usb_audio),.lsb_audio(lsb_audio),
  .audio_gain_shift(audio_gain_shift),.audio_out(audio_out),
  .audio_clip(audio_clip),.out_valid(out_valid));
 shared_ssb_demod #(.CHANNELS(1)) core(.clk(clk128),.in_channel(1'b0),.out_channel(),
  .in_valid(demod_valid),.in_i(amplified_i),.in_q(amplified_q),.usb_audio(usb_audio),
  .lsb_audio(lsb_audio),.out_valid(core_valid),.overrun(overrun));
endmodule
