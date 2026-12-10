# Behavioural verification only: no synthesis or implementation.
set root [file normalize [file join [file dirname [info script]] ..]]
set work /tmp/smartzynq_dual_ssb_sim
set vectors "$work/vectors"
file mkdir $work
puts [exec python3 "$root/scripts/generate_dual_ssb_vectors.py" $vectors]
create_project -force dual_ssb_sim "$work/project" -part xc7z020clg484-1
foreach f {rtl/ddc/shared_ssb_demod.sv rtl/multichannel/dual_shared_fir_bd.sv rtl/multichannel/dual_shared_ssb_demod_bd.sv rtl/ddc/ssb_hilbert_8k.mem} {add_files -norecurse "$root/$f"}
add_files -fileset sim_1 "$root/sim/tb_dual_shared_ssb_demod.sv"
foreach f [glob "$vectors/*.mem"] {add_files -fileset sim_1 $f}
set_property top tb_dual_shared_ssb_demod [get_filesets sim_1]
set_property xsim.simulate.runtime {0 ns} [get_filesets sim_1]
launch_simulation
run all
if {[get_value -radix unsigned /tb_dual_shared_ssb_demod/test_passed] ne "1"} {error "Dual SSB demodulator simulation failed"}
close_sim
exit
