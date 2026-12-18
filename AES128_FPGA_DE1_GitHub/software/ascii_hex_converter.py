"""Konversi ASCII dan HEX tanpa FPGA."""
from string import hexdigits


def ascii_to_hex(text):
    return text.encode('ascii').hex().upper()


def hex_to_ascii(text):
    clean = "".join(text.split())
    for karakter in clean:
        if karakter not in hexdigits:
            raise ValueError("HEX hanya boleh berisi 0-9 atau A-F.")
    if len(clean) % 2 != 0:
        raise ValueError('HEX harus berisi pasangan karakter 0-9 atau A-F.')
    return bytes.fromhex(clean).decode('ascii')


def main():
    while True:
        print('\nASCII / HEX Converter')
        print('1. ASCII to HEX')
        print('2. HEX to ASCII')
        print('0. Exit')
        pilihan = input('Pilih konversi: ').strip()
        if pilihan == '0':
            print('Program selesai.')
            break
        try:
            if pilihan == '1':
                teks = input('Input ASCII: ')
                hasil = ascii_to_hex(teks)
                jumlah = len(teks)
                print('Output HEX:', hasil)
            elif pilihan == '2':
                teks = input('Input HEX: ')
                hasil = hex_to_ascii(teks)
                jumlah = len(hasil)
                # Karakter kontrol ditampilkan sebagai escape, bukan dieksekusi terminal.
                aman = True
                for karakter in hasil:
                    if ord(karakter) < 32 or ord(karakter) > 126:
                        aman = False
                if aman:
                    print('Output ASCII:', hasil)
                else:
                    print('Output ASCII:', repr(hasil))
            else:
                print('Pilihan tidak valid.')
                continue

            print('ASCII characters:', jumlah)
            print('HEX characters:', jumlah * 2)
            print('Bytes:', jumlah, '| Bits:', jumlah * 8)
            if jumlah == 16:
                print('AES-128 length: Valid (128 bit)')
            else:
                print('AES-128 length: Not 128 bit')
        except ValueError:
            print('Error: Gunakan ASCII 7-bit atau HEX valid yang mewakili ASCII.')


if __name__ == '__main__':
    try:
        main()
    except (EOFError, KeyboardInterrupt):
        print('\nProgram selesai.')
