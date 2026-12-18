-- FSM CFB: IDLE, INIT_IV, READY, START_AES, WAIT_AES, COMMIT, DONE.
-- COMMIT menyimpan output dan memperbarui feedback; DONE menunggu pengakuan hasil.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
entity cfb_fsm is
    port (clk, reset, session_start, keys_ready, iv_valid, block_valid,
          aes_done, result_ack, last_reg : in std_logic;
          iv_load, mode_load, block_ready, data_load, last_load, aes_start,
          out_load, fb_update, done : out std_logic);
end;
architecture rtl of cfb_fsm is
    type state_t is (C_IDLE, C_INIT_IV, C_READY, C_START_AES, C_WAIT_AES, C_COMMIT, C_DONE);
    signal state, next_state : state_t;
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state <= C_IDLE;
            else
                state <= next_state;
            end if;
        end if;
    end process;
    process(state, session_start, keys_ready, iv_valid, block_valid, aes_done, result_ack, last_reg)
    begin
        next_state <= state;
        iv_load <= '0';
        mode_load <= '0';
        block_ready <= '0';
        data_load <= '0';
        last_load <= '0';
        aes_start <= '0';
        out_load <= '0';
        fb_update <= '0';
        done <= '0';
        case state is
            when C_IDLE =>
                if session_start = '1' and keys_ready = '1' then
                    next_state <= C_INIT_IV;
                end if;
            when C_INIT_IV =>
                if iv_valid = '1' then
                    iv_load <= '1';
                    mode_load <= '1';
                    next_state <= C_READY;
                end if;
            when C_READY =>
                block_ready <= '1';
                if block_valid = '1' then
                    data_load <= '1';
                    last_load <= '1';
                    next_state <= C_START_AES;
                end if;
            when C_START_AES =>
                aes_start <= '1';
                next_state <= C_WAIT_AES;
            when C_WAIT_AES =>
                if aes_done = '1' then
                    next_state <= C_COMMIT;
                end if;
            when C_COMMIT =>
                out_load <= '1';
                fb_update <= '1';
                next_state <= C_DONE;
            when C_DONE =>
                done <= '1';
                if result_ack = '1' then
                    if last_reg = '1' then
                        next_state <= C_IDLE;
                    else
                        next_state <= C_READY;
                    end if;
                end if;
        end case;
    end process;
end;
