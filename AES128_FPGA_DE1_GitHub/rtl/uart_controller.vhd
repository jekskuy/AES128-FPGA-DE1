-- Parser request 20 byte dan response 23 byte; checksum XOR, handshake dan timeout.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
entity uart_controller is
    generic (CLKS_PER_BIT : positive := 434);
    port (clk, reset : in std_logic; rx_byte : in byte_t; rx_valid, rx_error : in std_logic;
          tx_byte : out byte_t; tx_start : out std_logic; tx_busy : in std_logic;
          req_valid : out std_logic; req_cmd, req_flags : out byte_t; req_data : out block_t;
          req_ready : in std_logic; rsp_valid : in std_logic; rsp_ack : out std_logic;
          rsp_status : in byte_t; rsp_data : in block_t; rsp_cycles : in std_logic_vector(31 downto 0);
          busy, done, error : out std_logic);
end;
architecture rtl of uart_controller is
    -- Request: A5 CMD FLAGS DATA[16] XOR; response: 5A STATUS DATA[16] CYCLES[4] XOR.
    type state_t is (U_SYNC, U_READ, U_DISPATCH, U_WAIT, U_TX_SEND, U_TX_ACCEPT, U_TX_WAIT);
    signal state : state_t;
    signal cmd_reg, flags_reg, checksum, response_checksum : byte_t;
    signal data_reg : block_t;
    signal response_body : std_logic_vector(167 downto 0); -- status + 16 data + 4 cycle bytes
    signal rx_index : integer range 0 to 18;
    signal tx_index : integer range 0 to 22;
    signal tx_current : byte_t;
    signal done_reg, error_reg : std_logic;
    -- Timeout antarbita/byte paket sekitar 200 karakter; mencegah parser macet pada paket terputus.
    constant RX_TIMEOUT : positive := CLKS_PER_BIT * 2000;
    signal gap_count : integer range 0 to RX_TIMEOUT-1;
    function xor_body(b : std_logic_vector(167 downto 0)) return byte_t is
        variable v : byte_t := x"5A";
    begin
        for i in 0 to 20 loop
            v := v xor b(167-8*i downto 160-8*i);
        end loop;
        return v;
    end;
begin
    req_cmd <= cmd_reg;
    req_flags <= flags_reg;
    req_data <= data_reg;
    req_valid <= '1' when state = U_DISPATCH else '0';
    rsp_ack <= '1' when state = U_WAIT and rsp_valid = '1' else '0';
    busy <= '0' when state = U_SYNC else '1';
    done <= done_reg;
    error <= error_reg;
    tx_start <= '1' when state = U_TX_SEND and tx_busy = '0' else '0';
    tx_byte <= tx_current;
    process(tx_index, response_body, response_checksum)
    begin
        if tx_index = 0 then
            tx_current <= x"5A";
        elsif tx_index = 22 then
            tx_current <= response_checksum;
        else
            tx_current <= response_body(175-8*tx_index downto 168-8*tx_index);
        end if;
    end process;
    process(clk)
        variable body_v : std_logic_vector(167 downto 0);
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state <= U_SYNC;
                cmd_reg <= x"00";
                flags_reg <= x"00";
                checksum <= x"00";
                data_reg <= (others => '0');
                response_body <= (others => '0');
                response_checksum <= x"00";
                rx_index <= 0;
                tx_index <= 0;
                gap_count <= 0;
                done_reg <= '0';
                error_reg <= '0';
            else
                case state is
                    when U_SYNC =>
                        if rx_valid = '1' and rx_byte = x"A5" then
                            checksum <= x"A5";
                            rx_index <= 0;
                            gap_count <= 0;
                            done_reg <= '0';
                            error_reg <= '0';
                            state <= U_READ;
                        end if;
                    when U_READ =>
                        if rx_error = '1' or gap_count = RX_TIMEOUT-1 then
                            error_reg <= '1';
                            state <= U_SYNC;
                        elsif rx_valid = '1' then
                            gap_count <= 0;
                            if rx_index = 18 then
                                if rx_byte = checksum then
                                    state <= U_DISPATCH;
                                else
                                    body_v := x"01" & x"00000000000000000000000000000000" & x"00000000";
                                    response_body <= body_v;
                                    response_checksum <= xor_body(body_v);
                                    error_reg <= '1';
                                    tx_index <= 0;
                                    state <= U_TX_SEND;
                                end if;
                            else
                                checksum <= checksum xor rx_byte;
                                if rx_index = 0 then
                                    cmd_reg <= rx_byte;
                                elsif rx_index = 1 then
                                    flags_reg <= rx_byte;
                                else
                                    data_reg <= data_reg(119 downto 0) & rx_byte;
                                end if;
                                rx_index <= rx_index + 1;
                            end if;
                        else
                            gap_count <= gap_count + 1;
                        end if;
                    when U_DISPATCH =>
                        if req_ready = '1' then
                            state <= U_WAIT;
                        end if;
                    when U_WAIT =>
                        if rsp_valid = '1' then
                            body_v := rsp_status & rsp_data & rsp_cycles;
                            response_body <= body_v;
                            response_checksum <= xor_body(body_v);
                            if rsp_status /= x"00" then
                                error_reg <= '1';
                            end if;
                            tx_index <= 0;
                            state <= U_TX_SEND;
                        end if;
                    when U_TX_SEND =>
                        if tx_busy = '0' then
                            state <= U_TX_ACCEPT;
                        end if;
                    when U_TX_ACCEPT =>
                        if tx_busy = '1' then
                            state <= U_TX_WAIT;
                        end if;
                    when U_TX_WAIT =>
                        if tx_busy = '0' then
                            if tx_index = 22 then
                                if error_reg = '0' then
                                    done_reg <= '1';
                                end if;
                                state <= U_SYNC;
                            else
                                tx_index <= tx_index + 1;
                                state <= U_TX_SEND;
                            end if;
                        end if;
                end case;
            end if;
        end if;
    end process;
end;
