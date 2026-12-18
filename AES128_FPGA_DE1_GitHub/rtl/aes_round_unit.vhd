-- Satu round AES. Final round melewati MixColumns; AddRoundKey menggunakan XOR.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
entity aes_round_unit is
    port (s_in, round_key : in block_t; final_round : in std_logic;
          s_out : out block_t);
end;
architecture rtl of aes_round_unit is
    signal sb, sr, mc, selected_state : block_t;
begin
    sb <= sub_bytes(s_in);
    sr <= shift_rows(sb);
    mc <= mix_columns(sr);
    -- Unit 1 melewati MixColumns pada FINAL; Unit 2/3 selalu normal.
    selected_state <= sr when final_round = '1' else mc;
    s_out <= selected_state xor round_key;
end;
