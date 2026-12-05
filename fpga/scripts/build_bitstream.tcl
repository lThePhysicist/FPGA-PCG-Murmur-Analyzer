# ==================================================================
#  Synthesis + implementation + bitstream + reports (batch)
#     vivado -mode batch -source scripts/build_bitstream.tcl
#  Output: build/pcg_top.bit, reports/utilization.txt, reports/timing.txt
# ==================================================================
set root [file normalize [file join [file dirname [info script]] ..]]
open_project [file join $root FPGA_PCG_Analyzer.xpr]
# add any new RTL files from the source tree (existing ones are skipped)
foreach f [glob [file join $root hdl rtl *.sv]] {
    if {[llength [get_files -quiet $f]] == 0} { add_files -norecurse $f; set_property file_type SystemVerilog [get_files $f] }
}
reset_run synth_1
launch_runs synth_1 -jobs 8
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] != "100%"} { error "Synthesis failed" }
launch_runs impl_1 -to_step write_bitstream -jobs 8
wait_on_run impl_1
open_run impl_1
file mkdir [file join $root reports] [file join $root build]
report_utilization    -file [file join $root reports utilization.txt]
report_timing_summary -file [file join $root reports timing.txt]
report_drc            -file [file join $root reports drc.txt]
file copy -force [file join $root FPGA_PCG_Analyzer.runs impl_1 pcg_top.bit] [file join $root build pcg_top.bit]
write_cfgmem -force -format bin -interface SPIx4 -size 4 -loadbit "up 0x0 [file join $root build pcg_top.bit]" [file join $root build pcg_top_flash.bin]
puts "WNS = [get_property STATS.WNS [get_runs impl_1]] ns"
puts "Bitstream: [file join $root build pcg_top.bit]"
close_project
