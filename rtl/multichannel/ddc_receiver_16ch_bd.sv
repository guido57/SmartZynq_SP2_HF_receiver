// Sixteen independent DDC frontends feeding two eight-channel FIR and SSB
// engines. Four-bit channel tags remain attached through the shared audio FIFO.
module ddc_receiver_16ch_bd(
 input wire clk128,bus_clk,locked,stream_open,rden,config_toggle,
 input wire simulated_valid,external_valid,audio_open,audio_rden,
 input wire [3:0] pan_gain_shift,
 input wire capture_wideband,
 input wire [1791:0] receiver_banks,
 input wire [3:0] capture_channel,
 input wire signed [13:0] simulated_sample,external_sample,
 input wire clip_count_req,
 input wire [1:0] clip_count_select,
 output wire clip_count_ack,
 output wire [47:0] clip_count_snapshot,
 output wire [2:0] clip_flags,
 output wire simulator_run,active_external,empty,eof,audio_empty,audio_overflow,config_ack,
 output wire [47:0] simulator_phase,
 output wire [31:0] data,
 output wire [7:0] audio_data
);
 wire [767:0] tune_phases;
 wire [63:0] pre_gains,post_gains,audio_gains;
 wire [15:0] lsb_modes,pre_clip;
 wire [3:0] selected_channel;
 wire signed [13:0] selected_sample;
 wire selected_valid,capture_open,iq_mode,audio_enable,pair_mode;
 wire post_clip,audio_clip;
 wire [3:0] post_clip_channel,audio_clip_channel;

 receiver_control_16ch_bd control(
  .clk128(clk128),.locked(locked),.stream_open(stream_open),.audio_open(audio_open),
  .config_toggle(config_toggle),.receiver_banks(receiver_banks),.capture_channel(capture_channel),
  .simulated_sample(simulated_sample),.external_sample(external_sample),
  .simulated_valid(simulated_valid),.external_valid(external_valid),.pre_clip(pre_clip),
  .post_clip(post_clip),.audio_clip(audio_clip),.post_clip_channel(post_clip_channel),
  .audio_clip_channel(audio_clip_channel),.clip_count_req(clip_count_req),
  .clip_count_select(clip_count_select),.config_ack(config_ack),
  .clip_count_ack(clip_count_ack),.clip_count_snapshot(clip_count_snapshot),
  .clip_flags(clip_flags),.simulator_run(simulator_run),.active_external(active_external),
  .capture_open(capture_open),.iq_mode(iq_mode),.audio_enable(audio_enable),.pair_mode(pair_mode),
  .simulator_phase(simulator_phase),.tune_phases(tune_phases),.pre_gains(pre_gains),
  .post_gains(post_gains),.audio_gains(audio_gains),.lsb_modes(lsb_modes),
  .selected_channel(selected_channel),.selected_sample(selected_sample),.selected_valid(selected_valid));

 wire [15:0] ddc_valid,ddc_clip;
 wire [511:0] ddc_i,ddc_q;
 genvar ch;
 generate for(ch=0;ch<16;ch=ch+1)begin:rx
  ddc_frontend_8ch_bd DDC(
   .clk128(clk128),.sample_in(selected_sample),.sample_valid(selected_valid),
   .phase_increment_in(tune_phases[ch*48 +: 48]),
   .pre_gain_shift(pre_gains[ch*4 +: 4]),.clip(ddc_clip[ch]),
   .i_out(ddc_i[ch*32 +: 32]),.q_out(ddc_q[ch*32 +: 32]),
   .output_valid(ddc_valid[ch]));
 end endgenerate
 assign pre_clip=ddc_clip;
 wire mux_valid;wire [3:0] mux_channel;wire signed [31:0] mux_i,mux_q;wire mux_overrun;
 ddc_channel_mux_16ch_bd mux(.clk128(clk128),.in_valid(ddc_valid),.in_i(ddc_i),.in_q(ddc_q),
  .out_valid(mux_valid),.out_channel(mux_channel),.out_i(mux_i),.out_q(mux_q),.overrun(mux_overrun));
 wire fir_valid;wire [3:0] fir_channel;wire signed [23:0] fir_i,fir_q;wire fir_overrun;
 dual_shared_fir_bd fir(.clk128(clk128),.in_valid(mux_valid),.in_channel(mux_channel),
  .in_i(mux_i),.in_q(mux_q),.out_valid(fir_valid),.out_channel(fir_channel),
  .out_i(fir_i),.out_q(fir_q),.overrun(fir_overrun));
 wire post_valid;wire [3:0] post_channel,post_clip_tag;wire signed [23:0] post_i,post_q;
 ssb_post_gain_16ch_bd post_gain(.clk128(clk128),.in_valid(fir_valid),.in_channel(fir_channel),
  .in_i(fir_i),.in_q(fir_q),.gain_shifts(post_gains),.out_i(post_i),.out_q(post_q),
  .out_valid(post_valid),.clip(post_clip),.clip_channel(post_clip_tag),.out_channel(post_channel));
 assign post_clip_channel=post_clip_tag;
 wire demod_valid;wire [3:0] demod_channel;wire signed [23:0] usb_audio,lsb_audio;wire demod_overrun;
 dual_shared_ssb_demod_bd demod(.clk(clk128),.in_valid(post_valid),.in_channel(post_channel),
  .in_i(post_i),.in_q(post_q),.out_valid(demod_valid),.out_channel(demod_channel),
  .usb_audio(usb_audio),.lsb_audio(lsb_audio),.overrun(demod_overrun));
 wire signed [15:0] audio_out;wire audio_valid;wire [3:0] audio_channel;
 wire stream_overflow;
 ssb_audio_gain_16ch_bd audio_gain(.clk128(clk128),.in_valid(demod_valid),.in_channel(demod_channel),
  .usb_audio(usb_audio),.lsb_audio(lsb_audio),.gain_shifts(audio_gains),.lsb_modes(lsb_modes),
  .audio_out(audio_out),.out_valid(audio_valid),.audio_clip(audio_clip),.out_channel(audio_channel));
 ssb_audio_stream_16ch_bd audio_stream(.clk128(clk128),.bus_clk(bus_clk),.locked(locked),
  .audio_valid(audio_valid),.audio_out(audio_out),.audio_channel(audio_channel),
  .stream_open(audio_open),.rden(audio_rden),.data(audio_data),.empty(audio_empty),.overflow(stream_overflow));
 assign audio_overflow=stream_overflow | mux_overrun | fir_overrun | demod_overrun;
 capture_snapshot_16ch_bd snapshot(.clk128(clk128),.bus_clk(bus_clk),.locked(locked),
  .stream_open(stream_open),.rden(rden),.capture_open(capture_open),
  .capture_wideband(capture_wideband),.sample_in(selected_sample),.sample_valid(selected_valid),
  .tune_phases(tune_phases),.selected_channel(selected_channel),.pan_gain_shift(pan_gain_shift),
  .data(data),.empty(empty),.eof(eof));
endmodule
