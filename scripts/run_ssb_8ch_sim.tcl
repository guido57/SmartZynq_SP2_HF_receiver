# Behavioral simulations only; no synthesis or implementation.
set root [file normalize [file join [file dirname [info script]] ..]]
set vectors "$root/build/ssb_8ch_vectors"
puts [exec python3 "$root/scripts/generate_ssb_8ch_vectors.py" $vectors]
create_project -force ssb_8ch_sim "$root/build/ssb_8ch_sim" -part xc7z020clg484-1
foreach f [glob "$root/rtl/multichannel/*.sv"] {add_files -norecurse $f}
foreach f {post_gain_clip_bd.sv audio_gain_clip_bd.sv shared_fir_bd.sv ddc_gain_frontend_bd.sv} {add_files "$root/rtl/bd/$f"}
foreach f {shared_fir_decimator.sv shared_ssb_demod.sv ddc_64m_to_64k.sv ddc_fir_sharp_64k.mem ssb_hilbert_8k.mem} {add_files "$root/rtl/ddc/$f"}
add_files "$root/rtl/adc_simulator/sine_lut.mem"
set_property verilog_define {DDC_PHASE_INCREMENT_INPUT} [get_filesets sources_1]
set_property verilog_define {DDC_PHASE_INCREMENT_INPUT} [get_filesets sim_1]
set_property XPM_LIBRARIES {XPM_CDC XPM_MEMORY XPM_FIFO} [current_project]
foreach f [glob "$vectors/*.mem"] {add_files -fileset sim_1 $f}
foreach top {tb_ssb_8ch_pipeline tb_ssb_8ch_control tb_ssb_8ch_stream tb_ddc_8ch_frontends tb_ssb_8ch_registers tb_ssb_8ch_gains} {
 add_files -fileset sim_1 "$root/sim/$top.sv"
}
foreach top {tb_ssb_8ch_pipeline tb_ssb_8ch_control tb_ssb_8ch_stream tb_ddc_8ch_frontends tb_ssb_8ch_registers tb_ssb_8ch_gains} {
 set_property top $top [get_filesets sim_1]
 set_property xsim.simulate.runtime {0 ns} [get_filesets sim_1]
 launch_simulation
 run all
 if {[get_value -radix unsigned /$top/test_passed] ne "1"} {error "$top failed"}
 close_sim
}
