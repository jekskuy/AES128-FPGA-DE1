library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
use work.aes_round_keys_pkg.all;
use work.tb_vectors_pkg.all;
entity tb_key_loading is end;
architecture sim of tb_key_loading is
    signal clk, reset, req_valid, rsp_ack : std_logic := '0';
    signal req_ready, rsp_valid : std_logic;
    signal req_cmd, req_flags, rsp_status : byte_t := (others => '0');
    signal req_data, rsp_data : block_t := (others => '0');
    signal rsp_cycles : std_logic_vector(31 downto 0);
    signal finished : boolean := false;
    constant ZERO : block_t := (others => '0');
    constant P1 : block_t := x"6BC1BEE22E409F96E93D7E117393172A";
    constant E1 : block_t := x"3AD77BB40D7A3660A89ECAF32466EF97";
    constant C1 : block_t := x"3B3FD92EB72DAD20333449F8E83CFB4A";
begin
    clk <= not clk after 10 ns when not finished else '0';
    dut : entity work.mode_controller port map(clk, reset, req_valid, req_cmd, req_flags, req_data,
        req_ready, rsp_valid, rsp_ack, rsp_status, rsp_data, rsp_cycles);
    process
        procedure request(cmd, flags : byte_t; data, expected : block_t;
                          status : byte_t := x"00"; expected_cycles : natural := 0) is
        begin
            wait until falling_edge(clk);
            assert req_ready = '1' report "controller not ready" severity failure;
            req_cmd <= cmd; req_flags <= flags; req_data <= data; req_valid <= '1';
            wait until falling_edge(clk); req_valid <= '0';
            if rsp_valid /= '1' then wait until rsp_valid = '1' for 2 us; end if;
            wait for 1 ns;
            assert rsp_valid = '1' report "response timeout" severity failure;
            assert rsp_status = status and rsp_data = expected report "key/IV response mismatch" severity failure;
            assert unsigned(rsp_cycles) = expected_cycles report "cycle count mismatch" severity failure;
            wait until falling_edge(clk); rsp_ack <= '1';
            wait until falling_edge(clk); rsp_ack <= '0';
        end;
        procedure load_keys(keys : round_key_array_t) is
        begin
            for i in 0 to 10 loop
                request(x"06",std_logic_vector(to_unsigned(i,8)),keys(i),keys(i));
            end loop;
        end;
    begin
        reset <= '1'; wait for 50 ns; wait until falling_edge(clk); reset <= '0';
        request(x"02",x"00",P1,ZERO,x"04");
        request(x"07",x"00",NIST_IV,ZERO,x"04");
        request(x"06",x"01",NIST_KEYS(1),ZERO,x"02");
        request(x"06",x"00",NIST_KEYS(0),NIST_KEYS(0));
        request(x"06",x"0A",NIST_KEYS(10),ZERO,x"02");
        request(x"02",x"00",P1,ZERO,x"04");
        load_keys(NIST_KEYS);
        request(x"02",x"00",P1,E1,x"00",10);
        request(x"03",x"03",P1,ZERO,x"04");
        request(x"07",x"00",NIST_IV,NIST_IV);
        request(x"03",x"03",P1,C1,x"00",12);
        request(x"03",x"03",P1,ZERO,x"04");
        load_keys(ALT_KEYS);
        request(x"02",x"00",ALT_P,ALT_E,x"00",10);
        request(x"07",x"00",ALT_IV,ALT_IV);
        request(x"03",x"03",ALT_P,ALT_C,x"00",12);
        reset <= '1'; wait for 50 ns; wait until falling_edge(clk); reset <= '0';
        request(x"02",x"00",ALT_P,ZERO,x"04");
        report "PASS tb_key_loading: ordered upload, readiness, runtime key/IV change, reset" severity note;
        finished <= true; wait;
    end process;
end;
