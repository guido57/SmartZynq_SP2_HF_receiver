set root [file normalize [file join [file dirname [info script]] ../../..]]
open_project "$root/vivado/projects/hf_ssb_receiver_8ch/project/verilog/vivado/xillydemo.xpr"
open_bd_design [get_files *vivado_system.bd]
regenerate_bd_layout
