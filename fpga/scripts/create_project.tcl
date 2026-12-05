# ==================================================================
#  Recreate the Vivado project from the source tree.
#  Usage (from the project root):
#     vivado -mode batch -source scripts/create_project.tcl
#  Then open FPGA_PCG_Analyzer.xpr in the Vivado GUI.
# ==================================================================
set root [file normalize [file join [file dirname [info script]] ..]]
set name FPGA_PCG_Analyzer
create_project $name $root -part xc7a35tcpg236-1 -force
set_property target_language Verilog [current_project]

# --- design sources (package first) ---
set rtl [file join $root hdl rtl]
set order {pcg_params_pkg spi_adc_mcp3201 fir_seq env_ma peak_track bpm_calc feature_acc \
           tree_classifier pcg_core uart_tx data_logger seg7_display debounce pcg_top}
foreach f $order { add_files -norecurse [file join $rtl $f.sv] }
set_property file_type SystemVerilog [get_files -of_objects [get_filesets sources_1] *.sv]
add_files -norecurse [glob [file join $root hdl mem *.mem]]
set_property top pcg_top [get_filesets sources_1]

# --- constraints ---
add_files -fileset constrs_1 -norecurse [file join $root constraints Basys3.xdc]

# --- simulasyon ---
set tb [file join $root hdl tb]
foreach f {mcp3201_model tb_pcg_core tb_tree_classifier tb_pcg_top} {
    add_files -fileset sim_1 -norecurse [file join $tb $f.sv]
}
set_property file_type SystemVerilog [get_files -of_objects [get_filesets sim_1] *.sv]
set_property top tb_pcg_core [get_filesets sim_1]   ;# fast (~10 s) bit-exact test in the GUI; switch to tb_pcg_top for the full system
set_property -name {xsim.simulate.runtime} -value {all} -objects [get_filesets sim_1]
set sd [file join $root sim_data]
set_property -name {xsim.simulate.xsim.more_options} \
    -value "-testplusarg REC=$sd/b0008 -testplusarg VEC=$sd/classifier_vectors.txt" -objects [get_filesets sim_1]

set_property -name {xsim.simulate.custom_tcl} -value [file join $root scripts sim_waves.tcl] -objects [get_filesets sim_1]
puts "Project created: [file join $root $name.xpr]"
close_project
