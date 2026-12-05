# Program the Basys3 over USB (board connected and powered)
#     vivado -mode batch -source scripts/program_board.tcl
set root [file normalize [file join [file dirname [info script]] ..]]
open_hw_manager
connect_hw_server
open_hw_target
set dev [lindex [get_hw_devices xc7a35t*] 0]
current_hw_device $dev
set_property PROGRAM.FILE [file join $root build pcg_top.bit] $dev
program_hw_devices $dev
puts "Basys3 programmed."
close_hw_manager
