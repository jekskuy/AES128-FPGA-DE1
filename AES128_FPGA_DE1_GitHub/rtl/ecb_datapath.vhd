-- Register input plaintext dan output ciphertext untuk ECB encryption.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
entity ecb_datapath is
    port (clk, reset, p_load, c_load : in std_logic;
          plaintext, aes_result : in block_t; aes_input, ciphertext : out block_t);
end;
architecture rtl of ecb_datapath is
    signal p_reg, c_reg : block_t := (others => '0');
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                p_reg <= (others => '0');
                c_reg <= (others => '0');
            else
                if p_load = '1' then
                    p_reg <= plaintext;
                end if;
                if c_load = '1' then
                    c_reg <= aes_result;
                end if;
            end if;
        end if;
    end process;
    aes_input <= p_reg;
    ciphertext <= c_reg;
end;
