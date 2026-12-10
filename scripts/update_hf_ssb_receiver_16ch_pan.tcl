# Expand the receiver hierarchy and endpoint ports to sixteen channels.
# This validates and saves the Block Design only; it does not launch synthesis.
set root [file normalize [file join [file dirname [info script]] ..]]
if {![info exists work]} {set work "$root/vivado/projects/hf_ssb_receiver_16ch_pan/project"}
set project "$work/verilog/vivado/xillydemo.xpr"
open_project $project
update_ip_catalog -rebuild -repo_path "$work/vivado-essentials/vivado-ip"

# The cloned eight-channel project already contains panadapter_bd.sv. The
# sixteen-channel variant defines the same helper modules
# (panadapter_256k_ddc_bd, panadapter_cic_decimator_n3, and
# panadapter_snapshot_bd), so compiling both files causes duplicate module
# definitions. Keep only the sixteen-channel source in this project.
set obsolete_pan_source "$root/rtl/multichannel/panadapter_bd.sv"
set obsolete_pan_files [get_files -quiet -of_objects [get_filesets sources_1] $obsolete_pan_source]
if {[llength $obsolete_pan_files]} {remove_files -fileset sources_1 $obsolete_pan_files}

foreach f {
 rtl/bd/shared_fir_bd.sv rtl/bd/ddc_gain_frontend_bd.sv rtl/bd/ssb_snapshot_bd.sv
 rtl/ddc/shared_fir_decimator.sv rtl/ddc/shared_ssb_demod.sv
 rtl/multichannel/receiver_control_16ch_bd.sv
 rtl/multichannel/ddc_frontend_8ch_bd.sv
 rtl/multichannel/ddc_channel_mux_16ch_bd.sv
 rtl/multichannel/dual_shared_fir_bd.sv
 rtl/multichannel/ssb_channel_gains_16ch_bd.sv
 rtl/multichannel/dual_shared_ssb_demod_bd.sv
 rtl/multichannel/ssb_audio_stream_16ch_bd.sv
 rtl/multichannel/ssb_registers_16ch_bd.sv
 rtl/multichannel/capture_snapshot_16ch_bd.sv
 rtl/multichannel/panadapter_16ch_bd.sv
 rtl/multichannel/ssb_snapshot_select_16ch_bd.sv
 rtl/multichannel/xillybus_ssb_16ch_endpoints_bd.sv
} {
 set path "$root/$f"
 if {![llength [get_files -quiet $path]]} {add_files -norecurse $path}
}
update_compile_order -fileset sources_1
open_bd_design [get_files *vivado_system.bd]
set xillybus_ip [get_ips -quiet -all vivado_system_xillybus_ip_0_0]
if {![llength $xillybus_ip]} {error "Could not find the Xillybus IP instance for clock-metadata upgrade"}
upgrade_ip $xillybus_ip

# Save every net peer connected to the outside of the old receiver cell. The
# cell itself is rebuilt as a BD hierarchy, rather than replaced with RTL.
proc save_receiver_peers {cell_path} {
 set saved {}
 set cell_pins [get_bd_pins -quiet -of_objects [get_bd_cells $cell_path]]
 foreach pin $cell_pins {
  set full_name [get_property PATH $pin]
  set leaf [lindex [split $full_name /] end]
  set net [get_bd_nets -quiet -of_objects $pin]
  if {![llength $net]} {continue}
  set peers {}
  foreach peer [get_bd_pins -quiet -of_objects $net] {
   set peer_name [get_property PATH $peer]
   if {$peer_name ne $full_name && ![string match "*/$cell_path/*" $peer_name]} {
    lappend peers [list pin $peer_name]
   }
  }
  foreach peer [get_bd_ports -quiet -of_objects $net] {
   lappend peers [list port [get_property PATH $peer]]
  }
  if {[llength $peers]} {lappend saved [list $leaf $peers]}
 }
 return $saved
}

proc restore_receiver_peers {cell_path saved} {
 foreach item $saved {
  lassign $item leaf peers
  set receiver_pin [get_bd_pins -quiet "$cell_path/$leaf"]
  if {![llength $receiver_pin]} {error "New receiver hierarchy has no pin $leaf"}
  set objects [list $receiver_pin]
  foreach peer $peers {
   lassign $peer kind name
   if {$kind eq "pin"} {
    set object [get_bd_pins -quiet $name]
   } else {
    set object [get_bd_ports -quiet $name]
   }
   if {![llength $object]} {error "Saved receiver connection peer no longer exists: $name"}
   lappend objects $object
  }
  connect_bd_net {*}$objects
 }
}

proc replace_module_cell {cell_path ref} {
 set old [get_bd_cells $cell_path]
 if {[get_property REF_NAME $old] eq $ref} {return}
 set parent [file dirname $cell_path]
 if {$parent eq "."} {set parent "/"}
 set name [file tail $cell_path]
 set temp "${name}_replacement"
 if {$parent eq "/"} {set temp_path "/$temp"} else {set temp_path "$parent/$temp"}
 if {[llength [get_bd_cells -quiet $temp_path]]} {delete_bd_objs [get_bd_cells $temp_path]}
 current_bd_instance $parent
 create_bd_cell -type module -reference $ref $temp
 current_bd_instance /
 replace_bd_cell -preserve_name $old [get_bd_cells $temp_path]
 foreach pattern [list "*${name}_old*" "*${name}_replacement_old*"] {
  set stale [get_bd_cells -quiet -hierarchical $pattern]
  if {[llength $stale]} {delete_bd_objs $stale}
 }
}

set receiver_path DDC_receiver
set saved_receiver_peers [save_receiver_peers $receiver_path]
delete_bd_objs [get_bd_cells $receiver_path]

set xillybus_path Xillybus
ungroup_bd_cells [get_bd_cells $xillybus_path]
set endpoint_path endpoints
set endpoint [get_bd_cells $endpoint_path]
if {[get_property REF_NAME $endpoint] ne "xillybus_ssb_16ch_endpoints_bd"} {
 replace_module_cell $endpoint_path xillybus_ssb_16ch_endpoints_bd
}
group_bd_cells Xillybus [get_bd_cells {endpoints xillybus_ip_0 xillybus_lite_0}]
foreach pattern {*DDC_receiver_old* *endpoints_old*} {
 set stale [get_bd_cells -quiet -hierarchical $pattern]
 if {[llength $stale]} {delete_bd_objs $stale}
}

source "$root/scripts/ssb_16ch_hierarchy.tcl"
create_ssb_16ch_hierarchy $receiver_path
restore_receiver_peers $receiver_path $saved_receiver_peers

# These control/status signals were connected to internal cells in the old
# eight-channel BD. Expose them at the new hierarchy boundary explicitly.
proc ensure_same_net {pin_a pin_b} {
 set net_a [get_bd_nets -quiet -of_objects $pin_a]
 set net_b [get_bd_nets -quiet -of_objects $pin_b]
 if {[llength $net_a] && [llength $net_b] && [get_property NAME $net_a] eq [get_property NAME $net_b]} {return}
 if {[llength $net_a] && [llength $net_b]} {error "$pin_a and $pin_b are already connected to different nets"}
 if {[llength $net_a]} {connect_bd_net $net_a $pin_b; return}
 if {[llength $net_b]} {connect_bd_net $net_b $pin_a; return}
 connect_bd_net $pin_a $pin_b
}
foreach {endpoint_pin receiver_pin} {
 Xillybus/endpoints/clip_flags DDC_receiver/clip_flags
 Xillybus/endpoints/clip_count_req DDC_receiver/clip_count_req
 Xillybus/endpoints/clip_count_select DDC_receiver/clip_count_select
 Xillybus/endpoints/clip_count_ack DDC_receiver/clip_count_ack
 Xillybus/endpoints/clip_count_snapshot DDC_receiver/clip_count_snapshot
} {ensure_same_net [get_bd_pins $endpoint_pin] [get_bd_pins $receiver_pin]}

# Replacement module references can leave address segments unassigned until
# Vivado re-runs its address allocator.
assign_bd_address
validate_bd_design
regenerate_bd_layout
save_bd_design
update_compile_order -fileset sources_1
# Updating the compile order can restore sources inherited from the cloned
# eight-channel project. Remove its panadapter after that update as well so
# the saved synthesis source set contains exactly one set of helper modules.
set obsolete_pan_files [get_files -quiet -of_objects [get_filesets sources_1] $obsolete_pan_source]
if {[llength $obsolete_pan_files]} {remove_files -fileset sources_1 $obsolete_pan_files}
if {[llength [get_files -quiet -of_objects [get_filesets sources_1] $obsolete_pan_source]]} {
 error "The cloned eight-channel panadapter source is still in sources_1"
}
puts "DDC_receiver is a sixteen-channel hierarchical Block Design. Synthesis was not run."
close_project
