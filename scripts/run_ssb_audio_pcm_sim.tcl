# Behavioral verification only: sideband selection and PCM gain/conversion.
set root [file normalize [file join [file dirname [info script]] ..]]
create_project -force ssb_audio_pcm_sim "$root/build/ssb_audio_pcm_sim" -part xc7z020clg484-1
add_files "$root/rtl/bd/ssb_demod_bd.sv"
add_files "$root/rtl/bd/post_gain_clip_bd.sv"
add_files "$root/rtl/bd/audio_gain_clip_bd.sv"
add_files "$root/rtl/ddc/shared_ssb_demod.sv"
add_files "$root/rtl/ddc/ssb_hilbert_8k.mem"
add_files -fileset sim_1 "$root/sim/tb_ssb_audio_pcm.sv"
set_property top tb_ssb_audio_pcm [get_filesets sim_1]
set_property xsim.simulate.runtime {0 ns} [get_filesets sim_1]
launch_simulation
run all
if {[get_value -radix unsigned /tb_ssb_audio_pcm/test_passed] ne "1"} {error "PCM conversion test failed"}
close_sim
