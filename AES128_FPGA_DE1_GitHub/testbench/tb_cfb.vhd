library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
use work.aes_round_keys_pkg.all;
use work.tb_vectors_pkg.all;
entity tb_cfb is end;
architecture sim of tb_cfb is
    signal clk, reset, session_start, iv_valid, block_valid, result_ack, mode_in, last_in : std_logic := '0';
    signal block_ready, aes_start, aes_done, done : std_logic;
    signal din, dout, ai, ao : block_t := (others => '0');
    signal finished : boolean := false;
    constant iv : block_t := x"000102030405060708090A0B0C0D0E0F";
    type blocks_t is array (0 to 3) of block_t;
    constant P : blocks_t := (x"6BC1BEE22E409F96E93D7E117393172A", x"AE2D8A571E03AC9C9EB76FAC45AF8E51", x"30C81C46A35CE411E5FBC1191A0A52EF", x"F69F2445DF4F9B17AD2B417BE66C3710");
    constant E : blocks_t := (x"3AD77BB40D7A3660A89ECAF32466EF97", x"F5D3D58503B9699DE785895A96FDBAAF", x"43B1CD7F598ECE23881B00E3ED030688", x"7B0C785E27E8AD3F8223207104725DD4");
    constant C : blocks_t := (x"3B3FD92EB72DAD20333449F8E83CFB4A", x"C8A64537A0B3A93FCDE3CDAD9F1CE58B", x"26751F67A3CBB140B1808CF187A4F4DF", x"C04B05357C5D1C0EEAC4C66F9FF7F2E6");
begin
    clk <= not clk after 10 ns when not finished else '0';
    dut : entity work.cfb_controller port map(clk, reset, session_start, '1', iv_valid, block_valid,
        aes_done, result_ack, mode_in, last_in, iv, din, ao, ai, dout, block_ready, aes_start, done);
    core : entity work.aes_core port map(clk, reset, aes_start, ai, NIST_KEYS, ao, aes_done);
    process begin
        reset <= '1'; wait for 50 ns; wait until falling_edge(clk); reset <= '0';
        for direction in 0 to 1 loop
            wait until falling_edge(clk); session_start <= '1';
            if direction = 0 then mode_in <= '0'; else mode_in <= '1'; end if;
            wait until falling_edge(clk); session_start <= '0';
            wait for 60 ns; assert block_ready = '0' report "IV handshake ignored" severity failure;
            wait until falling_edge(clk); iv_valid <= '1';
            wait until falling_edge(clk); iv_valid <= '0';
            for i in 0 to 3 loop
                assert block_ready = '1' report "CFB not ready" severity failure;
                if direction = 0 then din <= P(i); else din <= C(i); end if;
                if i = 3 then last_in <= '1'; else last_in <= '0'; end if;
                block_valid <= '1'; wait until falling_edge(clk); block_valid <= '0';
                wait until done = '1' for 1 us; wait for 1 ns;
                assert done = '1' report "CFB timeout" severity failure;
                if direction = 0 then assert dout = C(i) report "CFB enc mismatch" severity failure;
                else assert dout = P(i) report "CFB dec mismatch" severity failure; end if;
                assert ai = C(i) report "CFB feedback must be ciphertext" severity failure;
                wait for 60 ns; assert done = '1' report "CFB done not held" severity failure;
                wait until falling_edge(clk); result_ack <= '1';
                wait until falling_edge(clk); result_ack <= '0';
            end loop;
            assert block_ready = '0' report "CFB last block did not end session" severity failure;
        end loop;
        report "PASS tb_cfb: NIST four blocks in both directions, feedback and handshake" severity note;
        finished <= true; wait;
    end process;
end;
