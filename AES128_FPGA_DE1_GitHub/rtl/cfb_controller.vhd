-- Menghubungkan FSM dan datapath CFB encrypt/decrypt.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
entity cfb_controller is
    port (clk, reset, session_start, keys_ready, iv_valid, block_valid,
          aes_done, result_ack, mode_in, last_in : in std_logic;
          iv_in, data_in, aes_result : in block_t;
          aes_input, data_out : out block_t; block_ready, aes_start, done : out std_logic);
end;
architecture rtl of cfb_controller is
    signal iv_load, mode_load, data_load, last_load, out_load, fb_update, last_reg : std_logic;
begin
    ctrl : entity work.cfb_fsm port map(clk, reset, session_start, keys_ready, iv_valid,
        block_valid, aes_done, result_ack, last_reg, iv_load, mode_load, block_ready,
        data_load, last_load, aes_start, out_load, fb_update, done);
    dp : entity work.cfb_datapath port map(clk, reset, iv_load, mode_load, data_load,
        last_load, out_load, fb_update, mode_in, last_in, iv_in, data_in, aes_result,
        aes_input, data_out, last_reg);
end;
