-- FSM AES: IDLE menunggu start; INIT menulis XOR RK0; RUN menjalankan tiga kelompok;
-- FINAL menjalankan round 10; DONE memberi tanda hasil tersedia.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
entity aes_fsm is
    port (clk, reset, start : in std_logic;
          round_group : in unsigned(1 downto 0);
          init_en, round_en, final_en, cnt_rst, cnt_inc, done : out std_logic);
end;
architecture rtl of aes_fsm is
    type state_t is (S_IDLE, S_INIT, S_RUN, S_FINAL, S_DONE);
    signal state, next_state : state_t;
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state <= S_IDLE;
            else
                state <= next_state;
            end if;
        end if;
    end process;
    process(state, start, round_group)
    begin
        next_state <= state;
        init_en <= '0';
        round_en <= '0';
        final_en <= '0';
        cnt_rst <= '0';
        cnt_inc <= '0';
        done <= '0';
        case state is
            when S_IDLE =>
                if start = '1' then
                    next_state <= S_INIT;
                end if;
            when S_INIT =>
                init_en <= '1';
                cnt_rst <= '1';
                next_state <= S_RUN;
            when S_RUN =>
                round_en <= '1';
                if round_group = 2 then
                    next_state <= S_FINAL;
                else
                    cnt_inc <= '1';
                end if;
            when S_FINAL =>
                final_en <= '1';
                next_state <= S_DONE;
            when S_DONE =>
                done <= '1';
                if start = '0' then
                    next_state <= S_IDLE;
                end if;
        end case;
    end process;
end;
