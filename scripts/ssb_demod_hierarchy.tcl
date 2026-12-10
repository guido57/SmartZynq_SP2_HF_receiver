# Shared definition used by new designs and the in-place GUI migration.
proc create_ssb_demod_hierarchy {name} {
 set parent [current_bd_instance .]
 create_bd_cell -type hier $name
 current_bd_instance $name
 create_bd_pin -dir I -type clk clk128
 foreach pin {in_valid lsb_mode} {create_bd_pin -dir I $pin}
 foreach pin {in_i in_q} {create_bd_pin -dir I -from 23 -to 0 $pin}
 foreach pin {post_gain_shift audio_gain_shift} {create_bd_pin -dir I -from 3 -to 0 $pin}
 foreach pin {clip audio_clip out_valid overrun} {create_bd_pin -dir O $pin}
 create_bd_pin -dir O -from 15 -to 0 audio_out
 create_bd_cell -type module -reference post_gain_clip_bd Post_gain_clip
 create_bd_cell -type module -reference shared_ssb_demod Shared_SSB_demod
 create_bd_cell -type module -reference audio_gain_clip_bd Audio_gain_clip
 # Module Reference does not propagate the derived CH_BITS default when
 # CHANNELS changes from its default of eight. Set both parameters explicitly.
 set_property -dict [list CONFIG.CHANNELS 1 CONFIG.CH_BITS 1] [get_bd_cells Shared_SSB_demod]
 create_bd_cell -type ip -vlnv xilinx.com:ip:xlconstant:1.1 channel_zero
 set_property -dict [list CONFIG.CONST_WIDTH 1 CONFIG.CONST_VAL 0] [get_bd_cells channel_zero]
 connect_bd_net [get_bd_pins channel_zero/dout] [get_bd_pins Shared_SSB_demod/in_channel]
 foreach pin {clk128 in_valid in_i in_q post_gain_shift clip} {
  connect_bd_net [get_bd_pins $pin] [get_bd_pins Post_gain_clip/$pin]
 }
 foreach pin {clk128 audio_gain_shift lsb_mode audio_clip audio_out out_valid} {
  connect_bd_net [get_bd_pins $pin] [get_bd_pins Audio_gain_clip/$pin]
 }
 connect_bd_net [get_bd_pins clk128] [get_bd_pins Shared_SSB_demod/clk]
 foreach {source destination} {amplified_i in_i amplified_q in_q demod_valid in_valid} {
  connect_bd_net [get_bd_pins Post_gain_clip/$source] [get_bd_pins Shared_SSB_demod/$destination]
 }
 foreach {source destination} {usb_audio usb_audio lsb_audio lsb_audio out_valid in_valid} {
  connect_bd_net [get_bd_pins Shared_SSB_demod/$source] [get_bd_pins Audio_gain_clip/$destination]
 }
 connect_bd_net [get_bd_pins Shared_SSB_demod/overrun] [get_bd_pins overrun]
 current_bd_instance $parent
}
