# Run in the open project's Tcl console. Preserves the existing external nets.
# No synthesis, implementation, or output-product generation.
set hierarchy_script_dir [file dirname [file normalize [info script]]]
set hierarchy_root [file dirname $hierarchy_script_dir]
if {[current_project -quiet] eq ""} {error "Open the receiver project first"}
set hierarchy_bd [get_files *vivado_system.bd]
if {[llength $hierarchy_bd]!=1} {error "Expected one vivado_system.bd"}
open_bd_design $hierarchy_bd
set hierarchy_cell /DDC_receiver/SSB_demodulator
if {[get_property TYPE [get_bd_cells $hierarchy_cell]] eq "hier" &&
    [llength [get_bd_cells -quiet $hierarchy_cell/Post_gain_clip]] &&
    [llength [get_bd_cells -quiet $hierarchy_cell/Audio_gain_clip]]} {
 source "$hierarchy_script_dir/fix_ssb_channel_width.tcl"
 return
}
# Supports either the old module reference or the combined gain/clip hierarchy.
foreach hierarchy_module {post_gain_clip_bd audio_gain_clip_bd} {
 set hierarchy_rtl "$hierarchy_root/rtl/bd/$hierarchy_module.sv"
 if {![llength [get_files -quiet $hierarchy_rtl]]} {add_files -norecurse $hierarchy_rtl}
}
update_compile_order -fileset sources_1
source "$hierarchy_script_dir/ssb_demod_hierarchy.tcl"
# Save a recoverable copy of the current canvas, including unsaved GUI edits.
write_bd_tcl -force /tmp/ssb_before_demod_hierarchy_[clock seconds].tcl
set hierarchy_connections [dict create]
foreach pin [get_bd_pins -of_objects [get_bd_cells $hierarchy_cell]] {
 set net [get_bd_nets -quiet -of_objects $pin]
 dict set hierarchy_connections [file tail $pin] $net
}
set hierarchy_parent [current_bd_instance .]
current_bd_instance /DDC_receiver
delete_bd_objs [get_bd_cells $hierarchy_cell]
create_ssb_demod_hierarchy SSB_demodulator
foreach pin [dict keys $hierarchy_connections] {
 set net [dict get $hierarchy_connections $pin]
 if {[llength $net]} {connect_bd_net -net $net [get_bd_pins $hierarchy_cell/$pin]}
}
current_bd_instance $hierarchy_parent
regenerate_bd_layout
validate_bd_design
save_bd_design
puts "READY: expand DDC_receiver/SSB_demodulator to see Post_gain_clip, Shared_SSB_demod and Audio_gain_clip. No synthesis run."
