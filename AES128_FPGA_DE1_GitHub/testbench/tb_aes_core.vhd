library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
use work.aes_round_keys_pkg.all;
use work.tb_vectors_pkg.all;
entity tb_aes_core is end;
architecture sim of tb_aes_core is
    signal clk, reset, start, done : std_logic := '0';
    signal din, dout : block_t := (others => '0');
    signal finished : boolean := false;
    type blocks_t is array (0 to 3) of block_t;
    constant P : blocks_t := (x"6BC1BEE22E409F96E93D7E117393172A", x"AE2D8A571E03AC9C9EB76FAC45AF8E51", x"30C81C46A35CE411E5FBC1191A0A52EF", x"F69F2445DF4F9B17AD2B417BE66C3710");
    constant E : blocks_t := (x"3AD77BB40D7A3660A89ECAF32466EF97", x"F5D3D58503B9699DE785895A96FDBAAF", x"43B1CD7F598ECE23881B00E3ED030688", x"7B0C785E27E8AD3F8223207104725DD4");
    constant C : blocks_t := (x"3B3FD92EB72DAD20333449F8E83CFB4A", x"C8A64537A0B3A93FCDE3CDAD9F1CE58B", x"26751F67A3CBB140B1808CF187A4F4DF", x"C04B05357C5D1C0EEAC4C66F9FF7F2E6");
    type stages_t is array (0 to 4) of block_t;
    constant stages : stages_t := (x"40BFABF406EE4D3042CA6B997A5C5816", x"ACD1EC9CA242E2C31F690F7AB704B90F", x"CD4DC0137EB3BA1993B939FF2BD3BCF7", x"BB36C7EB88334D49A4E7112E74F182C4", x"3AD77BB40D7A3660A89ECAF32466EF97");
begin
    clk <= not clk after 10 ns when not finished else '0';
    dut : entity work.aes_core port map(clk, reset, start, din, NIST_KEYS, dout, done);
    process
    begin
        reset <= '1'; wait for 50 ns; wait until falling_edge(clk); reset <= '0';
        for i in 0 to 3 loop
            wait until falling_edge(clk); din <= P(i); start <= '1';
            wait until rising_edge(clk); wait for 1 ns; start <= '0';
            for j in 0 to 4 loop
                wait until rising_edge(clk); wait for 1 ns;
                if i = 0 then assert dout = stages(j) report "AES group checkpoint mismatch" severity failure; end if;
                if j < 4 then assert done = '0' report "done too early" severity failure; end if;
            end loop;
            assert done = '1' and dout = E(i) report "AES core NIST mismatch" severity failure;
            wait until rising_edge(clk); wait for 1 ns;
        end loop;
        report "PASS tb_aes_core: 4 NIST blocks and 5 writeback stages" severity note;
        finished <= true; wait;
    end process;
end;
