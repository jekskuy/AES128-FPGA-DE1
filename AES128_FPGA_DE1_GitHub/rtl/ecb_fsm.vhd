-- FSM ECB: IDLE menerima plaintext; START_AES memulai core; WAIT_AES menunggu;
-- STORE menyimpan ciphertext; DONE menandai hasil siap.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
entity ecb_fsm is
    port (clk, reset, start, keys_ready, aes_done : in std_logic;
          p_load, aes_start, c_load, ecb_done : out std_logic);
end;
architecture rtl of ecb_fsm is
    type state_t is (E_IDLE, E_START_AES, E_WAIT_AES, E_STORE, E_DONE);
    signal state, next_state : state_t;
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state <= E_IDLE;
            else
                state <= next_state;
            end if;
        end if;
    end process;
    process(state, start, keys_ready, aes_done)
    begin
        next_state <= state;
        p_load <= '0';
        aes_start <= '0';
        c_load <= '0';
        ecb_done <= '0';
        case state is
            when E_IDLE =>
                if start = '1' and keys_ready = '1' then
                    p_load <= '1';
                    next_state <= E_START_AES;
                end if;
            when E_START_AES =>
                aes_start <= '1';
                next_state <= E_WAIT_AES;
            when E_WAIT_AES =>
                if aes_done = '1' then
                    next_state <= E_STORE;
                end if;
            when E_STORE =>
                c_load <= '1';
                next_state <= E_DONE;
            when E_DONE =>
                ecb_done <= '1';
                if start = '0' then
                    next_state <= E_IDLE;
                end if;
        end case;
    end process;
end;
