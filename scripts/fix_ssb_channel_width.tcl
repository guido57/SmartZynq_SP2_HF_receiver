# Repair the channel-tag width in an existing open demodulator hierarchy.
# No synthesis or output-product generation.
if {[current_project -quiet] eq ""} {error "Open the receiver project first"}
open_bd_design [get_files *vivado_system.bd]
set ssb_channel_core [get_bd_cells /DDC_receiver/SSB_demodulator/Shared_SSB_demod]
set ssb_channel_zero [get_bd_cells /DDC_receiver/SSB_demodulator/channel_zero]
set_property -dict [list CONFIG.CHANNELS 1 CONFIG.CH_BITS 1] $ssb_channel_core
set_property -dict [list CONFIG.CONST_WIDTH 1 CONFIG.CONST_VAL 0] $ssb_channel_zero
validate_bd_design
foreach ssb_channel_port {in_channel out_channel} {
 set ssb_channel_pin [get_bd_pins $ssb_channel_core/$ssb_channel_port]
 if {[get_property LEFT $ssb_channel_pin] != [get_property RIGHT $ssb_channel_pin]} {
  error "$ssb_channel_pin is not one bit wide after setting CH_BITS=1"
 }
}
save_bd_design
puts "FIXED: CHANNELS=1 and CH_BITS=1; channel tags are one bit. No synthesis run."
