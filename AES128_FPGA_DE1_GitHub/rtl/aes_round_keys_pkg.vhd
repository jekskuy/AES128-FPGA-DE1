-- Tipe round key saja. Key expansion dilakukan oleh Python.
library ieee;
use ieee.std_logic_1164.all;
package aes_round_keys_pkg is
    type round_key_array_t is array (0 to 10) of std_logic_vector(127 downto 0);
end package;
