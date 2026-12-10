# Compatibility entry point for older receiver build scripts.
set root [file normalize [file join [file dirname [info script]] ..]]
source "$root/scripts/check_vga_fifo.tcl"
