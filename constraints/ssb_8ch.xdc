# AD9248-65: 2..6 ns output delay; provisional 0..3 ns combined
# outbound clock/return data PCB+cable delay. Capture next rising edge.
set forwarded_c [get_pins -hierarchical -filter {NAME =~ *ADC_clock_output*clock_forward/C}]
create_generated_clock -name adc_clka_forwarded -source $forwarded_c -divide_by 1 [get_ports {J6[32]}]
set adc_data_ports [get_ports {J6[18] J6[19] J6[20] J6[21] J6[22] J6[23] J6[24] J6[25] J6[26] J6[27] J6[28] J6[29] J6[30] J6[31] J6[33]}]
set_input_delay -clock adc_clka_forwarded -max 9.0 $adc_data_ports
set_input_delay -clock adc_clka_forwarded -min 2.0 $adc_data_ports
set control_sync [get_pins -hierarchical -filter {NAME =~ *DDC_receiver*op1_reg/D || NAME =~ *DDC_receiver*ready1_reg/D || NAME =~ *DDC_receiver*cfg_meta_reg/D}]
set_false_path -to $control_sync
# Committed configuration bank is stable before the synchronized toggle is
# acted on (minimum two clk128 periods). Bound that bundled-data path.
set config_source [get_cells -hierarchical -filter {NAME =~ *Xillybus*endpoints*receiver_banks_reg*}]
set config_target [get_cells -hierarchical -filter {NAME =~ *DDC_receiver*config_active_reg*}]
set_max_delay -datapath_only 15.0 -from $config_source -to $config_target
# Readout mode is stable for an entire capture before ready enables reading.
set_false_path -to [get_pins -hierarchical -filter {NAME =~ *DDC_receiver*bus_iq_reg/D}]

set_false_path -to [get_pins -hierarchical -filter {NAME =~ *SSB_audio_stream*sopen_meta_reg/D}]
set_false_path -to [get_pins -hierarchical -filter {NAME =~ *Xillybus*audio_overflow_meta_reg/D}]
# Sticky clip flags cross into the bus clock through clip_meta/clip_sync.
# Only the first synchronizer stage is asynchronous; keep the second timed.
set_false_path -to [get_pins -hierarchical -filter {NAME =~ *Xillybus*clip_meta_reg*/D}]
set_false_path -to [get_pins -hierarchical -filter {NAME =~ *DDC_receiver*count_req_meta_reg/D || NAME =~ *Xillybus*clip_count_ack_meta_reg/D}]
# Request/acknowledge hold both selection and snapshot stable throughout the
# crossing. Bound bundled-data paths instead of excluding them from timing.
set_max_delay -datapath_only 15.0 -from [get_cells -hierarchical -filter {NAME =~ *Xillybus*clip_count_select_reg* && REF_NAME =~ FD*}] -to [get_cells -hierarchical -filter {NAME =~ *DDC_receiver*clip_count_snapshot_reg* && REF_NAME =~ FD*}]
set_max_delay -datapath_only 15.0 -from [get_cells -hierarchical -filter {NAME =~ *DDC_receiver*clip_count_snapshot_reg* && REF_NAME =~ FD*}] -to [get_cells -hierarchical -filter {NAME =~ *Xillybus*mem_8_data_reg* && REF_NAME =~ FD*}]

# Stable symbol bank crosses with a synchronized commit/ack handshake.
set_false_path -to [get_pins -hierarchical -filter {NAME =~ *FT8_simulator*commit_meta_reg/D}]
set_false_path -to [get_pins -hierarchical -filter {NAME =~ *Xillybus*ft8_ack_meta_reg/D}]
set_false_path -to [get_pins -hierarchical -filter {NAME =~ *FT8_simulator*active_symbols_reg*/D}]

# Eight-channel bank selection is held while either stream is open. The host
# must wait for the config ACK before opening a stream (see project README).
set_max_delay -datapath_only 15.0 -from [get_cells -hierarchical -filter {NAME =~ *Xillybus*endpoints*capture_channel_reg* && REF_NAME =~ FD*}] -to [get_cells -hierarchical -filter {NAME =~ *DDC_receiver*selected_channel_reg* && REF_NAME =~ FD*}]

# Additional first synchronizer stages used only in the eight-channel design.
# Keep their second stages timed; transfers use the synchronizer handshake,
# not the closest 100/128 MHz clock edges.
set_false_path -to [get_pins -hierarchical -filter {NAME =~ *Xillybus*cfg_ack_meta_reg/D || NAME =~ *DDC_receiver*aop1_reg/D}]
# read_32_open is asynchronous to clk128.  Panadapter capture uses this
# two-flop synchronizer; exempt its first stage only.
set_false_path -to [get_pins -hierarchical -filter {NAME =~ *DDC_receiver*Panadapter*capture_meta_reg/D || NAME =~ *DDC_receiver*Snapshot_capture*pan*capture_meta_reg/D || NAME =~ *DDC_receiver*Snapshot_capture*mode_meta_reg/D || NAME =~ *DDC_receiver*Snapshot_capture*capture_meta_reg/D || NAME =~ *DDC_receiver*Snapshot_capture*pan*gain_meta_reg*/D}]
# Channel selection is held until the clip-snapshot request/ACK completes,
# exactly like clip_count_select. The snapshot is sampled only after the
# request has traversed two clk128 synchronizer stages.
set_max_delay -datapath_only 15.0 -from [get_cells -hierarchical -filter {NAME =~ *Xillybus*endpoints*capture_channel_reg* && REF_NAME =~ FD*}] -to [get_cells -hierarchical -filter {NAME =~ *DDC_receiver*clip_count_snapshot_reg* && REF_NAME =~ FD*}]
