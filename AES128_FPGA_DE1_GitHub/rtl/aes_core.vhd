-- Menghubungkan FSM pengendali AES dengan datapath.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
use work.aes_round_keys_pkg.all;
entity aes_core is
    port (clk, reset, start : in std_logic; aes_input : in block_t; round_keys : in round_key_array_t;
          aes_result : out block_t; done : out std_logic);
end;
architecture rtl of aes_core is
    signal init_en, round_en, final_en, cnt_rst, cnt_inc : std_logic;
    signal round_group : unsigned(1 downto 0);
begin
    ctrl : entity work.aes_fsm port map(clk, reset, start, round_group,
        init_en, round_en, final_en, cnt_rst, cnt_inc, done);
    dp : entity work.aes_datapath port map(clk, reset, init_en, round_en, final_en,
        cnt_rst, cnt_inc, aes_input, round_keys, aes_result, round_group);
end;
