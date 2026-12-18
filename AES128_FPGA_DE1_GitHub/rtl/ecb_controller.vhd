-- Menghubungkan FSM ECB dengan register plaintext/ciphertext.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
entity ecb_controller is
    port (clk, reset, start, keys_ready, aes_done : in std_logic;
          plaintext, aes_result : in block_t;
          aes_input, ciphertext : out block_t; aes_start, ecb_done : out std_logic);
end;
architecture rtl of ecb_controller is
    signal p_load, c_load : std_logic;
begin
    ctrl : entity work.ecb_fsm port map(clk, reset, start, keys_ready, aes_done,
        p_load, aes_start, c_load, ecb_done);
    dp : entity work.ecb_datapath port map(clk, reset, p_load, c_load, plaintext,
        aes_result, aes_input, ciphertext);
end;
