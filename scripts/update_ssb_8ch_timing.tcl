# Refresh the existing eight-channel GUI canvas after the timing pipeline fix.
# Preserve its other settings; no synthesis or implementation is launched.
set root [file normalize [file join [file dirname [info script]] ..]]
if {[current_project -quiet] eq ""} {error "Open the eight-channel receiver project first"}
open_bd_design [get_files *vivado_system.bd]
if {![llength [get_bd_cells -quiet /DDC_receiver/Channel_mux]]} {error "This is not the eight-channel design"}
write_bd_tcl -force /tmp/ssb_8ch_before_timing_[clock seconds].tcl
set frontend_source "$root/rtl/multichannel/ddc_frontend_8ch_bd.sv"
if {![llength [get_files -quiet $frontend_source]]} {add_files -norecurse $frontend_source}
update_compile_order -fileset sources_1
for {set ch 0} {$ch<8} {incr ch} {
 set rx /DDC_receiver/RX$ch
 set cell [get_bd_cells $rx/DDC]
 if {[get_property VLNV $cell] ne "xilinx.com:module_ref:ddc_frontend_8ch_bd:1.0"} {
  delete_bd_objs $cell
  current_bd_instance $rx
  create_bd_cell -type module -reference ddc_frontend_8ch_bd DDC
  current_bd_instance /
  foreach pin {clk128 sample_valid sample_in i_out q_out output_valid clip} {
   connect_bd_net [get_bd_pins $rx/$pin] [get_bd_pins $rx/DDC/$pin]
  }
  connect_bd_net [get_bd_pins $rx/tune_phase] [get_bd_pins $rx/DDC/phase_increment_in]
  connect_bd_net [get_bd_pins $rx/pre_gain] [get_bd_pins $rx/DDC/pre_gain_shift]
 }
}
update_module_reference [get_ips -filter {IPDEF =~ xilinx.com:module_ref:*}]
set destination [get_bd_pins /DDC_receiver/Shared_SSB_demod/in_channel]
set old_net [get_bd_nets -quiet -of_objects $destination]
if {[llength $old_net]} {disconnect_bd_net $old_net $destination}
connect_bd_net [get_bd_pins /DDC_receiver/Post_gain_clip/out_channel] $destination
set constraint_source "$root/constraints/ssb_8ch.xdc"
if {![llength [get_files -quiet $constraint_source]]} {add_files -fileset constrs_1 -norecurse $constraint_source}
validate_bd_design
save_bd_design
generate_target all [get_files *vivado_system.bd]
update_compile_order -fileset sources_1
puts "READY: local ADC input registers, pipelined gains/tags and targeted CDC constraints applied. Rerun synthesis and implementation."
