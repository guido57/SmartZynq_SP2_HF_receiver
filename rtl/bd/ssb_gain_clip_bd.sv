// Compatibility wrapper for older saved Block Designs. New hierarchies use
// post_gain_clip_bd and audio_gain_clip_bd as separate cells.
module ssb_gain_clip_bd(
 input wire clk128,in_valid,core_valid,
 input wire signed [23:0] usb_audio,lsb_audio,in_i,in_q,
 input wire [3:0] post_gain_shift,audio_gain_shift,
 input wire lsb_mode,
 output wire clip,
 output wire signed [15:0] audio_out,
 output wire audio_clip,out_valid,
 output wire signed [23:0] amplified_i,amplified_q,
 output wire demod_valid
);
 post_gain_clip_bd post_gain_clip(.*);
 audio_gain_clip_bd audio_gain_clip(.in_valid(core_valid),.clk128(clk128),
  .lsb_mode(lsb_mode),.usb_audio(usb_audio),.lsb_audio(lsb_audio),
  .audio_gain_shift(audio_gain_shift),.audio_out(audio_out),
  .audio_clip(audio_clip),.out_valid(out_valid));
endmodule
