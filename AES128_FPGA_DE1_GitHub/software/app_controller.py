"""Key expansion software, konfigurasi FPGA, dan pengukuran performa."""
from time import perf_counter
from aes_reference import key_expansion, ecb_decrypt
from serial_handler import open_port, ping, process, load_round_keys, load_iv, MASTER_KEY, IV

CLOCK_HZ = 27000000
OPERATIONS = ('ecb-encrypt', 'ecb-decrypt', 'cfb-encrypt', 'cfb-decrypt')


def run(operation, data, port='', master_key=MASTER_KEY, iv=IV):
    if operation not in OPERATIONS:
        raise ValueError('Operasi tidak valid.')
    if not data or len(data) % 16 != 0:
        raise ValueError('Input harus satu atau beberapa blok 16 byte, tanpa padding.')
    if len(master_key) != 16 or (operation.startswith('cfb') and len(iv) != 16):
        raise ValueError('Master key dan IV harus 128 bit.')

    mulai = perf_counter()
    round_keys = key_expansion(master_key)
    key_ms = (perf_counter() - mulai) * 1000
    setup_ms = 0.0
    if operation == 'ecb-decrypt':
        mulai = perf_counter()
        hasil = ecb_decrypt(data, round_keys)
        waktu_ms = (perf_counter() - mulai) * 1000
        lokasi = 'Python (software)'
        cycles = []
    else:
        if not port.strip():
            raise ValueError('Pilih COM port FPGA untuk operasi hardware.')
        koneksi = open_port(port)
        try:
            ping(koneksi)  # Tolak firmware v1 sebelum mengirim key.
            # Satu kali konfigurasi per operasi, bukan per blok.
            mulai = perf_counter()
            load_round_keys(koneksi, round_keys)
            if operation.startswith('cfb'):
                load_iv(koneksi, iv)
            setup_ms = (perf_counter() - mulai) * 1000
            mulai = perf_counter()
            hasil, cycles = process(koneksi, operation, data)
            waktu_ms = (perf_counter() - mulai) * 1000
        finally:
            koneksi.close()
        lokasi = 'FPGA (hardware)'
    return hasil, lokasi, cycles, waktu_ms, key_ms, setup_ms


def performance_text(result, clock_hz=CLOCK_HZ):
    hasil, lokasi, cycles, waktu_ms, key_ms, setup_ms = result
    if clock_hz <= 0:
        raise ValueError('Clock harus positif.')
    bits = len(hasil) * 8
    teks = f'Processing Location: {lokasi}\n'
    teks += f'Total Blocks: {len(hasil)//16}\nTotal Bits: {bits}\n\n'
    teks += f'Key Expansion Time: {key_ms:.3f} ms\n'
    if cycles:
        teks += f'Key/IV Upload Time: {setup_ms:.3f} ms\n'
    teks += f'Data Processing Time: {waktu_ms:.3f} ms\n'
    teks += f'Total Execution Time: {key_ms + setup_ms + waktu_ms:.3f} ms\n\n'
    if not cycles:
        teks += 'Clock Cycles: N/A (software)\nLatency: N/A\nThroughput (est.): N/A'
    else:
        total = sum(cycles)
        latency = total / clock_hz
        if len(cycles) == 1:
            teks += f'Clock Cycles: {total}\n'
        else:
            teks += f'Clock Cycles per Block: {cycles}\nTotal Clock Cycles: {total}\n'
        teks += f'Latency: {latency * 1e6:.3f} us\n'
        if total > 0:
            teks += f'Throughput (est.): {bits / latency / 1e6:.2f} Mbps'
        else:
            teks += 'Throughput (est.): N/A (zero cycles)'
    return teks
