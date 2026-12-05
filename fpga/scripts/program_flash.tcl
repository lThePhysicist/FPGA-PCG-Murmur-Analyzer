# Write the bitstream to the Basys3 Quad-SPI flash so the board boots stand-alone (JP1 = QSPI).
#     vivado -mode batch -source scripts/program_flash.tcl
# The flash part differs between Basys3 revisions; try the ones in the list in order.
set root [file normalize [file join [file dirname [info script]] ..]]
open_hw_manager
connect_hw_server
open_hw_target
set dev [lindex [get_hw_devices xc7a35t*] 0]
current_hw_device $dev
refresh_hw_device -update_hw_probes false $dev
set ok 0
foreach part {s25fl032p-spi-x1_x2_x4 mt25ql032-spi-x1_x2_x4 s25fl032-spi-x1_x2_x4 n25q32-3.3v-spi-x1_x2_x4} {
    if {[llength [get_cfgmem_parts -quiet $part]] == 0} continue
    if {[catch {
        create_hw_cfgmem -hw_device $dev [lindex [get_cfgmem_parts $part] 0]
        set m [get_property PROGRAM.HW_CFGMEM $dev]
        set_property PROGRAM.FILES [list [file join $root build pcg_top_flash.bin]] $m
        set_property PROGRAM.ADDRESS_RANGE {use_file} $m
        set_property PROGRAM.ERASE 1 $m
        set_property PROGRAM.CFG_PROGRAM 1 $m
        set_property PROGRAM.VERIFY 1 $m
        create_hw_bitstream -hw_device $dev [get_property PROGRAM.HW_CFGMEM_BITFILE $dev]
        program_hw_devices $dev
        program_hw_cfgmem -hw_cfgmem $m
    } e]} { puts "Flash $part failed: $e"; continue }
    puts "Flash written ($part). Set JP1 to QSPI; the board will run at power-up."
    set ok 1; break
}
if {!$ok} { puts "ERROR: no matching flash part; pick it in Hardware Manager with 'Add Configuration Memory Device'." }
close_hw_manager
