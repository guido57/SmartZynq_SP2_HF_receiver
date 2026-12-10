# Refresh the reviewed Block Design for shared PCM16 audio. No synthesis.
set root [file normalize [file join [file dirname [info script]] ..]]
set project "$root/build/bd_ssb/verilog/vivado/xillydemo.xpr"
if {[current_project -quiet] eq ""} {open_project $project}
if {[file normalize [get_property DIRECTORY [current_project]]] ne [file dirname $project]} {
 error "Open $project before running this script"
}
set bd [get_files *vivado_system.bd]
if {[llength $bd] != 1} {error "Expected one vivado_system.bd"}
if {![file exists /tmp/vivado_system_before_pcm_audio.bd]} {
 file copy [get_property NAME $bd] /tmp/vivado_system_before_pcm_audio.bd
}
open_bd_design $bd
# Disconnect the old consumer pins before refreshing the module interfaces.
foreach path {
 DDC_receiver/SSB_audio_stream/audio_gain_shift
 DDC_receiver/SSB_audio_stream/lsb_mode
 DDC_receiver/SSB_audio_stream/usb_audio
 DDC_receiver/SSB_audio_stream/lsb_audio
 DDC_receiver/Snapshot_buffer/lsb_mode
 DDC_receiver/Snapshot_buffer/usb_audio
 DDC_receiver/Snapshot_buffer/lsb_audio
 DDC_receiver/ADC_source_switch/audio_clip
} {
 set pin [get_bd_pins -quiet $path]
 if {[llength $pin]} {
  set net [get_bd_nets -quiet -of_objects $pin]
  if {[llength $net]} {disconnect_bd_net $net $pin}
 }
}
set refs [get_ips -filter {IPDEF =~ xilinx.com:module_ref:*}]
update_module_reference $refs
proc connect_audio_pins {source destination} {
 set a [get_bd_pins $source]
 set b [get_bd_pins $destination]
 set previous [get_bd_nets -quiet -of_objects $b]
 if {[llength $previous]} {disconnect_bd_net $previous $b}
 connect_bd_net $a $b
}
foreach {source destination} {
 ADC_source_switch/audio_gain_shift SSB_demodulator/audio_gain_shift
 ADC_source_switch/lsb_mode SSB_demodulator/lsb_mode
 SSB_demodulator/audio_out Snapshot_buffer/audio_out
 SSB_demodulator/audio_out SSB_audio_stream/audio_out
 SSB_demodulator/audio_clip ADC_source_switch/audio_clip
} {
 connect_audio_pins DDC_receiver/$source DDC_receiver/$destination
}
# Refreshing the old diagram also exposes the clip-counter handshake ports.
foreach {source destination} {
 Xillybus/endpoints/clip_count_req DDC_receiver/ADC_source_switch/clip_count_req
 Xillybus/endpoints/clip_count_select DDC_receiver/ADC_source_switch/clip_count_select
 DDC_receiver/ADC_source_switch/clip_count_ack Xillybus/endpoints/clip_count_ack
 DDC_receiver/ADC_source_switch/clip_count_snapshot Xillybus/endpoints/clip_count_snapshot
} {connect_audio_pins $source $destination}
foreach name {SSB_audio_stream_clip SSB_demodulator_lsb_audio SSB_demodulator_usb_audio} {
 set net [get_bd_nets -quiet DDC_receiver/$name]
 if {[llength $net] && ![llength [get_bd_pins -quiet -of_objects $net]]} {delete_bd_objs $net}
}
regenerate_bd_layout
validate_bd_design
save_bd_design
puts "UPDATED: shared PCM16 audio Block Design. No synthesis or implementation run."
