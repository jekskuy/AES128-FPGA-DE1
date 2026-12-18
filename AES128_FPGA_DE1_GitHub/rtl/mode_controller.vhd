-- Memilih ECB/CFB, berbagi satu AES encryption core, mengatur sesi dan counter siklus.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
use work.aes_round_keys_pkg.all;
entity mode_controller is
    generic (ENABLE_ECB : natural := 1; ENABLE_CFB : natural := 1);
    port (clk, reset : in std_logic;
          req_valid : in std_logic; req_cmd, req_flags : in byte_t; req_data : in block_t;
          req_ready : out std_logic;
          rsp_valid : out std_logic; rsp_ack : in std_logic;
          rsp_status : out byte_t; rsp_data : out block_t; rsp_cycles : out std_logic_vector(31 downto 0));
end;
architecture rtl of mode_controller is
    -- RK0 memulai pemuatan; RK10 menyelesaikan pemuatan.
    signal round_keys : round_key_array_t;
    signal key_index : integer range 0 to 10;
    signal keys_ready, iv_ready : std_logic;
    signal iv_reg : block_t;
    type state_t is (M_IDLE, M_ECB_START, M_ECB_WAIT, M_CFB_START, M_CFB_IV,
                     M_CFB_BLOCK, M_CFB_WAIT, M_REPLY);
    signal state : state_t;
    signal cmd_reg, flags_reg, session_cmd, status_reg : byte_t;
    signal data_reg, result_reg : block_t;
    signal session_active : std_logic;
    signal cycles : unsigned(31 downto 0);
    signal ecb_start, ecb_aes_start, ecb_done, ecb_aes_done : std_logic;
    signal cfb_start, iv_valid, block_valid, block_ready, cfb_aes_start,
           cfb_done, cfb_aes_done, result_ack, cfb_mode : std_logic;
    signal ecb_aes_input, cfb_aes_input, ecb_result, cfb_result : block_t;
    signal aes_input, aes_result : block_t;
    signal aes_start, aes_done, select_cfb : std_logic;
begin
    req_ready <= '1' when state = M_IDLE else '0';
    rsp_valid <= '1' when state = M_REPLY else '0';
    rsp_status <= status_reg;
    rsp_data <= result_reg;
    rsp_cycles <= std_logic_vector(cycles);
    ecb_start <= '1' when state = M_ECB_START else '0';
    cfb_start <= '1' when state = M_CFB_START else '0';
    iv_valid <= '1' when state = M_CFB_IV else '0';
    block_valid <= '1' when state = M_CFB_BLOCK else '0';
    result_ack <= '1' when state = M_CFB_WAIT and cfb_done = '1' else '0';
    cfb_mode <= '1' when cmd_reg = x"04" else '0';
    -- Select ditahan selama transaksi; satu AES core fisik.
    select_cfb <= '1' when cmd_reg = x"03" or cmd_reg = x"04" else '0';
    aes_input <= cfb_aes_input when select_cfb = '1' else ecb_aes_input;
    aes_start <= cfb_aes_start when select_cfb = '1' else ecb_aes_start;
    cfb_aes_done <= aes_done and select_cfb;
    ecb_aes_done <= aes_done and not select_cfb;
    with_ecb : if ENABLE_ECB /= 0 generate
        ecb : entity work.ecb_controller port map(clk, reset, ecb_start, keys_ready, ecb_aes_done,
            data_reg, aes_result, ecb_aes_input, ecb_result, ecb_aes_start, ecb_done);
    end generate;
    without_ecb : if ENABLE_ECB = 0 generate
        ecb_aes_start <= '0';
        ecb_done <= '0';
        ecb_aes_input <= (others => '0');
        ecb_result <= (others => '0');
    end generate;
    with_cfb : if ENABLE_CFB /= 0 generate
        cfb : entity work.cfb_controller port map(clk, reset, cfb_start, keys_ready, iv_valid,
            block_valid, cfb_aes_done, result_ack, cfb_mode, flags_reg(1), iv_reg, data_reg, aes_result,
            cfb_aes_input, cfb_result, block_ready, cfb_aes_start, cfb_done);
    end generate;
    without_cfb : if ENABLE_CFB = 0 generate
        cfb_aes_start <= '0';
        cfb_done <= '0';
        block_ready <= '0';
        cfb_aes_input <= (others => '0');
        cfb_result <= (others => '0');
    end generate;
    core : entity work.aes_core port map(clk, reset, aes_start, aes_input, round_keys, aes_result, aes_done);
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state <= M_IDLE;
                cmd_reg <= x"00";
                flags_reg <= x"00";
                session_cmd <= x"00";
                status_reg <= x"00";
                data_reg <= (others => '0');
                result_reg <= (others => '0');
                session_active <= '0';
                round_keys <= (others => (others => '0'));
                key_index <= 0;
                keys_ready <= '0';
                iv_ready <= '0';
                iv_reg <= (others => '0');
                cycles <= (others => '0');
            else
                -- Hitung dari penerimaan request sampai penangkapan hasil; tidak termasuk UART.
                if state /= M_IDLE and state /= M_REPLY then
                    cycles <= cycles + 1;
                end if;
                case state is
                    when M_IDLE =>
                        if req_valid = '1' then
                            cmd_reg <= req_cmd;
                            flags_reg <= req_flags;
                            data_reg <= req_data;
                            result_reg <= (others => '0');
                            status_reg <= x"00";
                            cycles <= (others => '0');
                            if req_cmd = x"05" then
                                -- Identitas protokol; tidak mengubah sesi CFB.
                                if req_flags /= x"00" then
                                    status_reg <= x"01";
                                else
                                    result_reg <= x"4145533132382D4445312D7632000000";
                                end if;
                                state <= M_REPLY;
                            elsif req_cmd = x"06" then
                                -- Flags = indeks RK0..RK10. Tidak boleh di tengah sesi CFB.
                                if session_active = '1' then
                                    status_reg <= x"02";
                                elsif unsigned(req_flags) > 10 then
                                    status_reg <= x"01";
                                elsif req_flags = x"00" then
                                    round_keys(0) <= req_data;
                                    key_index <= 1;
                                    keys_ready <= '0';
                                    iv_ready <= '0';
                                    result_reg <= req_data;
                                elsif keys_ready = '0' and key_index /= 0 and
                                      unsigned(req_flags) = key_index then
                                    round_keys(key_index) <= req_data;
                                    result_reg <= req_data;
                                    if key_index = 10 then
                                        keys_ready <= '1';
                                        key_index <= 0;
                                    else
                                        key_index <= key_index + 1;
                                    end if;
                                else
                                    status_reg <= x"02";
                                end if;
                                state <= M_REPLY;
                            elsif req_cmd = x"07" then
                                -- IV untuk satu sesi CFB. Tidak mengubah feedback sesi aktif.
                                if ENABLE_CFB = 0 then
                                    status_reg <= x"03";
                                elsif req_flags /= x"00" then
                                    status_reg <= x"01";
                                elsif session_active = '1' then
                                    status_reg <= x"02";
                                elsif keys_ready = '0' then
                                    status_reg <= x"04";
                                else
                                    iv_reg <= req_data;
                                    iv_ready <= '1';
                                    result_reg <= req_data;
                                end if;
                                state <= M_REPLY;
                            elsif req_cmd = x"02" then
                                if ENABLE_ECB = 0 then
                                    status_reg <= x"03";
                                    state <= M_REPLY;
                                elsif req_flags /= x"00" then
                                    status_reg <= x"01";
                                    state <= M_REPLY;
                                elsif session_active = '1' then
                                    status_reg <= x"02";
                                    state <= M_REPLY;
                                elsif keys_ready = '0' then
                                    status_reg <= x"04";
                                    state <= M_REPLY;
                                else
                                    state <= M_ECB_START;
                                end if;
                            elsif req_cmd = x"03" or req_cmd = x"04" then
                                if ENABLE_CFB = 0 then
                                    status_reg <= x"03";
                                    state <= M_REPLY;
                                elsif req_flags(7 downto 2) /= "000000" then
                                    status_reg <= x"01";
                                    state <= M_REPLY;
                                elsif req_flags(0) = '1' then
                                    if session_active = '1' then
                                        status_reg <= x"02";
                                        state <= M_REPLY;
                                    elsif keys_ready = '0' or iv_ready = '0' then
                                        status_reg <= x"04";
                                        state <= M_REPLY;
                                    else
                                        iv_ready <= '0';
                                        session_active <= '1';
                                        session_cmd <= req_cmd;
                                        state <= M_CFB_START;
                                    end if;
                                elsif session_active = '1' and session_cmd = req_cmd then
                                    state <= M_CFB_BLOCK;
                                else
                                    status_reg <= x"02";
                                    state <= M_REPLY;
                                end if;
                            else
                                status_reg <= x"03";
                                state <= M_REPLY;
                            end if;
                        end if;
                    when M_ECB_START =>
                        state <= M_ECB_WAIT;
                    when M_ECB_WAIT =>
                        if ecb_done = '1' then
                            result_reg <= ecb_result;
                            state <= M_REPLY;
                        end if;
                    when M_CFB_START =>
                        state <= M_CFB_IV;
                    when M_CFB_IV =>
                        state <= M_CFB_BLOCK;
                    when M_CFB_BLOCK =>
                        if block_ready = '1' then
                            state <= M_CFB_WAIT;
                        end if;
                    when M_CFB_WAIT =>
                        if cfb_done = '1' then
                            result_reg <= cfb_result;
                            if flags_reg(1) = '1' then
                                session_active <= '0';
                            end if;
                            state <= M_REPLY;
                        end if;
                    when M_REPLY =>
                        if rsp_ack = '1' then
                            state <= M_IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process;
end;
