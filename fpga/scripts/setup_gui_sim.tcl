# Set up GUI simulation in the existing project and run it once (batch)
set root [file normalize [file join [file dirname [info script]] ..]]
open_project [file join $root FPGA_PCG_Analyzer.xpr]
set sd [file join $root sim_data]
set_property top tb_pcg_core [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {all} -objects [get_filesets sim_1]
set_property -name {xsim.simulate.custom_tcl} -value [file join $root scripts sim_waves.tcl] -objects [get_filesets sim_1]
set_property -name {xsim.simulate.xsim.more_options} -value "-testplusarg REC=$sd/b0008 -testplusarg VEC=$sd/classifier_vectors.txt" -objects [get_filesets sim_1]
launch_simulation -simset sim_1 -mode behavioral
close_sim
close_project
