-- Menyimpan data, feedback dan output; hasil AES di-XOR dengan data.
-- Feedback memakai ciphertext output saat encrypt, ciphertext input saat decrypt.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
entity cfb_datapath is
    port (clk, reset, iv_load, mode_load, data_load, last_load, out_load, fb_update : in std_logic;
          mode_in, last_in : in std_logic; iv_in, data_in, aes_result : in block_t;
          aes_input, data_out : out block_t; last_reg : out std_logic);
end;
architecture rtl of cfb_datapath is
    signal data_reg, fb_reg, out_reg, xor_result, fb_next : block_t := (others => '0');
    signal mode_reg, last_q : std_logic := '0';
begin
    xor_result <= data_reg xor aes_result;
    fb_next <= xor_result when mode_reg = '0' else data_reg;
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                data_reg <= (others => '0');
                fb_reg <= (others => '0');
                out_reg <= (others => '0');
                mode_reg <= '0';
                last_q <= '0';
            else
                if data_load = '1' then
                    data_reg <= data_in;
                end if;
                if mode_load = '1' then
                    mode_reg <= mode_in;
                end if;
                if last_load = '1' then
                    last_q <= last_in;
                end if;
                if iv_load = '1' then
                    fb_reg <= iv_in;
                elsif fb_update = '1' then
                    fb_reg <= fb_next;
                end if;
                if out_load = '1' then
                    out_reg <= xor_result;
                end if;
            end if;
        end if;
    end process;
    aes_input <= fb_reg;
    data_out <= out_reg;
    last_reg <= last_q;
end;
