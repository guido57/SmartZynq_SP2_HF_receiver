# Build a new 16-channel project from the bundled Xillinux platform and RTL.
# No synthesis or implementation is run here.
set root [file normalize [file join [file dirname [info script]] ../../..]]
if {![info exists work]} {set work "$root/vivado/projects/hf_ssb_receiver_16ch_pan/project"}
if {[file exists $work]} {
 error "Workspace already exists: $work. Open it, or move it aside before creating a fresh project."
}

# Reuse the reviewable eight-channel foundation only as a temporary generation
# step, then convert it to sixteen channels in-place. The eight-channel capture
# hierarchy already includes the panadapter, so no separate update is needed.
source "$root/scripts/create_ssb_8ch_block_design.tcl"
close_project
source "$root/scripts/update_hf_ssb_receiver_16ch_pan.tcl"

puts "READY: $work/verilog/vivado/xillydemo.xpr"
puts "The 16-channel Block Design is validated and saved; synthesis was not run."
