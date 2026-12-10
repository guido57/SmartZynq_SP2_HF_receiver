# Create and validate the hierarchical ADC block design. NO synthesis/implementation.
set root [file normalize [file join [file dirname [info script]] ..]]
if {![info exists work]} {set work "$root/build/bd_ssb"}
if {[file exists $work]} {error "build/bd_ssb already exists; open its project instead of overwriting it"}
file mkdir "$root/build"
file copy "$root/vendor/xillinux-eval-SmartZynq-SP2-1.0b" $work
file copy -force "$root/rtl/bd/xillydemo_bd_top.v" "$work/verilog/src/xillydemo.v"
source "$work/verilog/xillydemo-vivado.tcl"
remove_files [get_files -all *fifo_32x512.xci]
foreach f {xillybus_ssb_endpoints_bd.sv tunable_simulator_bd.sv external_adc64_bd.sv ssb_receiver_bd.sv adc_source_control_ssb_bd.sv ssb_snapshot_bd.sv ddc_core_bd.sv ssb_demod_bd.sv post_gain_clip_bd.sv audio_gain_clip_bd.sv ssb_audio_stream_bd.sv ddc_gain_frontend_bd.sv shared_fir_bd.sv adc_clock_output64_bd.sv} {
 add_files -norecurse "$root/rtl/bd/$f"
}
add_files -norecurse "$root/rtl/ddc/ddc_64m_to_8k.sv"
add_files -norecurse "$root/rtl/ddc/ft8_virtual_rf_tunable.sv"
foreach f {ddc_fir_64k.mem ddc_fir_sharp_64k.mem ddc_64m_to_64k.sv shared_fir_decimator.sv shared_ssb_demod.sv ssb_hilbert_8k.mem} {add_files -norecurse "$root/rtl/ddc/$f"}
set_property verilog_define {DDC_PHASE_INCREMENT_INPUT} [get_filesets sources_1]
set_property XPM_LIBRARIES {XPM_CDC XPM_MEMORY XPM_FIFO} [current_project]
foreach f {ft8_virtual_rf_core.sv ad9248_emulator.sv ad9248_clock_gen.sv adc_input.sv sine_lut.mem} {
 add_files -norecurse "$root/rtl/adc_simulator/$f"
}
set_property source_mgmt_mode All [current_project]
update_compile_order -fileset sources_1
open_bd_design [get_files *vivado_system.bd]
# Replace an external port by an internal module connection, retaining its nets.
proc internalize_pin {port target} {
 set obj [get_bd_ports $port]
 set names {}
 foreach pin [get_bd_pins -of_objects [get_bd_nets -of_objects $obj]] {lappend names [format %s $pin]}
 puts "Internalizing $port -> $target via $names"
 delete_bd_objs $obj
 foreach name $names {connect_bd_net [get_bd_pins $target] [get_bd_pins $name]}
}
proc internalize_bus {port target} {
 set obj [get_bd_intf_ports $port]
 set pins [get_bd_intf_pins -of_objects [get_bd_intf_nets -of_objects $obj]]
 delete_bd_objs $obj
 connect_bd_intf_net [get_bd_intf_pins $target] {*}$pins
}
create_bd_cell -type module -reference xillybus_ssb_endpoints_bd endpoints
create_bd_cell -type module -reference tunable_simulator_bd FT8_simulator
create_bd_cell -type module -reference external_adc64_bd External_ADC_input
create_bd_cell -type hier DDC_receiver
current_bd_instance /DDC_receiver
create_bd_cell -type module -reference adc_source_control_ssb_bd ADC_source_switch
create_bd_cell -type module -reference ddc_gain_frontend_bd DDC
create_bd_cell -type module -reference shared_fir_bd Channel_filter
source "$root/scripts/ssb_demod_hierarchy.tcl"
create_ssb_demod_hierarchy SSB_demodulator
create_bd_cell -type module -reference ssb_audio_stream_bd SSB_audio_stream
create_bd_cell -type ip -vlnv xilinx.com:ip:xlconstant:1.1 channel_zero
set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {0}] [get_bd_cells channel_zero]
connect_bd_net [get_bd_pins channel_zero/dout] [get_bd_pins Channel_filter/in_channel]
connect_bd_net [get_bd_pins ADC_source_switch/clk128] [get_bd_pins Channel_filter/clk128]
create_bd_cell -type module -reference ssb_snapshot_bd Snapshot_buffer
foreach pin {clk128 bus_clk locked stream_open rden config_toggle simulated_valid external_valid} {
 create_bd_pin -dir I $pin
}
create_bd_pin -dir I -from 111 -to 0 receiver_config
foreach pin {simulated_sample external_sample} {create_bd_pin -dir I -from 13 -to 0 $pin}
foreach pin {simulator_run active_external empty eof} {create_bd_pin -dir O $pin}
create_bd_pin -dir O -from 47 -to 0 simulator_phase
create_bd_pin -dir O -from 31 -to 0 data
foreach pin {clk128 locked stream_open config_toggle receiver_config simulated_sample external_sample simulated_valid external_valid simulator_run active_external simulator_phase} {
 connect_bd_net [get_bd_pins $pin] [get_bd_pins ADC_source_switch/$pin]
}
foreach pin {clk128 bus_clk locked stream_open rden data empty eof} {
 connect_bd_net [get_bd_pins $pin] [get_bd_pins Snapshot_buffer/$pin]
}
foreach pin {capture_open iq_mode selected_sample selected_valid} {
 connect_bd_net [get_bd_pins ADC_source_switch/$pin] [get_bd_pins Snapshot_buffer/$pin]
}
foreach {src dst} {clk128 clk128 selected_sample sample_in selected_valid sample_valid tune_phase phase_increment_in} {
 connect_bd_net [get_bd_pins ADC_source_switch/$src] [get_bd_pins DDC/$dst]
}
connect_bd_net [get_bd_pins ADC_source_switch/pre_gain_shift] [get_bd_pins DDC/pre_gain_shift]
connect_bd_net [get_bd_pins ADC_source_switch/post_gain_shift] [get_bd_pins SSB_demodulator/post_gain_shift]
connect_bd_net [get_bd_pins ADC_source_switch/audio_gain_shift] [get_bd_pins SSB_demodulator/audio_gain_shift]
foreach {src dst} {i_out in_i q_out in_q output_valid in_valid} {
 connect_bd_net [get_bd_pins DDC/$src] [get_bd_pins Channel_filter/$dst]
}
foreach {src dst} {out_i ddc_i out_q ddc_q out_valid ddc_valid} {
 connect_bd_net -net $dst [get_bd_pins Channel_filter/$src] [get_bd_pins Snapshot_buffer/$dst]
}
connect_bd_net [get_bd_pins ADC_source_switch/clk128] [get_bd_pins SSB_demodulator/clk128]
foreach {src dst} {out_i in_i out_q in_q out_valid in_valid} {
 connect_bd_net [get_bd_pins Channel_filter/$src] [get_bd_pins SSB_demodulator/$dst]
}
foreach name {audio_enable pair_mode} {
 connect_bd_net [get_bd_pins ADC_source_switch/$name] [get_bd_pins Snapshot_buffer/$name]
}
foreach {src dst} {audio_out audio_out out_valid audio_valid} {
 connect_bd_net [get_bd_pins SSB_demodulator/$src] [get_bd_pins Snapshot_buffer/$dst]
}
foreach {src dst} {clip pre_clip} { connect_bd_net [get_bd_pins DDC/$src] [get_bd_pins ADC_source_switch/$dst] }
foreach {src dst} {clip post_clip} { connect_bd_net [get_bd_pins SSB_demodulator/$src] [get_bd_pins ADC_source_switch/$dst] }
foreach {src dst} {audio_clip audio_clip} { connect_bd_net [get_bd_pins SSB_demodulator/$src] [get_bd_pins ADC_source_switch/$dst] }
connect_bd_net [get_bd_pins ADC_source_switch/clk128] [get_bd_pins SSB_audio_stream/clk128]
connect_bd_net [get_bd_pins Snapshot_buffer/bus_clk] [get_bd_pins SSB_audio_stream/bus_clk]
connect_bd_net [get_bd_pins Snapshot_buffer/locked] [get_bd_pins SSB_audio_stream/locked]
connect_bd_net [get_bd_pins ADC_source_switch/lsb_mode] [get_bd_pins SSB_demodulator/lsb_mode]
foreach {src dst} {audio_out audio_out out_valid audio_valid} {
 connect_bd_net [get_bd_pins SSB_demodulator/$src] [get_bd_pins SSB_audio_stream/$dst]
}
foreach {name dir} {audio_data O audio_empty O audio_overflow O audio_open I audio_rden I} {
 if {$name eq "audio_data"} {create_bd_pin -dir O -from 7 -to 0 $name} else {create_bd_pin -dir $dir $name}
}
foreach {port pin} {audio_data data audio_empty empty audio_overflow overflow audio_open stream_open audio_rden rden} {
 connect_bd_net [get_bd_pins $port] [get_bd_pins SSB_audio_stream/$pin]
}
current_bd_instance /
create_bd_cell -type module -reference adc_clock_output64_bd ADC_clock_output
create_bd_cell -type ip -vlnv [lindex [get_ipdefs -all xilinx.com:ip:clk_wiz:*] end] adc_clocks
set_property -dict [list CONFIG.PRIM_IN_FREQ {100.000} CONFIG.PRIM_SOURCE {Global_buffer} CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {128.000} CONFIG.USE_RESET {false} CONFIG.CLKOUT2_USED {true} CONFIG.CLKOUT2_REQUESTED_OUT_FREQ {64.000}] [get_bd_cells adc_clocks]
internalize_bus xillybus_M_AXI endpoints/M_AXI_ACP
internalize_bus xillybus_S_AXI endpoints/S_AXI
internalize_pin xillybus_bus_clk endpoints/bus_clk
internalize_pin xillybus_bus_rst_n endpoints/bus_rst_n
internalize_pin xillybus_host_interrupt endpoints/host_interrupt
foreach signal {user_addr user_clk user_irq user_rd_data user_rden user_wr_data user_wren user_wstrb} {
 internalize_pin $signal endpoints/$signal
}
connect_bd_net [get_bd_pins endpoints/bus_clk] [get_bd_pins adc_clocks/clk_in1] [get_bd_pins DDC_receiver/bus_clk]
connect_bd_net [get_bd_pins adc_clocks/clk_out1] [get_bd_pins FT8_simulator/clk128] [get_bd_pins External_ADC_input/clk128] [get_bd_pins DDC_receiver/clk128]
connect_bd_net [get_bd_pins adc_clocks/clk_out2] [get_bd_pins External_ADC_input/clk_adc] [get_bd_pins ADC_clock_output/clk_adc]
connect_bd_net [get_bd_pins adc_clocks/locked] [get_bd_pins External_ADC_input/locked] [get_bd_pins DDC_receiver/locked] [get_bd_pins ADC_clock_output/locked]
foreach name {audio_data audio_empty audio_overflow audio_open audio_rden} {
 connect_bd_net [get_bd_pins endpoints/$name] [get_bd_pins DDC_receiver/$name]
}
connect_bd_net [get_bd_pins endpoints/receiver_config] [get_bd_pins DDC_receiver/receiver_config]
connect_bd_net [get_bd_pins DDC_receiver/ADC_source_switch/clip_flags] [get_bd_pins endpoints/clip_flags]
foreach name {clip_count_req clip_count_select clip_count_ack clip_count_snapshot} {
 connect_bd_net [get_bd_pins DDC_receiver/ADC_source_switch/$name] [get_bd_pins endpoints/$name]
}
foreach name {ft8_symbols ft8_commit ft8_ack} {
 connect_bd_net [get_bd_pins endpoints/$name] [get_bd_pins FT8_simulator/$name]
}
connect_bd_net [get_bd_pins endpoints/config_toggle] [get_bd_pins DDC_receiver/config_toggle]
connect_bd_net [get_bd_pins DDC_receiver/simulator_phase] [get_bd_pins FT8_simulator/phase_increment]
foreach {endpoint capture} {user_r_read_32_open stream_open user_r_read_32_rden rden user_r_read_32_data data user_r_read_32_empty empty user_r_read_32_eof eof} {
 connect_bd_net [get_bd_pins endpoints/$endpoint] [get_bd_pins DDC_receiver/$capture]
}
connect_bd_net [get_bd_pins DDC_receiver/simulator_run] [get_bd_pins FT8_simulator/run]
connect_bd_net [get_bd_pins FT8_simulator/sample] [get_bd_pins DDC_receiver/simulated_sample]
connect_bd_net [get_bd_pins FT8_simulator/valid] [get_bd_pins DDC_receiver/simulated_valid]
connect_bd_net [get_bd_pins External_ADC_input/sample] [get_bd_pins DDC_receiver/external_sample]
connect_bd_net [get_bd_pins External_ADC_input/valid] [get_bd_pins DDC_receiver/external_valid]
create_bd_port -dir I -from 13 -to 0 adc_data
create_bd_port -dir I adc_otra
create_bd_port -dir O adc_clka
create_bd_port -dir O adc_clkb
create_bd_port -dir O -from 3 -to 0 GPIO_LED
foreach {port pin} {adc_data External_ADC_input/adc_data adc_otra External_ADC_input/adc_otra adc_clka ADC_clock_output/clka adc_clkb ADC_clock_output/clkb GPIO_LED endpoints/GPIO_LED} {
 connect_bd_net [get_bd_ports $port] [get_bd_pins $pin]
}
# Original CPU register offsets remain at 0x50000000, 0x50001000, 0x50002000.
# The core's AXI ports replace the previously exported AXI ports.
assign_bd_address -offset 0x00000000 -range 4G -target_address_space [get_bd_addr_spaces endpoints/M_AXI_ACP] [get_bd_addr_segs xillybus_ip_0/xillybus_M_AXI/reg0]
set cfg_segments [get_bd_addr_segs -of_objects [get_bd_intf_pins endpoints/S_AXI]]
puts "Core register segments: $cfg_segments"
if {[llength $cfg_segments] != 1} {error "Expected one core register segment; available: [get_bd_addr_segs]"}
assign_bd_address -offset 0x00000000 -range 64K -target_address_space [get_bd_addr_spaces xillybus_ip_0/xillybus_S_AXI] $cfg_segments
group_bd_cells Xillybus [get_bd_cells {endpoints xillybus_ip_0 xillybus_lite_0}]
group_bd_cells PS_system [get_bd_cells {processing_system7_0 processing_system7_0_axi_periph rst_processing_system7_0_100M xillyvga_0 xlconcat_0 gmii_to_rgmii_0 util_vector_logic_0 adc_clocks}]
# The project-owned VGA IP declares and carries its FIFO dependency.
source "$root/scripts/use_managed_vga_ip.tcl"
validate_bd_design
regenerate_bd_layout
save_bd_design
file mkdir "$root/build/bd_ddc_diagrams"
# Diagram image export is done by open_adc_block_design.tcl in GUI mode.
write_bd_tcl -force "$root/build/bd_ddc_diagrams/vivado_system.tcl"
# Keep design sources available for inspection; do not generate or launch runs.
update_compile_order -fileset sources_1
puts "READY: $work/verilog/vivado/xillydemo.xpr"
puts "No synthesis or implementation was run."
