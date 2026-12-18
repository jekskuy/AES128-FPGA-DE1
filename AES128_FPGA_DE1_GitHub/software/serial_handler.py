"""Komunikasi UART antara Python dan FPGA DE1."""
from time import monotonic, sleep

BAUD = 115200
# Contoh NIST untuk default input pengguna, bukan konstanta FPGA.
MASTER_KEY = bytes.fromhex('2B7E151628AED2A6ABF7158809CF4F3C')
IV = bytes.fromhex('000102030405060708090A0B0C0D0E0F')
PING_ID = b'AES128-DE1-v2\x00\x00\x00'
TIMEOUT = 2.0


def checksum(data):
    # XOR semua byte untuk memeriksa kesalahan paket.
    hasil = 0
    for byte in data:
        hasil = hasil ^ byte
    return hasil


def make_request(cmd, flags, data):
    # Request: A5 | command | flags | 16 byte data | checksum.
    if len(data) != 16:
        raise ValueError('Paket harus 16 byte')
    paket = bytes([0xA5, cmd, flags]) + data
    return paket + bytes([checksum(paket)])


def parse_reply(frame):
    # Response: 5A | status | 16 byte data | 4 byte cycles | checksum.
    if len(frame) != 23 or frame[0] != 0x5A:
        raise OSError('Header/panjang respons salah')
    if checksum(frame) != 0:
        raise OSError('Checksum respons salah; jangan ulangi blok CFB secara otomatis')

    status = frame[1]
    if status == 1:
        raise OSError('Checksum atau flags tidak valid')
    elif status == 2:
        raise OSError('Urutan key atau sesi CFB tidak sesuai; reset KEY0 jika sesi terputus')
    elif status == 3:
        raise OSError('Command tidak didukung')
    elif status == 4:
        raise OSError('Round key atau IV belum siap')
    elif status != 0:
        raise OSError(f'Status FPGA {status:02X}')

    data = frame[2:18]
    cycles = int.from_bytes(frame[18:22], 'big')
    return data, cycles


def open_port(port):
    # Import di sini supaya ECB decrypt bisa berjalan tanpa PySerial.
    import serial
    koneksi = serial.Serial(port, BAUD, bytesize=8, parity='N', stopbits=1,
                            timeout=0.2, write_timeout=TIMEOUT,
                            xonxoff=False, rtscts=False, dsrdtr=False)
    try:
        koneksi.reset_input_buffer()
        koneksi.reset_output_buffer()
    except OSError:
        koneksi.close()
        raise
    return koneksi


def read_exact(koneksi, jumlah):
    data = bytearray()
    batas_waktu = monotonic() + TIMEOUT
    while len(data) < jumlah and monotonic() < batas_waktu:
        sisa = jumlah - len(data)
        data.extend(koneksi.read(sisa))
    if len(data) != jumlah:
        raise TimeoutError('FPGA tidak merespons lengkap. Periksa COM, kabel, .sof; reset KEY0 sebelum mencoba lagi.')
    return bytes(data)


def exchange(koneksi, cmd, flags, data):
    paket = make_request(cmd, flags, data)
    if koneksi.write(paket) != len(paket):
        raise OSError('Pengiriman UART tidak lengkap')
    koneksi.flush()
    respons = read_exact(koneksi, 23)
    hasil, cycles = parse_reply(respons)
    # Pertahankan jeda 1 ms dari versi lama untuk stop bit UART.
    sleep(0.001)
    return hasil, cycles


def ping(koneksi):
    hasil, cycles = exchange(koneksi, 0x05, 0, bytes(16))
    if hasil != PING_ID:
        raise OSError('Respons bukan dari firmware AES128-DE1-v2')


def process(koneksi, operation, data):
    if operation == 'ecb-encrypt':
        cmd = 0x02
    elif operation == 'cfb-encrypt':
        cmd = 0x03
    elif operation == 'cfb-decrypt':
        cmd = 0x04
    else:
        raise ValueError('Operasi hardware atau panjang data tidak valid')
    if len(data) == 0 or len(data) % 16 != 0:
        raise ValueError('Operasi hardware atau panjang data tidak valid')

    output = bytearray()
    daftar_cycles = []
    # Satu sesi CFB untuk semua blok dalam data.
    for posisi in range(0, len(data), 16):
        flags = 0
        if cmd == 0x03 or cmd == 0x04:
            if posisi == 0:
                flags = flags | 1  # Awal sesi CFB.
            if posisi + 16 == len(data):
                flags = flags | 2  # Akhir sesi CFB.
        blok = data[posisi:posisi + 16]
        hasil, cycles = exchange(koneksi, cmd, flags, blok)
        output.extend(hasil)
        daftar_cycles.append(cycles)
    return bytes(output), daftar_cycles


def load_round_keys(koneksi, round_keys):
    if len(round_keys) != 11 or any(len(rk) != 16 for rk in round_keys):
        raise ValueError('Dibutuhkan RK0 sampai RK10 (16 byte per key).')
    for i, rk in enumerate(round_keys):
        hasil, cycles = exchange(koneksi, 0x06, i, rk)
        if hasil != rk or cycles != 0:
            raise OSError(f'ACK RK{i} tidak sesuai; ulangi dari RK0 setelah periksa koneksi.')


def load_iv(koneksi, iv):
    if len(iv) != 16:
        raise ValueError('IV harus 16 byte.')
    hasil, cycles = exchange(koneksi, 0x07, 0, iv)
    if hasil != iv or cycles != 0:
        raise OSError('ACK IV tidak sesuai.')
