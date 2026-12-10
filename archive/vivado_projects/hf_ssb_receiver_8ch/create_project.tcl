# Separate project; never recreates the single-channel working directory.
set root [file normalize [file join [file dirname [info script]] ../../..]]
set work "$root/vivado/projects/hf_ssb_receiver_8ch/project"
source "$root/scripts/create_ssb_8ch_block_design.tcl"
