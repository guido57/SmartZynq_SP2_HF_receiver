# Apply to an existing open receiver BD or source during project creation.
# Changes IP metadata/output products only; no synthesis or implementation.
set managed_vga_root [file normalize [file join [file dirname [info script]] ..]]
if {[current_project -quiet] eq ""} {error "Open a receiver project first"}
set managed_vga_repo "$managed_vga_root/ip"
set managed_vga_repos [get_property IP_REPO_PATHS [current_project]]
if {[lsearch -exact $managed_vga_repos $managed_vga_repo]<0} {
 set_property IP_REPO_PATHS [concat $managed_vga_repos [list $managed_vga_repo]] [current_project]
}
update_ip_catalog
set managed_vga_bd [get_files *vivado_system.bd]
if {[llength $managed_vga_bd]!=1} {error "Expected one vivado_system.bd"}
open_bd_design $managed_vga_bd
# Handle both the grouped receiver diagram and the original vendor diagram.
set managed_vga_path /PS_system/xillyvga_0
if {![llength [get_bd_cells -quiet $managed_vga_path]]} {set managed_vga_path /xillyvga_0}
set managed_vga_cell [get_bd_cells $managed_vga_path]
# Keep a canvas backup before changing the IP definition.
write_bd_tcl -force /tmp/ssb_before_managed_vga_[clock seconds].tcl
# The standalone FIFO must be removed before generating the child of the same name.
foreach managed_vga_old [get_files -all -quiet *vga_fifo.xci] {
 if {[get_property PARENT_COMPOSITE_FILE $managed_vga_old] eq ""} {
  remove_files $managed_vga_old
 }
}
set managed_vga_vlnv xillybus:xillybus:xillyvga:1.1
# Refresh the local fork's revision as well as its version.
upgrade_bd_cells -vlnv $managed_vga_vlnv $managed_vga_cell
set managed_vga_cell [get_bd_cells $managed_vga_path]
if {[get_property VLNV $managed_vga_cell] ne $managed_vga_vlnv} {
 error "VGA IP upgrade did not select $managed_vga_vlnv"
}
# Keep the legacy EDIF and its now-explicit child FIFO in the same synthesis.
set_property SYNTH_CHECKPOINT_MODE None $managed_vga_bd
validate_bd_design
save_bd_design
generate_target all $managed_vga_bd
# Only check and constrain FIFO CDC here; never inject an IP checkpoint.
set managed_vga_hook "$managed_vga_root/scripts/check_vga_fifo.tcl"
if {![llength [get_files -quiet $managed_vga_hook]]} {add_files -fileset utils_1 -norecurse $managed_vga_hook}
set_property STEPS.OPT_DESIGN.TCL.PRE "$managed_vga_root/scripts/check_vga_fifo.tcl" [get_runs impl_1]
update_compile_order -fileset sources_1
puts "READY: VGA IP owns its FIFO XCI dependency; manual checkpoint insertion is disabled. No synthesis run."
