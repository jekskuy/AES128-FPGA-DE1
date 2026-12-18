# Setelah compile.do: do wave_modes.do
set base [pwd]
do [file join $base compile.do]
vsim -voptargs=+acc work.tb_cfb
add wave sim:/tb_cfb/clk sim:/tb_cfb/reset sim:/tb_cfb/session_start sim:/tb_cfb/iv_valid sim:/tb_cfb/block_valid sim:/tb_cfb/block_ready sim:/tb_cfb/mode_in sim:/tb_cfb/last_in sim:/tb_cfb/done sim:/tb_cfb/result_ack
add wave -radix hex sim:/tb_cfb/din sim:/tb_cfb/dout
add wave sim:/tb_cfb/dut/ctrl/state
add wave -radix hex sim:/tb_cfb/dut/dp/fb_reg sim:/tb_cfb/dut/dp/xor_result sim:/tb_cfb/dut/dp/fb_next
run -all
wave zoom full
