-- Register state, pemilihan round key dan tiga unit round kombinasi.
-- Initial: RK0; RUN: round 1-9 dalam tiga kelompok; FINAL: round 10 tanpa MixColumns.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
use work.aes_round_keys_pkg.all;
entity aes_datapath is
    port (clk, reset, init_en, round_en, final_en, cnt_rst, cnt_inc : in std_logic;
          aes_input : in block_t; round_keys : in round_key_array_t; aes_result : out block_t;
          round_group : out unsigned(1 downto 0));
end;
architecture rtl of aes_datapath is
    signal state_reg, init_result, writeback, result_mux : block_t := (others => '0');
    signal r1, r2, r3, rk1, rk2, rk3 : block_t;
    signal group_reg : unsigned(1 downto 0) := (others => '0');
    signal write_en : std_logic;
begin
    init_result <= aes_input xor ROUND_KEYS(0);
    -- Round Key Bank: tiga key per kelompok, RK10 hanya pada Unit 1.
    process(group_reg, final_en, round_keys)
    begin
        case group_reg is
            when "00" =>
                rk1 <= ROUND_KEYS(1);
                rk2 <= ROUND_KEYS(2);
                rk3 <= ROUND_KEYS(3);
            when "01" =>
                rk1 <= ROUND_KEYS(4);
                rk2 <= ROUND_KEYS(5);
                rk3 <= ROUND_KEYS(6);
            when others =>
                rk1 <= ROUND_KEYS(7);
                rk2 <= ROUND_KEYS(8);
                rk3 <= ROUND_KEYS(9);
        end case;
        if final_en = '1' then
            rk1 <= ROUND_KEYS(10);
        end if;
    end process;
    unit1 : entity work.aes_round_unit port map(state_reg, rk1, final_en, r1);
    unit2 : entity work.aes_round_unit port map(r1, rk2, '0', r2);
    unit3 : entity work.aes_round_unit port map(r2, rk3, '0', r3);
    result_mux <= r1 when final_en = '1' else r3;
    writeback <= init_result when init_en = '1' else result_mux;
    write_en <= init_en or round_en or final_en;
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state_reg <= (others => '0');
                group_reg <= (others => '0');
            else
                if write_en = '1' then
                    state_reg <= writeback;
                end if;
                if cnt_rst = '1' then
                    group_reg <= (others => '0');
                elsif cnt_inc = '1' then
                    group_reg <= group_reg + 1;
                end if;
            end if;
        end if;
    end process;
    round_group <= group_reg;
    aes_result <= state_reg;
end;
