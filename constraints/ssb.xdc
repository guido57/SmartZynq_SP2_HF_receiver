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
set_false_path -to [get_pins -hierarchical -filter {NAME =~ *Snapshot_buffer*pair_meta_reg/D}]

# Stable symbol bank crosses with a synchronized commit/ack handshake.
set_false_path -to [get_pins -hierarchical -filter {NAME =~ *FT8_simulator*commit_meta_reg/D}]
set_false_path -to [get_pins -hierarchical -filter {NAME =~ *Xillybus*ft8_ack_meta_reg/D}]
set_false_path -to [get_pins -hierarchical -filter {NAME =~ *FT8_simulator*active_symbols_reg*/D}]
