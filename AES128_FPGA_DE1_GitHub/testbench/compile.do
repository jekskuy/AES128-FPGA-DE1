# ModelSim: cd {C:/path/AES128_FPGA_DE1/testbench}; do compile.do
set base [pwd]
cd $base
if {![file isdirectory work]} {vlib work}
vmap work work
onerror {error "Compile VHDL gagal; periksa Transcript"}
vcom -93 ../rtl/aes_round_keys_pkg.vhd
vcom -93 ../rtl/aes_functions_pkg.vhd
vcom -93 ../rtl/aes_round_unit.vhd
vcom -93 ../rtl/aes_fsm.vhd
vcom -93 ../rtl/aes_datapath.vhd
vcom -93 ../rtl/aes_core.vhd
vcom -93 ../rtl/ecb_fsm.vhd
vcom -93 ../rtl/ecb_datapath.vhd
vcom -93 ../rtl/ecb_controller.vhd
vcom -93 ../rtl/cfb_fsm.vhd
vcom -93 ../rtl/cfb_datapath.vhd
vcom -93 ../rtl/cfb_controller.vhd
vcom -93 ../rtl/mode_controller.vhd
vcom -93 ../rtl/uart_rx.vhd
vcom -93 ../rtl/uart_tx.vhd
vcom -93 ../rtl/uart_controller.vhd
vcom -93 ../rtl/aes_system.vhd
vcom -93 ../rtl/aes_top.vhd
vcom -93 tb_vectors_pkg.vhd
vcom -93 tb_key_loading.vhd
vcom -93 tb_aes_core.vhd
vcom -93 tb_ecb.vhd
vcom -93 tb_cfb.vhd
vcom -93 tb_uart.vhd
vcom -93 tb_aes_top.vhd
