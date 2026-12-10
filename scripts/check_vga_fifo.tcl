# Implementation pre-opt check and CDC constraints for the managed VGA FIFO.
set vga_boxes [get_cells -quiet -hierarchical -filter {REF_NAME == vga_fifo && IS_BLACKBOX}]
if {[llength $vga_boxes]} {error "VGA FIFO was not linked automatically: $vga_boxes"}
# Gray pointers cross between unrelated VGA and bus clocks. Clock-group
# exceptions suppress ordinary timing checks, so constrain relative bus skew
# to one period of the launching clock. Never silently accept an empty match.
foreach direction {rd wr} {
 set src_re [format {.*vga_fifo_wrapper_ins/vga_fifo/.*%s_pntr_cdc_inst/src_gray_ff_reg\[[0-9]+\]} $direction]
 set dst_re [format {.*vga_fifo_wrapper_ins/vga_fifo/.*%s_pntr_cdc_inst/dest_graysync_ff_reg\[0\]\[[0-9]+\]} $direction]
 set src [get_cells -hier -regexp $src_re]
 set dst [get_cells -hier -regexp $dst_re]
 if {[llength $src] != 9 || [llength $dst] != 9} {error "VGA FIFO $direction Gray pointer cells: expected 9+9, found [llength $src]+[llength $dst]"}
 set clocks [get_clocks -of_objects [get_pins -of_objects [lindex $src 0] -filter {REF_PIN_NAME == C}]]
 if {[llength $clocks] != 1} {error "Expected one source clock for VGA FIFO $direction Gray pointer, found $clocks"}
 set period [get_property PERIOD $clocks]
 set_bus_skew -from $src -to $dst $period
 puts "PASS: constrained VGA FIFO $direction pointer skew to $period ns"
}
