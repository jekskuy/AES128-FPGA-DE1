set base [pwd]
do [file join $base compile.do]
vsim -voptargs=+acc work.tb_key_loading
add wave sim:/tb_key_loading/clk sim:/tb_key_loading/reset
add wave sim:/tb_key_loading/req_valid sim:/tb_key_loading/req_ready sim:/tb_key_loading/rsp_valid sim:/tb_key_loading/rsp_ack
add wave -radix hex sim:/tb_key_loading/req_cmd sim:/tb_key_loading/req_flags sim:/tb_key_loading/req_data sim:/tb_key_loading/rsp_status
add wave sim:/tb_key_loading/dut/state sim:/tb_key_loading/dut/key_index sim:/tb_key_loading/dut/keys_ready sim:/tb_key_loading/dut/iv_ready
add wave -radix hex sim:/tb_key_loading/dut/round_keys sim:/tb_key_loading/dut/iv_reg sim:/tb_key_loading/rsp_data
run -all
wave zoom full
