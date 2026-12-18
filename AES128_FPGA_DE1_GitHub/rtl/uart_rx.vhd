-- Menerima byte UART 8N1, sinkronisasi RX dan sampling bit.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
entity uart_rx is
    generic (CLKS_PER_BIT : positive := 434);
    port (clk, reset, rx : in std_logic; data_out : out std_logic_vector(7 downto 0);
          valid, frame_error : out std_logic);
end;
architecture rtl of uart_rx is
    type state_t is (RX_IDLE, RX_START, RX_DATA, RX_STOP);
    signal state : state_t;
    signal rx_meta, rx_sync : std_logic := '1';
    signal count : integer range 0 to CLKS_PER_BIT-1;
    signal bit_index : integer range 0 to 7;
    signal data_reg : std_logic_vector(7 downto 0);
begin
    -- Dua flip-flop untuk input serial asinkron.
    process(clk)
    begin
        if rising_edge(clk) then
            rx_meta <= rx;
            rx_sync <= rx_meta;
            if reset = '1' then
                state <= RX_IDLE;
                count <= 0;
                bit_index <= 0;
                data_reg <= (others => '0');
                data_out <= (others => '0');
                valid <= '0';
                frame_error <= '0';
            else
                valid <= '0';
                frame_error <= '0';
                case state is
                    when RX_IDLE =>
                        count <= 0;
                        if rx_sync = '0' then
                            state <= RX_START;
                        end if;
                    when RX_START =>
                        if count = (CLKS_PER_BIT-1)/2 then
                            count <= 0;
                            bit_index <= 0;
                            if rx_sync = '0' then
                                state <= RX_DATA;
                            else
                                state <= RX_IDLE;
                            end if;
                        else
                            count <= count + 1;
                        end if;
                    when RX_DATA =>
                        if count = CLKS_PER_BIT-1 then
                            count <= 0;
                            data_reg(bit_index) <= rx_sync;
                            if bit_index = 7 then
                                state <= RX_STOP;
                            else
                                bit_index <= bit_index + 1;
                            end if;
                        else
                            count <= count + 1;
                        end if;
                    when RX_STOP =>
                        if count = CLKS_PER_BIT-1 then
                            count <= 0;
                            state <= RX_IDLE;
                            if rx_sync = '1' then
                                data_out <= data_reg;
                                valid <= '1';
                            else
                                frame_error <= '1';
                            end if;
                        else
                            count <= count + 1;
                        end if;
                end case;
            end if;
        end if;
    end process;
end;
