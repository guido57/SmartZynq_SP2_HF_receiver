// Select only the requested channel for the finite read32 snapshot.
module ssb_snapshot_select_16ch_bd(
 input wire [3:0] selected_channel,iq_channel,audio_channel,
 input wire iq_valid,audio_valid,
 output wire selected_iq_valid,selected_audio_valid
);
 assign selected_iq_valid=iq_valid && iq_channel==selected_channel;
 assign selected_audio_valid=audio_valid && audio_channel==selected_channel;
endmodule

module ssb_pipeline_status_16ch_bd(
 input wire mux_overrun,fir_overrun,demod_overrun,stream_overflow,
 output wire fault
);
 assign fault=mux_overrun | fir_overrun | demod_overrun | stream_overflow;
endmodule
