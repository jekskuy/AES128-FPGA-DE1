-- Mengirim byte UART 8N1 dengan start bit, delapan bit data dan stop bit.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
entity uart_tx is
    generic (CLKS_PER_BIT : positive := 434);
    port (clk, reset, start : in std_logic; data_in : in std_logic_vector(7 downto 0);
          tx, busy : out std_logic);
end;
architecture rtl of uart_tx is
    signal frame : std_logic_vector(9 downto 0) := (others => '1');
    signal active : std_logic := '0';
    signal count : integer range 0 to CLKS_PER_BIT-1;
    signal bit_index : integer range 0 to 9;
begin
    tx <= frame(bit_index) when active = '1' else '1';
    busy <= active;
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                active <= '0';
                count <= 0;
                bit_index <= 0;
                frame <= (others => '1');
            elsif active = '0' then
                if start = '1' then
                    frame <= '1' & data_in & '0';
                    active <= '1';
                    count <= 0;
                    bit_index <= 0;
                end if;
            elsif count = CLKS_PER_BIT-1 then
                count <= 0;
                if bit_index = 9 then
                    active <= '0';
                    bit_index <= 0;
                else
                    bit_index <= bit_index + 1;
                end if;
            else
                count <= count + 1;
            end if;
        end if;
    end process;
end;
