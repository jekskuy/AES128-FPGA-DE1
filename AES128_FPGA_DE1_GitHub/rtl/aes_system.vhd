-- Menghubungkan UART RX/TX, parser paket dan pengendali mode AES.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
entity aes_system is
    generic (CLOCK_HZ : positive := 50000000; BAUD : positive := 115200;
             ENABLE_ECB : natural := 1; ENABLE_CFB : natural := 1);
    port (clk, reset, uart_rxd : in std_logic; uart_txd, busy, done, error : out std_logic);
end;
architecture rtl of aes_system is
    constant CLKS_PER_BIT : positive := (CLOCK_HZ + BAUD/2)/BAUD;
    signal rx_byte, tx_byte, req_cmd, req_flags, rsp_status : byte_t;
    signal rx_valid, rx_error, tx_start, tx_busy, req_valid, req_ready, rsp_valid, rsp_ack : std_logic;
    signal req_data, rsp_data : block_t;
    signal rsp_cycles : std_logic_vector(31 downto 0);
begin
    rx : entity work.uart_rx generic map(CLKS_PER_BIT) port map(clk, reset, uart_rxd, rx_byte, rx_valid, rx_error);
    tx : entity work.uart_tx generic map(CLKS_PER_BIT) port map(clk, reset, tx_start, tx_byte, uart_txd, tx_busy);
    protocol : entity work.uart_controller generic map(CLKS_PER_BIT) port map(clk, reset, rx_byte, rx_valid, rx_error,
        tx_byte, tx_start, tx_busy, req_valid, req_cmd, req_flags, req_data, req_ready,
        rsp_valid, rsp_ack, rsp_status, rsp_data, rsp_cycles, busy, done, error);
    modes : entity work.mode_controller generic map(ENABLE_ECB, ENABLE_CFB) port map(clk, reset, req_valid, req_cmd, req_flags, req_data, req_ready,
        rsp_valid, rsp_ack, rsp_status, rsp_data, rsp_cycles);
end;
