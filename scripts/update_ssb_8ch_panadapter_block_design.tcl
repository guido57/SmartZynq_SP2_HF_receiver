# Add the shared panadapter to an existing eight-channel Block Design.
# This changes only the finite read_32 source.  The tagged read_8 audio path
# and all eight receiver DDCs remain connected as they were.
set root [file normalize [file join [file dirname [info script]] ..]]
if {![info exists work]} {set work "$root/vivado/projects/hf_ssb_receiver_8ch/project"}
set project "$work/verilog/vivado/xillydemo.xpr"
if {![file exists $project]} {error "Project not found: $project"}
open_project $project
set pan_source "$root/rtl/multichannel/panadapter_bd.sv"
if {[llength [get_files -quiet $pan_source]] == 0} {add_files -norecurse $pan_source}
update_compile_order -fileset sources_1
open_bd_design [get_files *vivado_system.bd]

set hier DDC_receiver
set pan $hier/Panadapter
set endpoints [get_bd_cells -hierarchical -filter {NAME =~ *endpoints}]
if {[llength $endpoints] != 1} {error "Expected one endpoints cell; found: $endpoints"}
# Vivado cannot refresh this module reference after Xillybus has grouped it.
# Recreate just this cell and reconnect every prior net by its leaf pin name.
if {[llength [get_bd_pins -quiet $endpoints/pan_gain_shift]] == 0} {
 set endpoint_parent [get_property PARENT $endpoints]
 set saved_nets {}
 foreach old_pin [get_bd_pins -of_objects $endpoints] {
  set old_nets [get_bd_nets -of_objects $old_pin]
  if {[llength $old_nets] == 1} {
   set leaf [get_property NAME $old_pin]
   regsub {^.*/} $leaf {} leaf
   lappend saved_nets [list $leaf [get_property NAME $old_nets]]
  }
 }
 current_bd_instance $endpoint_parent
 delete_bd_objs $endpoints
 create_bd_cell -type module -reference xillybus_ssb_8ch_endpoints_bd endpoints
 foreach item $saved_nets {
  lassign $item leaf net_name
  set net [get_bd_nets -quiet $net_name]
  if {[llength $net] == 1 && [llength [get_bd_pins -quiet endpoints/$leaf]] == 1} {
   connect_bd_net $net [get_bd_pins endpoints/$leaf]
  }
 }
 current_bd_instance /
 set endpoints [get_bd_cells -hierarchical -filter {NAME =~ *endpoints}]
}
# The nested panadapter reference has the same refresh limitation. Recreate
# it inside DDC_receiver while retaining all existing endpoint nets.
current_bd_instance [get_bd_cells $hier]
set saved_nets {}
foreach old_pin [get_bd_pins -of_objects [get_bd_cells Panadapter]] {
 set old_nets [get_bd_nets -of_objects $old_pin]
 if {[llength $old_nets] == 1} {
  set leaf [get_property NAME $old_pin]
  regsub {^.*/} $leaf {} leaf
  lappend saved_nets [list $leaf [get_property NAME $old_nets]]
 }
}
delete_bd_objs [get_bd_cells Panadapter]
create_bd_cell -type module -reference panadapter_bd Panadapter
foreach item $saved_nets {
 lassign $item leaf net_name
 regsub {^.*/} $net_name {} net_name
 set net [get_bd_nets -quiet $net_name]
 set peers [get_bd_pins -of_objects $net]
 if {[llength $peers] >= 1 && [llength [get_bd_pins -quiet Panadapter/$leaf]] == 1} {
  connect_bd_net {*}$peers [get_bd_pins Panadapter/$leaf]
 }
}
current_bd_instance /
current_bd_instance [get_bd_cells $hier]
if {[llength [get_bd_pins -quiet pan_gain_shift]] == 0} {
 create_bd_pin -dir I -from 3 -to 0 pan_gain_shift
}
connect_bd_net [get_bd_pins pan_gain_shift] [get_bd_pins Panadapter/pan_gain_shift]
current_bd_instance /

# read_32 was formerly driven by the selected narrowband snapshot.  Preserve
# it in the hierarchy for future use, but make the endpoint ports panadapter's
# finite interleaved-I/Q capture.
foreach pin {data empty eof} {
 set snapshot_net [get_bd_nets -of_objects [get_bd_pins $hier/Snapshot_buffer/$pin]]
 disconnect_bd_net $snapshot_net [get_bd_pins $hier/Snapshot_buffer/$pin]
 connect_bd_net [get_bd_pins $hier/Panadapter/$pin] [get_bd_pins $hier/$pin]
}
foreach {src dst} {clk128 clk128 bus_clk bus_clk locked locked stream_open capture_open rden rden} {
 connect_bd_net [get_bd_pins $hier/$src] [get_bd_pins $hier/Panadapter/$dst]
}
foreach {src dst} {selected_sample sample_in selected_valid sample_valid tune_phases tune_phases selected_channel selected_channel} {
 connect_bd_net [get_bd_pins $hier/ADC_source_switch/$src] [get_bd_pins $hier/Panadapter/$dst]
}
connect_bd_net [get_bd_pins $endpoints/pan_gain_shift] [get_bd_pins $hier/pan_gain_shift]

validate_bd_design
regenerate_bd_layout
save_bd_design
update_compile_order -fileset sources_1
puts "Panadapter added: $hier/Panadapter now drives read_32."
