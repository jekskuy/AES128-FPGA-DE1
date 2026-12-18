# Jalankan dari GUI ModelSim melalui Transcript.
set base [pwd]
do [file join $base compile.do]
# Setiap testbench mempunyai assertion dan pesan PASS; jangan hanya lihat run selesai.
vsim work.tb_key_loading
set BreakOnAssertion 3
run -all
quit -sim
vsim work.tb_aes_core
set BreakOnAssertion 3
run -all
quit -sim
vsim work.tb_ecb
set BreakOnAssertion 3
run -all
quit -sim
vsim work.tb_cfb
set BreakOnAssertion 3
run -all
quit -sim
vsim work.tb_uart
set BreakOnAssertion 3
run -all
quit -sim
vsim work.tb_aes_top
set BreakOnAssertion 3
run -all
quit -sim
echo "Periksa enam pesan PASS pada Transcript; jangan lanjut jika ada failure."
