## Basys3 (XC7A35T-1CPG236C) - PCG murmur analyzer
## Clock 100 MHz
set_property -dict {PACKAGE_PIN W5  IOSTANDARD LVCMOS33} [get_ports clk]
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports clk]

## Buttons / switch
set_property -dict {PACKAGE_PIN U18 IOSTANDARD LVCMOS33} [get_ports btn_reset]   ;# BTNC
set_property -dict {PACKAGE_PIN T18 IOSTANDARD LVCMOS33} [get_ports btn_start]   ;# BTNU
set_property -dict {PACKAGE_PIN V17 IOSTANDARD LVCMOS33} [get_ports sw_log]      ;# SW0 = UART data logging

## PMOD JB -> PCG mic board J1 (pin 1 CS, 2 nc, 3 MISO, 4 SCK, 5 GND, 6 3V3)
set_property -dict {PACKAGE_PIN A14 IOSTANDARD LVCMOS33} [get_ports cs_n]        ;# JB1
set_property -dict {PACKAGE_PIN B15 IOSTANDARD LVCMOS33} [get_ports miso]        ;# JB3
set_property -dict {PACKAGE_PIN B16 IOSTANDARD LVCMOS33} [get_ports sck]         ;# JB4
set_property PULLTYPE PULLDOWN [get_ports miso]   ;# DOUT is Hi-Z while CS=1

## USB-UART (FT2232) - FPGA TX -> PC
set_property -dict {PACKAGE_PIN A18 IOSTANDARD LVCMOS33} [get_ports uart_txd]    ;# RsTx

## LED
set_property -dict {PACKAGE_PIN U16 IOSTANDARD LVCMOS33} [get_ports led_measuring] ;# LD0
set_property -dict {PACKAGE_PIN E19 IOSTANDARD LVCMOS33} [get_ports led_log]       ;# LD1
set_property -dict {PACKAGE_PIN U19 IOSTANDARD LVCMOS33} [get_ports led_invalid]   ;# LD2
set_property -dict {PACKAGE_PIN V19 IOSTANDARD LVCMOS33} [get_ports led_murmur]    ;# LD3
set_property -dict {PACKAGE_PIN W18 IOSTANDARD LVCMOS33} [get_ports led_normal]    ;# LD4
set_property -dict {PACKAGE_PIN U15 IOSTANDARD LVCMOS33} [get_ports {led_hist[0]}] ;# LD5 last measurement
set_property -dict {PACKAGE_PIN U14 IOSTANDARD LVCMOS33} [get_ports {led_hist[1]}] ;# LD6
set_property -dict {PACKAGE_PIN V14 IOSTANDARD LVCMOS33} [get_ports {led_hist[2]}] ;# LD7
set_property -dict {PACKAGE_PIN V13 IOSTANDARD LVCMOS33} [get_ports led_vote]      ;# LD8 majority (>= 2 murmurs in 3 measurements)

## 7-segment {g,f,e,d,c,b,a} active low
set_property -dict {PACKAGE_PIN W7 IOSTANDARD LVCMOS33} [get_ports {seg[0]}]
set_property -dict {PACKAGE_PIN W6 IOSTANDARD LVCMOS33} [get_ports {seg[1]}]
set_property -dict {PACKAGE_PIN U8 IOSTANDARD LVCMOS33} [get_ports {seg[2]}]
set_property -dict {PACKAGE_PIN V8 IOSTANDARD LVCMOS33} [get_ports {seg[3]}]
set_property -dict {PACKAGE_PIN U5 IOSTANDARD LVCMOS33} [get_ports {seg[4]}]
set_property -dict {PACKAGE_PIN V5 IOSTANDARD LVCMOS33} [get_ports {seg[5]}]
set_property -dict {PACKAGE_PIN U7 IOSTANDARD LVCMOS33} [get_ports {seg[6]}]
set_property -dict {PACKAGE_PIN U2 IOSTANDARD LVCMOS33} [get_ports {an[0]}]
set_property -dict {PACKAGE_PIN U4 IOSTANDARD LVCMOS33} [get_ports {an[1]}]
set_property -dict {PACKAGE_PIN V4 IOSTANDARD LVCMOS33} [get_ports {an[2]}]
set_property -dict {PACKAGE_PIN W4 IOSTANDARD LVCMOS33} [get_ports {an[3]}]

## Configuration
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
## Boot from Quad-SPI flash (runs without a PC): scripts/program_flash.tcl
set_property BITSTREAM.CONFIG.CONFIGRATE 33 [current_design]
set_property CONFIG_MODE SPIx4 [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]
