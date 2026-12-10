// Select sideband, divide by four, apply gain, then saturate once to PCM16.
// Output sample, valid and clipping indication share one register stage.
module audio_gain_clip_bd(
 input wire clk128,in_valid,lsb_mode,
 input wire signed [23:0] usb_audio,lsb_audio,
 input wire [3:0] audio_gain_shift,
 output reg signed [15:0] audio_out=0,
 output reg audio_clip=0,
 output reg out_valid=0
);
 // Select and scale before the single PCM16 saturation. Sign extension keeps
 // all gain bits, including shift 15, so overflow cannot wrap around.
 wire signed [23:0] selected=lsb_mode?lsb_audio:usb_audio;
 wire signed [23:0] divided=selected >>> 2;
 wire signed [39:0] scaled_audio=$signed({{16{divided[23]}},divided}) <<< audio_gain_shift;
 always @(posedge clk128) begin
  out_valid<=in_valid;
  audio_clip<=in_valid && ((scaled_audio>40'sd32767)||(scaled_audio< -40'sd32768));
  if(in_valid) begin
   if(scaled_audio>40'sd32767) audio_out<=16'sh7fff;
   else if(scaled_audio< -40'sd32768) audio_out<=16'sh8000;
   else audio_out<=scaled_audio[15:0];
  end
 end
endmodule
