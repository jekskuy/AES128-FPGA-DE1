"""Menu AES-128 DE1: key/IV dinamis dan HEX multiblock."""
import argparse
from app_controller import run, OPERATIONS, CLOCK_HZ, performance_text
from data_converter import to_bytes, to_blocks, to_hex, input_info
from serial_handler import open_port, ping, MASTER_KEY, IV


def read_port(port_lama):
    while True:
        port = input(f'COM port [{port_lama or "contoh COM5"}]: ').strip() or port_lama
        if port:
            return port
        print('COM port belum dipilih.')


def read_block(label, default=None):
    while True:
        prompt = f'{label} HEX (32 karakter)'
        if default is not None:
            prompt += f' [{to_hex(default)}]'
        teks = input(prompt + ': ')
        if default is not None and not teks.strip():
            teks = to_hex(default)
        print(input_info(teks))
        try:
            return to_bytes(teks)
        except ValueError as error:
            print('Error:', error)


def read_data(operation):
    label = 'Plaintext' if operation.endswith('encrypt') else 'Ciphertext'
    while True:
        try:
            jumlah = int(input('Jumlah blok [1]: ').strip() or '1')
            if jumlah < 1:
                raise ValueError()
            break
        except ValueError:
            print('Jumlah blok harus bilangan bulat positif.')
    return b''.join(read_block(f'{label} blok {i+1}') for i in range(jumlah))


def execute(operation, data, port, master_key, iv):
    result = run(operation, data, port, master_key, iv)
    hasil = result[0]
    print('\nResult')
    if operation == 'ecb-decrypt':
        print('FPGA Connection: Not required (software)')
    else:
        print('FPGA Connection: Connected')
    label = 'Ciphertext' if operation.endswith('encrypt') else 'Plaintext'
    for i in range(0, len(hasil), 16):
        blok = f' Block {i//16+1}' if len(hasil) > 16 else ''
        print(f'{label}{blok} (HEX): {to_hex(hasil[i:i+16])}')
    print('\nPerformance')
    print(performance_text(result))


def test_connection(port):
    koneksi = open_port(port)
    try:
        ping(koneksi)
    finally:
        koneksi.close()
    print('FPGA Connection Status: Connected (firmware v2 ping received)')


def interactive(port=''):
    while True:
        print('\nAES-128 FPGA DE1 | HEX')
        print('COM Port:', port or 'Belum dipilih')
        print('1. ECB\n2. CFB\n3. Test FPGA Connection\n4. Change COM Port\n0. Exit')
        mode = input('Pilih mode: ').strip()
        if mode == '0':
            break
        if mode == '4':
            port = read_port(port)
            continue
        try:
            if mode == '3':
                if not port:
                    port = read_port('')
                test_connection(port)
                continue
            if mode not in ('1', '2'):
                print('Pilihan tidak valid.')
                continue
            print('\n1. Encryption\n2. Decryption\n0. Kembali')
            aksi = input('Pilih operasi: ').strip()
            if aksi == '0':
                continue
            if aksi not in ('1', '2'):
                print('Pilihan tidak valid.')
                continue
            operation = ('ecb' if mode == '1' else 'cfb') + ('-encrypt' if aksi == '1' else '-decrypt')
            key = read_block('Master Key', MASTER_KEY)
            iv = read_block('IV', IV) if mode == '2' else IV
            data = read_data(operation)
            if operation != 'ecb-decrypt' and not port:
                port = read_port('')
            execute(operation, data, port, key, iv)
        except (ValueError, OSError, ImportError) as error:
            print('Error:', error)
            print('Jika transaksi UART terputus, periksa koneksi dan reset KEY0. Tidak ada retry otomatis.')


def main():
    parser = argparse.ArgumentParser(description='AES-128 FPGA DE1 runtime keys')
    parser.add_argument('--port', default='')
    parser.add_argument('--mode', choices=OPERATIONS)
    parser.add_argument('--data', help='HEX kelipatan 32 digit')
    parser.add_argument('--key', help='Master key HEX 32 digit')
    parser.add_argument('--iv', help='IV HEX 32 digit')
    parser.add_argument('--clock-hz', type=int, default=CLOCK_HZ, help='Harus sesuai target 27 MHz')
    parser.add_argument('--ping', action='store_true')
    args = parser.parse_args()
    try:
        if args.clock_hz != CLOCK_HZ:
            raise ValueError('Project ini menggunakan target clock 27 MHz.')
        port = args.port
        if args.ping:
            test_connection(port or read_port(''))
        elif args.mode:
            key = to_bytes(args.key) if args.key is not None else read_block('Master Key', MASTER_KEY)
            iv = (to_bytes(args.iv) if args.iv is not None else read_block('IV', IV)) if args.mode.startswith('cfb') else IV
            data = to_blocks(args.data) if args.data is not None else read_data(args.mode)
            if args.mode != 'ecb-decrypt' and not port:
                port = read_port('')
            execute(args.mode, data, port, key, iv)
        elif args.data is not None or args.key is not None or args.iv is not None:
            parser.error('--data/--key/--iv membutuhkan --mode.')
        else:
            interactive(port)
    except (ValueError, OSError, ImportError) as error:
        parser.exit(1, 'Error: ' + str(error) + '\n')
    except (EOFError, KeyboardInterrupt):
        print('\nProgram selesai.')


if __name__ == '__main__':
    main()
