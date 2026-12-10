# Interactive waveform view for ssb_audio_stream_bd.
# Unlike run_ssb_audio_stream_sim.tcl, this leaves XSim open after the test.
set root [file normalize [file join [file dirname [info script]] ..]]
create_project -force ssb_audio_stream_wave "$root/build/ssb_audio_stream_wave" -part xc7z020clg484-1
set_property XPM_LIBRARIES {XPM_CDC XPM_MEMORY XPM_FIFO} [current_project]
add_files "$root/rtl/bd/ssb_audio_stream_bd.sv"
add_files -fileset sim_1 "$root/sim/tb_ssb_audio_stream.sv"
set_property top tb_ssb_audio_stream [get_filesets sim_1]
set_property xsim.simulate.runtime {0 ns} [get_filesets sim_1]
launch_simulation

# Keep the wave view focused on the PCM input, output bytes, and state.
# Audio source and control
add_wave /tb_ssb_audio_stream/clk128
add_wave /tb_ssb_audio_stream/bus_clk
add_wave /tb_ssb_audio_stream/locked
add_wave /tb_ssb_audio_stream/stream_open
add_wave /tb_ssb_audio_stream/audio_valid
add_wave -radix dec /tb_ssb_audio_stream/audio_out
# PCM stream
add_wave /tb_ssb_audio_stream/rden
add_wave -radix hex /tb_ssb_audio_stream/data
add_wave /tb_ssb_audio_stream/empty
add_wave /tb_ssb_audio_stream/overflow
# Internal audio path
add_wave /tb_ssb_audio_stream/dut/high_byte
add_wave /tb_ssb_audio_stream/dut/pop
add_wave -radix hex /tb_ssb_audio_stream/dut/fifo_data
add_wave /tb_ssb_audio_stream/dut/full
add_wave /tb_ssb_audio_stream/test_passed

run all
if {[get_value -radix unsigned /tb_ssb_audio_stream/test_passed] ne "1"} {error "Continuous audio transport test failed"}
puts "PASS: waveform remains open; inspect the Wave window."
