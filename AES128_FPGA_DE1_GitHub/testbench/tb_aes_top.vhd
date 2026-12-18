library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.aes_functions_pkg.all;
use work.aes_round_keys_pkg.all;
use work.tb_vectors_pkg.all;
entity tb_aes_top is end;
architecture sim of tb_aes_top is
    -- Timing dipercepat untuk simulasi; rasio clock/baud tetap 32.
    constant CPB : positive := 32;
    constant BIT_TIME : time := 640 ns;
    signal clk, reset, tx, busy, done, error : std_logic := '0';
    signal rx : std_logic := '1';
    signal host_byte : byte_t;
    signal host_valid, host_error : std_logic;
    signal finished : boolean := false;
    type blocks_t is array (0 to 3) of block_t;
    constant P : blocks_t := (x"6BC1BEE22E409F96E93D7E117393172A", x"AE2D8A571E03AC9C9EB76FAC45AF8E51", x"30C81C46A35CE411E5FBC1191A0A52EF", x"F69F2445DF4F9B17AD2B417BE66C3710");
    constant E : blocks_t := (x"3AD77BB40D7A3660A89ECAF32466EF97", x"F5D3D58503B9699DE785895A96FDBAAF", x"43B1CD7F598ECE23881B00E3ED030688", x"7B0C785E27E8AD3F8223207104725DD4");
    constant C : blocks_t := (x"3B3FD92EB72DAD20333449F8E83CFB4A", x"C8A64537A0B3A93FCDE3CDAD9F1CE58B", x"26751F67A3CBB140B1808CF187A4F4DF", x"C04B05357C5D1C0EEAC4C66F9FF7F2E6");
begin
    clk <= not clk after 10 ns when not finished else '0';
    dut : entity work.aes_system generic map(3200000,100000) port map(clk, reset, rx, tx, busy, done, error);
    host_rx : entity work.uart_rx generic map(CPB) port map(clk, reset, tx, host_byte, host_valid, host_error);
    process
        procedure send_byte(b : byte_t) is begin
            rx <= '0'; wait for BIT_TIME;
            for i in 0 to 7 loop rx <= b(i); wait for BIT_TIME; end loop;
            rx <= '1'; wait for BIT_TIME;
        end;
        procedure recv_byte(variable b : out byte_t) is begin
            wait until host_valid = '1' for 100 us;
            assert host_valid = '1' and host_error = '0' report "UART response timeout" severity failure;
            b := host_byte;
        end;
        procedure exchange(cmd, flags : byte_t; data, expected : block_t;
                           status : byte_t := x"00"; corrupt : boolean := false) is
            variable check, b, v : byte_t;
            variable result : block_t;
            variable count : std_logic_vector(31 downto 0);
        begin
            check := x"A5" xor cmd xor flags;
            send_byte(x"A5"); send_byte(cmd); send_byte(flags);
            for i in 0 to 15 loop
                v := data(127-8*i downto 120-8*i); check := check xor v; send_byte(v);
            end loop;
            if corrupt then check := not check; end if;
            send_byte(check);
            recv_byte(b); assert b = x"5A" report "bad response header" severity failure;
            check := b;
            recv_byte(b); check := check xor b; assert b = status report "bad response status" severity failure;
            for i in 0 to 15 loop
                recv_byte(b); result(127-8*i downto 120-8*i) := b; check := check xor b;
            end loop;
            for i in 0 to 3 loop
                recv_byte(b); count(31-8*i downto 24-8*i) := b; check := check xor b;
            end loop;
            recv_byte(b); assert b = check report "response checksum mismatch" severity failure;
            assert result = expected report "integrated result mismatch" severity failure;
            if status = x"00" and cmd = x"02" then
                assert unsigned(count) = 10 report "ECB cycles mismatch" severity failure;
            elsif status = x"00" and (cmd = x"03" or cmd = x"04") then
                if flags(0) = '1' then
                    assert unsigned(count) = 12 report "CFB first cycles mismatch" severity failure;
                else
                    assert unsigned(count) = 10 report "CFB next cycles mismatch" severity failure;
                end if;
                report "controller cycles=" & integer'image(to_integer(unsigned(count))) severity note;
            else
                assert unsigned(count) = 0 report "configuration/error count must be zero" severity failure;
            end if;
            wait for 2*BIT_TIME;
        end;
        procedure load_keys(keys : round_key_array_t) is
        begin
            for i in 0 to 10 loop
                exchange(x"06",std_logic_vector(to_unsigned(i,8)),keys(i),keys(i));
            end loop;
        end;
        variable f : byte_t;
        constant ZERO : block_t := (others => '0');
    begin
        reset <= '1'; wait for 100 ns; wait until falling_edge(clk); reset <= '0'; wait for BIT_TIME;
        exchange(x"05",x"00",ZERO,x"4145533132382D4445312D7632000000");
        exchange(x"02",x"00",P(0),ZERO,x"01",true);
        exchange(x"04",x"00",C(0),ZERO,x"02");
        exchange(x"FF",x"00",ZERO,ZERO,x"03");
        exchange(x"02",x"00",P(0),ZERO,x"04");
        exchange(x"06",x"0B",NIST_KEYS(0),ZERO,x"01");
        exchange(x"06",x"01",NIST_KEYS(1),ZERO,x"02");
        exchange(x"06",x"00",NIST_KEYS(0),NIST_KEYS(0));
        exchange(x"06",x"02",NIST_KEYS(2),ZERO,x"02");
        exchange(x"02",x"00",P(0),ZERO,x"04");
        load_keys(NIST_KEYS);
        exchange(x"03",x"03",P(0),ZERO,x"04");
        for i in 0 to 3 loop exchange(x"02",x"00",P(i),E(i)); end loop;
        for direction in 0 to 1 loop
            exchange(x"07",x"00",NIST_IV,NIST_IV);
            for i in 0 to 3 loop
                f := x"00"; if i = 0 then f(0) := '1'; end if; if i = 3 then f(1) := '1'; end if;
                if direction = 0 then exchange(x"03",f,P(i),C(i));
                else exchange(x"04",f,C(i),P(i)); end if;
                if i = 0 then
                    exchange(x"06",x"00",ALT_KEYS(0),ZERO,x"02");
                    exchange(x"07",x"00",ALT_IV,ZERO,x"02");
                end if;
            end loop;
        end loop;
        exchange(x"07",x"00",NIST_IV,NIST_IV);
        exchange(x"03",x"03",P(0),C(0));
        exchange(x"02",x"00",P(0),E(0));
        -- Pergantian master key dan IV tanpa reset atau reprogram FPGA.
        load_keys(ALT_KEYS);
        exchange(x"02",x"00",ALT_P,ALT_E);
        exchange(x"07",x"00",ALT_IV,ALT_IV);
        exchange(x"03",x"03",ALT_P,ALT_C);
        exchange(x"07",x"00",ALT_IV,ALT_IV);
        exchange(x"04",x"03",ALT_C,ALT_P);
        reset <= '1'; wait for 100 ns; wait until falling_edge(clk); reset <= '0'; wait for BIT_TIME;
        exchange(x"02",x"00",ALT_P,ZERO,x"04");
        report "PASS tb_aes_top: UART frames, NIST ECB/CFB, error and mode switching" severity note;
        finished <= true; wait;
    end process;
end;
