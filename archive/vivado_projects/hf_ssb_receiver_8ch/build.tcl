set root [file normalize [file join [file dirname [info script]] ../../..]]
set project "$root/vivado/projects/hf_ssb_receiver_8ch/project/verilog/vivado/xillydemo.xpr"
set work "$root/vivado/projects/hf_ssb_receiver_8ch/project/verilog/vivado"
if {[current_project -quiet] eq ""} {open_project $project}
if {[file normalize [get_property DIRECTORY [current_project]]] ne [file dirname $project]} {
 error "Open $project before building this receiver"
}
# Retain GUI edits while refreshing the eight-channel pipeline interfaces.
source "$root/scripts/update_ssb_8ch_timing.tcl"
update_compile_order -fileset sources_1
if {[llength [get_runs impl_1]] && [get_property STATUS [get_runs impl_1]] ne "Not started"} {reset_run impl_1}
# The managed VGA package synthesizes the EDIF and child FIFO together.
source "$root/scripts/use_managed_vga_ip.tcl"
if {[get_property NEEDS_REFRESH [get_runs synth_1]] || [get_property PROGRESS [get_runs synth_1]] ne "100%"} {
 reset_run synth_1
 launch_runs synth_1 -jobs 4
 wait_on_run synth_1
 if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {error "Receiver synthesis failed"}
}
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {error "Implementation failed"}
puts "BITSTREAM: [get_property DIRECTORY [get_runs impl_1]]/xillydemo.bit"
