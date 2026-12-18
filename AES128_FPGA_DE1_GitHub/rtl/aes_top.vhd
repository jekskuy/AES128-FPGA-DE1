-- Antarmuka pin board DE1. QSF final mengatur CLOCK_HZ = 27000000.
-- Nilai generic bawaan dipertahankan untuk kompatibilitas dengan rancangan awal.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
entity aes_top is
    generic (CLOCK_HZ : positive := 50000000; ENABLE_ECB : natural := 1; ENABLE_CFB : natural := 1);
    port (CLOCK_IN : in std_logic; KEY0 : in std_logic; UART_RXD : in std_logic;
          UART_TXD : out std_logic; LEDG : out std_logic_vector(3 downto 0));
end;
architecture rtl of aes_top is
    signal reset_meta, reset : std_logic := '1';
    signal busy, done, error : std_logic;
begin
    -- KEY0 aktif rendah. Reset sinkron untuk FSM/datapath.
    process(CLOCK_IN)
    begin
        if rising_edge(CLOCK_IN) then
            reset_meta <= not KEY0;
            reset <= reset_meta;
        end if;
    end process;
    sys : entity work.aes_system generic map(CLOCK_HZ, 115200, ENABLE_ECB, ENABLE_CFB)
        port map(CLOCK_IN, reset, UART_RXD, UART_TXD, busy, done, error);
    LEDG(0) <= not busy and not reset;
    LEDG(1) <= busy and not reset;
    LEDG(2) <= done and not reset;
    LEDG(3) <= error and not reset;
end;
