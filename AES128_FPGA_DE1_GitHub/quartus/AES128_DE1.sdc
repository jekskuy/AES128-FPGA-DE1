# Clock fisik; semua controller dan UART berada dalam domain yang sama.
create_clock -name sys_clk -period 37.037037 [get_ports {CLOCK_IN}]
# Input asinkron: disinkronkan oleh dua FF di RTL.
set_false_path -from [get_ports {KEY0 UART_RXD}]
# UART TX/LED tidak memiliki clock penerima sinkron eksternal.
set_false_path -to [get_ports {UART_TXD LEDG[*]}]
