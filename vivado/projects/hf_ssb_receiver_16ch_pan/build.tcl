# Synthesize, implement, check timing, and write the 16-channel bitstream.
set root [file normalize [file join [file dirname [info script]] ../../..]]
if {![info exists work]} {set work "$root/vivado/projects/hf_ssb_receiver_16ch_pan/project"}
set project "$work/verilog/vivado/xillydemo.xpr"
if {![file exists $project]} {
 error "Project not found: $project. Run create_project.tcl first."
}
if {[current_project -quiet] eq "" || [file normalize [get_property DIRECTORY [current_project]]] ne [file dirname $project]} {
 open_project $project
}

# Keep the packaged VGA FIFO dependency in the normal project synthesis flow.
source "$root/scripts/use_managed_vga_ip.tcl"
set bd [get_files *vivado_system.bd]
if {[llength $bd] != 1} {error "Expected one vivado_system.bd; found: $bd"}
generate_target all $bd
update_compile_order -fileset sources_1

foreach run {impl_1 synth_1} {
 if {[llength [get_runs $run]] && [get_property STATUS [get_runs $run]] ne "Not started"} {
  reset_run $run
 }
}
launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {error "Synthesis failed"}

launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {error "Implementation or bitstream generation failed"}

open_run impl_1
set timing_report "$work/build/hf_ssb_receiver_16ch_pan_timing.rpt"
file mkdir [file dirname $timing_report]
report_timing_summary -file $timing_report
set setup [get_timing_paths -delay_type max -max_paths 1]
set hold [get_timing_paths -delay_type min -max_paths 1]
if {[llength $setup] && [get_property SLACK $setup] < 0} {error "Setup timing failed; see $timing_report"}
if {[llength $hold] && [get_property SLACK $hold] < 0} {error "Hold timing failed; see $timing_report"}

set bitfile "[get_property DIRECTORY [get_runs impl_1]]/xillydemo.bit"
puts "BITSTREAM: $bitfile"
puts "TIMING: $timing_report"
