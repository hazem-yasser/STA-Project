## board.xdc - the ZedBoard itself: pins + the 100 MHz crystal. Used by EVERY Design_2 run.
## Read BEFORE synthesis by scripts/flow.tcl. The stage file (cp1/cp2a/cp2b/cp3.xdc)
## is read AFTER synthesis, because it names cells that only exist after synthesis.
## Source: Vivado 2019.1 board file data/boards/board_files/zed/1.3/part0_pins.xml
## (button pins checked on the VM on 8 Dec 2026). Banks 34/35 = 2.5 V -> LVCMOS25.

## ===== Pins ==================================================================
## 100 MHz GCLK (clock-capable pin)
set_property -dict {PACKAGE_PIN Y9  IOSTANDARD LVCMOS33} [get_ports clk_100]

## BTND = reset, BTNC = single step (both active high)
set_property -dict {PACKAGE_PIN R16 IOSTANDARD LVCMOS25} [get_ports btn_rst]
set_property -dict {PACKAGE_PIN P16 IOSTANDARD LVCMOS25} [get_ports btn_step]

## Switches SW0..SW7  (SW4:0 = n, SW6:5 = LED view, SW7 = run/step)
set_property -dict {PACKAGE_PIN F22 IOSTANDARD LVCMOS25} [get_ports {sw[0]}]
set_property -dict {PACKAGE_PIN G22 IOSTANDARD LVCMOS25} [get_ports {sw[1]}]
set_property -dict {PACKAGE_PIN H22 IOSTANDARD LVCMOS25} [get_ports {sw[2]}]
set_property -dict {PACKAGE_PIN F21 IOSTANDARD LVCMOS25} [get_ports {sw[3]}]
set_property -dict {PACKAGE_PIN H19 IOSTANDARD LVCMOS25} [get_ports {sw[4]}]
set_property -dict {PACKAGE_PIN H18 IOSTANDARD LVCMOS25} [get_ports {sw[5]}]
set_property -dict {PACKAGE_PIN H17 IOSTANDARD LVCMOS25} [get_ports {sw[6]}]
set_property -dict {PACKAGE_PIN M15 IOSTANDARD LVCMOS25} [get_ports {sw[7]}]

## LEDs LD0..LD7
set_property -dict {PACKAGE_PIN T22 IOSTANDARD LVCMOS33} [get_ports {led[0]}]
set_property -dict {PACKAGE_PIN T21 IOSTANDARD LVCMOS33} [get_ports {led[1]}]
set_property -dict {PACKAGE_PIN U22 IOSTANDARD LVCMOS33} [get_ports {led[2]}]
set_property -dict {PACKAGE_PIN U21 IOSTANDARD LVCMOS33} [get_ports {led[3]}]
set_property -dict {PACKAGE_PIN V22 IOSTANDARD LVCMOS33} [get_ports {led[4]}]
set_property -dict {PACKAGE_PIN W22 IOSTANDARD LVCMOS33} [get_ports {led[5]}]
set_property -dict {PACKAGE_PIN U19 IOSTANDARD LVCMOS33} [get_ports {led[6]}]
set_property -dict {PACKAGE_PIN U14 IOSTANDARD LVCMOS33} [get_ports {led[7]}]

## ===== Board clock ===========================================================
## Only the 100 MHz crystal. In v2 Vivado derives the MMCM CPU clock by itself.
create_clock -name clk_100 -period 10.000 [get_ports clk_100]
