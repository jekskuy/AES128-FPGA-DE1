#!/usr/bin/env python3
"""
Program pendukung AES-128 
Fungsi utama:
  1. Key Expansion: master key 128-bit -> RK0 sampai RK10.
  2. Ekspor round key ke HEX dan package khusus simulasi.
  3. ECB Decryption di laptop menggunakan round key yang sama.
  4. CFB-128 software sebagai pembanding hasil FPGA, BUKAN implementasi FPGA.

Acuan: NIST FIPS 197 (AES) dan NIST SP 800-38A (ECB/CFB).
Tidak menggunakan library kriptografi eksternal; untuk demonstrasi akademik.
Data uji berupa blok AES 16-byte penuh, tanpa padding.
"""

import argparse
from pathlib import Path


# 1. KONSTANTA AES: S-BOX DAN ROUND CONSTANT (RCON)
# S-Box AES: tabel substitusi 256 byte menurut NIST FIPS 197.
# Contoh: SBOX[0x00] = 0x63.
SBOX = tuple(bytes.fromhex("""
63 7c 77 7b f2 6b 6f c5 30 01 67 2b fe d7 ab 76
ca 82 c9 7d fa 59 47 f0 ad d4 a2 af 9c a4 72 c0
b7 fd 93 26 36 3f f7 cc 34 a5 e5 f1 71 d8 31 15
04 c7 23 c3 18 96 05 9a 07 12 80 e2 eb 27 b2 75
09 83 2c 1a 1b 6e 5a a0 52 3b d6 b3 29 e3 2f 84
53 d1 00 ed 20 fc b1 5b 6a cb be 39 4a 4c 58 cf
d0 ef aa fb 43 4d 33 85 45 f9 02 7f 50 3c 9f a8
51 a3 40 8f 92 9d 38 f5 bc b6 da 21 10 ff f3 d2
cd 0c 13 ec 5f 97 44 17 c4 a7 7e 3d 64 5d 19 73
60 81 4f dc 22 2a 90 88 46 ee b8 14 de 5e 0b db
e0 32 3a 0a 49 06 24 5c c2 d3 ac 62 91 95 e4 79
e7 c8 37 6d 8d d5 4e a9 6c 56 f4 ea 65 7a ae 08
ba 78 25 2e 1c a6 b4 c6 e8 dd 74 1f 4b bd 8b 8a
70 3e b5 66 48 03 f6 0e 61 35 57 b9 86 c1 1d 9e
e1 f8 98 11 69 d9 8e 94 9b 1e 87 e9 ce 55 28 df
8c a1 89 0d bf e6 42 68 41 99 2d 0f b0 54 bb 16
"""))

# INV_SBOX diperlukan oleh AES Inverse Cipher (ECB Decrypt).
INV_SBOX = []
for i in range(256):
    INV_SBOX.append(SBOX.index(i))

# Rcon untuk 10 kali pembentukan round key AES-128.
# RCON[0] dipakai ketika membentuk w4 (RK1).
RCON = (0x01, 0x02, 0x04, 0x08, 0x10,
        0x20, 0x40, 0x80, 0x1B, 0x36)


# 2. KEY EXPANSION AES-128: BAGIAN UTAMA PROGRAM
def key_expansion(master_key):
    """Menghasilkan 11 round key (RK0--RK10), masing-masing 16 byte."""
    if len(master_key) != 16:
        raise ValueError("Master key AES-128 harus 16 byte (32 digit HEX)")

    # Nk=4: master key dibagi menjadi empat word berukuran 4 byte.
    # Empat word pertama ini membentuk RK0.
    words = []
    for i in range(4):
        words.append(list(master_key[4 * i : 4 * i + 4]))

    # AES-128 memerlukan total 44 word (w0 hingga w43).
    for i in range(4, 44):
        temp = words[i - 1].copy()

        # Setiap indeks kelipatan 4: RotWord -> SubWord -> XOR Rcon.
        if i % 4 == 0:
            temp = temp[1:] + temp[:1]       # RotWord: rotasi 1 byte ke kiri
            for j in range(4):
                temp[j] = SBOX[temp[j]]  # SubWord
            temp[0] ^= RCON[i // 4 - 1]     # Rcon: XOR pada byte pertama

        # w[i] = w[i-4] XOR temp; dilakukan per byte.
        word_baru = []
        for j in range(4):
            word_baru.append(words[i - 4][j] ^ temp[j])
        words.append(word_baru)

    # Tiap empat word digabung menjadi satu round key berukuran 128-bit.
    round_keys = []
    for i in range(0, 44, 4):
        key = []
        for j in range(i, i + 4):
            key.extend(words[j])
        round_keys.append(bytes(key))
    return round_keys


def export_keys(round_keys, outdir):
    """Menyimpan RK0--RK10 agar bisa dipakai dalam simulasi VHDL."""
    if len(round_keys) != 11:
        raise ValueError("Dibutuhkan 11 round key, masing-masing 16 byte")
    for key in round_keys:
        if len(key) != 16:
            raise ValueError("Dibutuhkan 11 round key, masing-masing 16 byte")

    outdir.mkdir(parents=True, exist_ok=True)

    # Format HEX: satu round key 128-bit per baris, urut RK0--RK10.
    isi_hex = ""
    for key in round_keys:
        isi_hex += key.hex().upper() + "\n"
    (outdir / "round_keys.hex").write_text(isi_hex, encoding="utf-8")

    # Package VHDL berupa konstanta khusus referensi simulasi, bukan RTL runtime.
    # Jika key harus berubah saat FPGA berjalan, perlu interface pemuatan data.
    baris_key = []
    for i in range(11):
        key = round_keys[i]
        baris_key.append(f'        {i} => x"{key.hex().upper()}"')
    isi_array = ",\n".join(baris_key)
    isi_vhdl = (
        "library ieee;\n"
        "use ieee.std_logic_1164.all;\n"
        "use work.aes_round_keys_pkg.all;\n\n"
        "package tb_exported_keys_pkg is\n"
        "    constant ROUND_KEYS : round_key_array_t := (\n"
        f"{isi_array}\n"
        "    );\n"
        "end package;\n"
    )
    (outdir / "tb_exported_keys_pkg.vhd").write_text(isi_vhdl, encoding="utf-8")


# 3. FUNGSI BANTU AES UNTUK PENGUJIAN SOFTWARE
# Bagian ini TIDAK menggantikan AES Encryption Core di FPGA.
def add_round_key(state, round_key):
    """XOR state 128-bit dengan satu round key."""
    for i in range(16):
        state[i] ^= round_key[i]


def shift_rows(state, inverse = False):
    """Geser byte pada baris AES; mode inverse untuk dekripsi ECB."""
    # State disimpan column-major: posisi = 4*kolom + baris.
    for baris in range(1, 4):
        awal = []
        for kolom in range(4):
            awal.append(state[4 * kolom + baris])
        for kolom in range(4):
            if inverse:
                asal = (kolom - baris) % 4
            else:
                asal = (kolom + baris) % 4
            state[4 * kolom + baris] = awal[asal]


def gf_mul(a, b):
    """Perkalian byte pada GF(2^8), diperlukan oleh MixColumns."""
    hasil = 0
    while b:
        if b & 1:
            hasil ^= a
        if a & 0x80:
            a = ((a << 1) ^ 0x11B) & 0xFF
        else:
            a = (a << 1) & 0xFF
        b >>= 1
    return hasil


def mix_columns(state, inverse = False):
    """MixColumns AES; matriks inverse dipakai pada ECB Decrypt."""
    if inverse:
        matriks = ((14, 11, 13, 9), (9, 14, 11, 13),
                   (13, 9, 14, 11), (11, 13, 9, 14))
    else:
        matriks = ((2, 3, 1, 1), (1, 2, 3, 1),
                   (1, 1, 2, 3), (3, 1, 1, 2))
    for kolom in range(4):
        awal = state[4 * kolom : 4 * kolom + 4]
        for baris in range(4):
            hasil = 0
            for j in range(4):
                hasil = hasil ^ gf_mul(matriks[baris][j], awal[j])
            state[4 * kolom + baris] = hasil


def sub_bytes(state, inverse=False):
    # Substitusi setiap byte dengan S-Box atau inverse S-Box.
    for i in range(16):
        if inverse:
            state[i] = INV_SBOX[state[i]]
        else:
            state[i] = SBOX[state[i]]


def aes_encrypt_block(block, round_keys):
    """AES Encrypt satu blok; hanya untuk acuan uji software CFB/ECB."""
    if len(block) != 16:
        raise ValueError("Blok AES harus berukuran 16 byte")
    state = list(block)
    add_round_key(state, round_keys[0])  # Initial AddRoundKey RK0

    for rnd in range(1, 10):
        sub_bytes(state)
        shift_rows(state)
        mix_columns(state)
        add_round_key(state, round_keys[rnd])

    # Round ke-10 tidak memakai MixColumns.
    sub_bytes(state)
    shift_rows(state)
    add_round_key(state, round_keys[10])
    return bytes(state)


def aes_decrypt_block(block, round_keys):
    """AES Inverse Cipher satu blok untuk ECB Decrypt pada laptop."""
    if len(block) != 16:
        raise ValueError("Blok AES harus berukuran 16 byte")
    state = list(block)

    # Dekripsi dimulai dengan RK10, lalu RK9 ... RK1, dan diakhiri RK0.
    add_round_key(state, round_keys[10])
    for rnd in range(9, 0, -1):
        shift_rows(state, inverse=True)
        sub_bytes(state, inverse=True)
        add_round_key(state, round_keys[rnd])
        mix_columns(state, inverse=True)

    # Tahap akhir inverse AES tidak memakai InvMixColumns.
    shift_rows(state, inverse=True)
    sub_bytes(state, inverse=True)
    add_round_key(state, round_keys[0])
    return bytes(state)


def ecb_decrypt(ciphertext, round_keys):
    """Mendekripsi satu atau lebih blok ECB tanpa padding."""
    if not ciphertext or len(ciphertext) % 16:
        raise ValueError("Ciphertext ECB harus kelipatan 16 byte (tanpa padding)")
    hasil = bytearray()
    for i in range(0, len(ciphertext), 16):
        blok = ciphertext[i : i + 16]
        hasil.extend(aes_decrypt_block(blok, round_keys))
    return bytes(hasil)


def cfb128(data, round_keys, iv,
           decrypt):
    """Referensi CFB-128 di software untuk membandingkan output FPGA."""
    if len(iv) != 16 or not data or len(data) % 16:
        raise ValueError("CFB-128 demo memerlukan IV dan blok data 16 byte")

    feedback = iv  # Blok pertama menggunakan IV.
    hasil = bytearray()
    for i in range(0, len(data), 16):
        blok = data[i : i + 16]

        # CFB Encrypt DAN CFB Decrypt sama-sama memakai AES Encrypt.
        keystream = aes_encrypt_block(feedback, round_keys)
        output = []
        for j in range(16):
            output.append(blok[j] ^ keystream[j])
        output = bytes(output)
        hasil.extend(output)

        # Feedback selalu ciphertext: input saat decrypt, output saat encrypt.
        if decrypt:
            feedback = blok
        else:
            feedback = output
    return bytes(hasil)


# 4. PENGUJIAN DAN ANTARMUKA TERMINAL
def parse_hex(teks, nama):
    """Konversi teks heksadesimal dari terminal menjadi data byte."""
    try:
        return bytes.fromhex(teks.strip())
    except ValueError as err:
        raise ValueError(f"{nama} harus berupa HEX yang valid: {err}") from err


def selftest():
    """Verifikasi terhadap test vector resmi NIST."""
    key = bytes.fromhex("2b7e151628aed2a6abf7158809cf4f3c")
    p1 = bytes.fromhex("6bc1bee22e409f96e93d7e117393172a")
    c1 = bytes.fromhex("3ad77bb40d7a3660a89ecaf32466ef97")
    iv = bytes.fromhex("000102030405060708090a0b0c0d0e0f")
    p2 = bytes.fromhex("ae2d8a571e03ac9c9eb76fac45af8e51")
    cfb12 = bytes.fromhex(
        "3b3fd92eb72dad20333449f8e83cfb4a"
        "c8a64537a0b3a93fcde3cdad9f1ce58b"
    )

    rks = key_expansion(key)
    assert len(rks) == 11 and rks[0] == key
    assert rks[1].hex() == "a0fafe1788542cb123a339392a6c7605"
    assert rks[10].hex() == "d014f9a8c9ee2589e13f0cc8b6630ca6"
    assert aes_encrypt_block(p1, rks) == c1
    assert aes_decrypt_block(c1, rks) == p1
    assert cfb128(p1 + p2, rks, iv, decrypt=False) == cfb12
    assert cfb128(cfb12, rks, iv, decrypt=True) == p1 + p2
    print("PASS: Key Expansion, ECB, dan referensi CFB-128 cocok dengan NIST")


def main():
    parser = argparse.ArgumentParser(
        description="Key Expansion AES-128, ECB Decrypt laptop, dan acuan CFB-128"
    )
    parser.add_argument("operation", choices=[
        "expand", "ecb-decrypt", "cfb-encrypt-ref", "cfb-decrypt-ref", "selftest"
    ])
    parser.add_argument(
        "--key", default="2b7e151628aed2a6abf7158809cf4f3c",
        help="Master key 128-bit, 32 digit HEX"
    )
    parser.add_argument("--data", help="Plaintext/ciphertext sebagai HEX")
    parser.add_argument(
        "--iv", default="000102030405060708090a0b0c0d0e0f",
        help="IV untuk CFB-128, 32 digit HEX"
    )
    parser.add_argument(
        "--expected", help="Opsional: plaintext acuan untuk perbandingan ECB"
    )
    parser.add_argument("--outdir", default=".", help="Folder output file key")
    args = parser.parse_args()

    # selftest tidak memerlukan parameter input pengguna.
    if args.operation == "selftest":
        selftest()
        return

    try:
        key = parse_hex(args.key, "Master key")
        round_keys = key_expansion(key)  # Dipakai ulang untuk semua mode.

        if args.operation == "expand":
            export_keys(round_keys, Path(args.outdir))
            for i, rk in enumerate(round_keys):
                print(f"RK{i:02d} = {rk.hex().upper()}")
            print("Tersimpan: round_keys.hex dan tb_exported_keys_pkg.vhd")
            return

        if args.data is None:
            parser.error("--data wajib diisi untuk operasi ini")
        data = parse_hex(args.data, "Data")

        if args.operation == "ecb-decrypt":
            output = ecb_decrypt(data, round_keys)
            print("ECB DECRYPT RESULT:", output.hex().upper())
            if args.expected is not None:
                acuan = parse_hex(args.expected, "Expected")
                if output == acuan:
                    print("VERIFICATION: PASS")
                else:
                    print("VERIFICATION: FAIL")
        else:
            iv = parse_hex(args.iv, "IV")
            decrypt = args.operation == "cfb-decrypt-ref"
            output = cfb128(data, round_keys, iv, decrypt=decrypt)
            if decrypt:
                keterangan = "DECRYPT"
            else:
                keterangan = "ENCRYPT"
            print(f"CFB-128 {keterangan} SOFTWARE REFERENCE:", output.hex().upper())

    except ValueError as err:
        parser.error(str(err))


if __name__ == "__main__":
    main()
