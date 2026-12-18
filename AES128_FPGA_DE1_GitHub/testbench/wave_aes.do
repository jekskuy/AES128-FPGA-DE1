set base [pwd]
do [file join $base compile.do]
vsim -voptargs=+acc work.tb_aes_core
add wave sim:/tb_aes_core/clk sim:/tb_aes_core/reset sim:/tb_aes_core/start sim:/tb_aes_core/done
add wave -radix hex sim:/tb_aes_core/din sim:/tb_aes_core/dout
add wave sim:/tb_aes_core/dut/ctrl/state
add wave sim:/tb_aes_core/dut/init_en sim:/tb_aes_core/dut/round_en sim:/tb_aes_core/dut/final_en
add wave -radix unsigned sim:/tb_aes_core/dut/round_group
add wave -radix hex sim:/tb_aes_core/dut/dp/state_reg sim:/tb_aes_core/dut/dp/r1 sim:/tb_aes_core/dut/dp/r2 sim:/tb_aes_core/dut/dp/r3
run -all
wave zoom full
