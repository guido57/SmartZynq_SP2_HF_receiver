# Compatibility entry point: automatic linking is configured by the managed
# VGA IP. This hook only checks resolution and constrains Gray-pointer skew.
set root [file normalize [file join [file dirname [info script]] ../../..]]
source "$root/scripts/check_vga_fifo.tcl"
