# Runs on "Run Simulation" in the Vivado GUI (sim_1 xsim.simulate.custom_tcl).
# Add the important signals to the wave window and run to the end.
if {[llength [get_objects -quiet /tb_pcg_core/*]] > 0} {
    set t /tb_pcg_core
    add_wave_divider "Input (ADC code - 2048)"
    add_wave -radix dec $t/sample $t/sv
    add_wave_divider "FIR outputs (bit-exact with MATLAB)"
    add_wave -radix dec $t/fir_s $t/fir_m $t/fir_valid
    add_wave_divider "Envelopes"
    add_wave -radix unsigned $t/env_s $t/env_m $t/env_valid
    add_wave_divider "S1/S2 events (1 systole, 2 diastole)"
    add_wave -radix unsigned $t/ev_valid $t/ev_idx $t/ev_typ $t/ev_a $t/ev_b
    add_wave_divider "Window means and features"
    add_wave -radix unsigned $t/res_valid $t/res_mM $t/res_mS $t/EsE $t/EdE $t/EsS $t/pkMean $t/nS $t/nD $t/nMur
    add_wave_divider "Decision"
    add_wave $t/rec_valid $t/cls_done $t/alarm $t/invalid
    add_wave -radix dec $t/err $t/chk
} else {
    set t /tb_pcg_top
    add_wave_divider "Buttons / state"
    add_wave $t/btn_start $t/dut/st
    add_wave_divider "SPI (MCP3201)"
    add_wave $t/cs_n $t/sck $t/miso
    add_wave -radix dec $t/dut/sample $t/dut/adc_v
    add_wave_divider "Features / decision / display"
    add_wave -radix unsigned $t/dut/EsE $t/dut/EdE $t/dut/pkMean $t/dut/nS $t/dut/nD
    add_wave $t/dut/alarm $t/dut/invalid $t/led_u $t/led_n $t/led_i $t/an $t/seg $t/txd
}
run all
