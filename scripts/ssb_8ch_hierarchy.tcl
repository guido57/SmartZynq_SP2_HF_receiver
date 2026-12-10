# Eight independent NCO/mixer/CIC frontends with shared tagged FIR and Hilbert.
proc create_ssb_8ch_hierarchy {name} {
 set parent [current_bd_instance .]
 create_bd_cell -type hier $name
 current_bd_instance $name
 foreach pin {clk128 bus_clk} {create_bd_pin -dir I -type clk $pin}
 foreach pin {locked stream_open rden config_toggle simulated_valid external_valid audio_open audio_rden} {create_bd_pin -dir I $pin}
 create_bd_pin -dir I -from 3 -to 0 pan_gain_shift
 create_bd_pin -dir I capture_wideband
 create_bd_pin -dir I -from 895 -to 0 receiver_banks
 create_bd_pin -dir I -from 2 -to 0 capture_channel
 foreach pin {simulated_sample external_sample} {create_bd_pin -dir I -from 13 -to 0 $pin}
 foreach pin {simulator_run active_external empty eof audio_empty audio_overflow config_ack} {create_bd_pin -dir O $pin}
 create_bd_pin -dir O -from 47 -to 0 simulator_phase
 create_bd_pin -dir O -from 31 -to 0 data
 create_bd_pin -dir O -from 7 -to 0 audio_data
 create_bd_cell -type module -reference receiver_control_8ch_bd ADC_source_switch
 create_bd_cell -type module -reference ddc_channel_mux_bd Channel_mux
 create_bd_cell -type module -reference shared_fir_bd Channel_filter
 set_property -dict [list CONFIG.CHANNELS 8 CONFIG.CH_BITS 3] [get_bd_cells Channel_filter]
 create_bd_cell -type module -reference ssb_post_gain_8ch_bd Post_gain_clip
 create_bd_cell -type module -reference shared_ssb_demod Shared_SSB_demod
 set_property -dict [list CONFIG.CHANNELS 8 CONFIG.CH_BITS 3] [get_bd_cells Shared_SSB_demod]
 create_bd_cell -type module -reference ssb_audio_gain_8ch_bd Audio_gain_clip
 create_bd_cell -type module -reference ssb_audio_stream_8ch_bd SSB_audio_stream
 create_bd_cell -type module -reference capture_snapshot_8ch_bd Snapshot_capture
 create_bd_cell -type module -reference ssb_pipeline_status_8ch_bd Pipeline_status
 foreach pin {clk128 locked stream_open audio_open config_toggle receiver_banks capture_channel simulated_sample external_sample simulated_valid external_valid simulator_run active_external simulator_phase config_ack} {
  connect_bd_net [get_bd_pins $pin] [get_bd_pins ADC_source_switch/$pin]
 }
 foreach {port pin} {clk128 clk128 bus_clk bus_clk locked locked stream_open stream_open rden rden data data empty empty eof eof} {
  connect_bd_net [get_bd_pins $port] [get_bd_pins Snapshot_capture/$pin]
 }
foreach {src dst} {selected_sample sample_in selected_valid sample_valid tune_phases tune_phases selected_channel selected_channel} {
  connect_bd_net [get_bd_pins ADC_source_switch/$src] [get_bd_pins Snapshot_capture/$dst]
 }
connect_bd_net [get_bd_pins pan_gain_shift] [get_bd_pins Snapshot_capture/pan_gain_shift]
connect_bd_net [get_bd_pins capture_wideband] [get_bd_pins Snapshot_capture/capture_wideband]
connect_bd_net [get_bd_pins stream_open] [get_bd_pins Snapshot_capture/capture_open]
 foreach {port pin} {clk128 clk128 bus_clk bus_clk locked locked audio_open stream_open audio_rden rden audio_data data audio_empty empty} {connect_bd_net [get_bd_pins $port] [get_bd_pins SSB_audio_stream/$pin]}
 foreach module {Channel_mux Channel_filter Post_gain_clip Audio_gain_clip} {connect_bd_net [get_bd_pins clk128] [get_bd_pins $module/clk128]}
 connect_bd_net [get_bd_pins clk128] [get_bd_pins Shared_SSB_demod/clk]
 foreach {name width} {i_collect 32 q_collect 32 valid_collect 1 clip_collect 1} {
  create_bd_cell -type ip -vlnv xilinx.com:ip:xlconcat:2.1 $name
  set_property -dict [list CONFIG.NUM_PORTS 8] [get_bd_cells $name]
  for {set ch 0} {$ch<8} {incr ch} {set_property CONFIG.IN${ch}_WIDTH $width [get_bd_cells $name]}
 }
 for {set ch 0} {$ch<8} {incr ch} {
  create_bd_cell -type hier RX$ch
  current_bd_instance RX$ch
  create_bd_cell -type module -reference ddc_frontend_8ch_bd DDC
  foreach pin {clk128 sample_valid} {create_bd_pin -dir I $pin}
  create_bd_pin -dir I -from 13 -to 0 sample_in
  create_bd_pin -dir I -from 47 -to 0 tune_phase
  create_bd_pin -dir I -from 3 -to 0 pre_gain
  foreach pin {i_out q_out} {create_bd_pin -dir O -from 31 -to 0 $pin}
  foreach pin {output_valid clip} {create_bd_pin -dir O $pin}
  foreach pin {clk128 sample_valid sample_in i_out q_out output_valid clip} {connect_bd_net [get_bd_pins $pin] [get_bd_pins DDC/$pin]}
  connect_bd_net [get_bd_pins tune_phase] [get_bd_pins DDC/phase_increment_in]
  connect_bd_net [get_bd_pins pre_gain] [get_bd_pins DDC/pre_gain_shift]
  current_bd_instance ..
  connect_bd_net [get_bd_pins clk128] [get_bd_pins RX$ch/clk128]
  connect_bd_net [get_bd_pins ADC_source_switch/selected_sample] [get_bd_pins RX$ch/sample_in]
  connect_bd_net [get_bd_pins ADC_source_switch/selected_valid] [get_bd_pins RX$ch/sample_valid]
  foreach {label bus width total target} {Tune tune_phases 48 384 tune_phase Pre_gain pre_gains 4 32 pre_gain} {
   set cell RX${ch}_${label}
   create_bd_cell -type ip -vlnv xilinx.com:ip:xlslice:1.0 $cell
   set_property -dict [list CONFIG.DIN_WIDTH $total CONFIG.DIN_FROM [expr {($ch+1)*$width-1}] CONFIG.DIN_TO [expr {$ch*$width}] CONFIG.DOUT_WIDTH $width] [get_bd_cells $cell]
   connect_bd_net [get_bd_pins ADC_source_switch/$bus] [get_bd_pins $cell/Din]
   connect_bd_net [get_bd_pins $cell/Dout] [get_bd_pins RX$ch/$target]
  }
  foreach {pin collect} {i_out i_collect q_out q_collect output_valid valid_collect clip clip_collect} {
   connect_bd_net [get_bd_pins RX$ch/$pin] [get_bd_pins $collect/In$ch]
  }
 }
 foreach {collect pin} {i_collect in_i q_collect in_q valid_collect in_valid} {connect_bd_net [get_bd_pins $collect/dout] [get_bd_pins Channel_mux/$pin]}
 connect_bd_net [get_bd_pins clip_collect/dout] [get_bd_pins ADC_source_switch/pre_clip]
 foreach pin {i q valid channel} {connect_bd_net [get_bd_pins Channel_mux/out_$pin] [get_bd_pins Channel_filter/in_$pin]}
 foreach pin {i q valid channel} {connect_bd_net [get_bd_pins Channel_filter/out_$pin] [get_bd_pins Post_gain_clip/in_$pin]}
 # Post gain carries its tag through the same registers as I/Q/valid.
 foreach pin {i q valid channel} {connect_bd_net [get_bd_pins Post_gain_clip/out_$pin] [get_bd_pins Shared_SSB_demod/in_$pin]}
 connect_bd_net [get_bd_pins ADC_source_switch/post_gains] [get_bd_pins Post_gain_clip/gain_shifts]
 connect_bd_net [get_bd_pins Post_gain_clip/clip] [get_bd_pins ADC_source_switch/post_clip]
 connect_bd_net [get_bd_pins Post_gain_clip/clip_channel] [get_bd_pins ADC_source_switch/post_clip_channel]
 foreach pin {usb_audio lsb_audio} {connect_bd_net [get_bd_pins Shared_SSB_demod/$pin] [get_bd_pins Audio_gain_clip/$pin]}
 foreach pin {valid channel} {connect_bd_net [get_bd_pins Shared_SSB_demod/out_$pin] [get_bd_pins Audio_gain_clip/in_$pin]}
 connect_bd_net [get_bd_pins ADC_source_switch/audio_gains] [get_bd_pins Audio_gain_clip/gain_shifts]
 connect_bd_net [get_bd_pins ADC_source_switch/lsb_modes] [get_bd_pins Audio_gain_clip/lsb_modes]
 connect_bd_net [get_bd_pins Audio_gain_clip/audio_clip] [get_bd_pins ADC_source_switch/audio_clip]
 connect_bd_net [get_bd_pins Audio_gain_clip/out_channel] [get_bd_pins ADC_source_switch/audio_clip_channel] [get_bd_pins SSB_audio_stream/audio_channel]
 connect_bd_net [get_bd_pins Audio_gain_clip/audio_out] [get_bd_pins SSB_audio_stream/audio_out]
 connect_bd_net [get_bd_pins Audio_gain_clip/out_valid] [get_bd_pins SSB_audio_stream/audio_valid]
 foreach {src dst} {Channel_mux/overrun mux_overrun Channel_filter/overrun fir_overrun Shared_SSB_demod/overrun demod_overrun SSB_audio_stream/overflow stream_overflow} {connect_bd_net [get_bd_pins $src] [get_bd_pins Pipeline_status/$dst]}
 connect_bd_net [get_bd_pins Pipeline_status/fault] [get_bd_pins audio_overflow]
 current_bd_instance $parent
}
