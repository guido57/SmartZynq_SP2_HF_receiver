# Open the independent 16-channel project and its top-level Block Design.
set root [file normalize [file join [file dirname [info script]] ../../..]]
set project "$root/vivado/projects/hf_ssb_receiver_16ch_pan/project/verilog/vivado/xillydemo.xpr"
if {![file exists $project]} {
 source "$root/vivado/projects/hf_ssb_receiver_16ch_pan/create_project.tcl"
}
if {[current_project -quiet] eq "" || [file normalize [get_property DIRECTORY [current_project]]] ne [file dirname $project]} {
 open_project $project
}
open_bd_design [get_files *vivado_system.bd]
regenerate_bd_layout
