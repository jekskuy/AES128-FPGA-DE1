library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
entity tb_uart is end;
architecture sim of tb_uart is
    constant CPB : positive := 32;
    signal clk, reset, start, busy, tx, valid, err : std_logic := '0';
    signal din, dout : byte_t := (others => '0');
    signal finished : boolean := false;
begin
    clk <= not clk after 10 ns when not finished else '0';
    a : entity work.uart_tx generic map(CPB) port map(clk, reset, start, din, tx, busy);
    b : entity work.uart_rx generic map(CPB) port map(clk, reset, tx, dout, valid, err);
    process begin
        reset <= '1'; wait for 100 ns; wait until falling_edge(clk); reset <= '0';
        for i in 0 to 255 loop
            wait until falling_edge(clk); din <= std_logic_vector(to_unsigned(i,8)); start <= '1';
            wait until falling_edge(clk); start <= '0';
            wait until valid = '1' for 10 us;
            assert valid = '1' and dout = std_logic_vector(to_unsigned(i,8)) and err = '0'
                report "UART loopback mismatch" severity failure;
            wait until busy = '0' for 2 us;
        end loop;
        report "PASS tb_uart: all 256 byte values" severity note;
        finished <= true; wait;
    end process;
end;
