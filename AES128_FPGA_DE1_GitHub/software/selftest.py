"""Uji Python dan transport mock; bukan hasil FPGA/ModelSim."""
from unittest.mock import patch
from aes_reference import selftest as reference_selftest, key_expansion, aes_encrypt_block, cfb128
from data_converter import to_bytes, to_blocks, to_hex, input_info
from ascii_hex_converter import ascii_to_hex, hex_to_ascii
from serial_handler import make_request, parse_reply, checksum, PING_ID, MASTER_KEY, IV, ping, load_round_keys
from app_controller import run, performance_text

P = bytes.fromhex('6BC1BEE22E409F96E93D7E117393172A AE2D8A571E03AC9C9EB76FAC45AF8E51 30C81C46A35CE411E5FBC1191A0A52EF F69F2445DF4F9B17AD2B417BE66C3710')
E = bytes.fromhex('3AD77BB40D7A3660A89ECAF32466EF97 F5D3D58503B9699DE785895A96FDBAAF 43B1CD7F598ECE23881B00E3ED030688 7B0C785E27E8AD3F8223207104725DD4')
C = bytes.fromhex('3B3FD92EB72DAD20333449F8E83CFB4A C8A64537A0B3A93FCDE3CDAD9F1CE58B 26751F67A3CBB140B1808CF187A4F4DF C04B05357C5D1C0EEAC4C66F9FF7F2E6')
KEY2 = bytes(range(16))
IV2 = bytes(range(15, -1, -1))
P2 = bytes.fromhex('00112233445566778899AABBCCDDEEFF')
E2 = bytes.fromhex('69C4E0D86A7B0430D8CDB78070B4C55A')
C2 = bytes.fromhex('20B8DBA1F0193D9F8C865667A0737795')
NIST_KEYS = [bytes.fromhex(t) for t in '''2B7E151628AED2A6ABF7158809CF4F3C
A0FAFE1788542CB123A339392A6C7605
F2C295F27A96B9435935807A7359F67F
3D80477D4716FE3E1E237E446D7A883B
EF44A541A8525B7FB671253BDB0BAD00
D4D1C6F87C839D87CAF2B8BC11F915BC
6D88A37A110B3EFDDBF98641CA0093FD
4E54F70E5F5FC9F384A64FB24EA6DC4F
EAD27321B58DBAD2312BF5607F8D292F
AC7766F319FADC2128D12941575C006E
D014F9A8C9EE2589E13F0CC8B6630CA6'''.split()]


class MockSerial:
    # Model sederhana perilaku protokol; tidak menjalankan VHDL.
    def __init__(self, ping_id=PING_ID, bad_key_ack=False):
        self.response = bytearray()
        self.requests = []
        self.keys = []
        self.iv = None
        self.feedback = None
        self.session_cmd = None
        self.ping_id = ping_id
        self.bad_key_ack = bad_key_ack
        self.closed = False

    def write(self, frame):
        assert len(frame) == 20 and frame[0] == 0xA5 and checksum(frame) == 0
        cmd, flags, data = frame[1], frame[2], frame[3:19]
        self.requests.append((cmd, flags, data))
        status, result, cycles = 0, bytes(16), 0
        if cmd == 5:
            result = self.ping_id
        elif cmd == 6:
            if self.feedback is not None or (flags != 0 and flags != len(self.keys)):
                status = 2
            elif flags > 10:
                status = 1
            else:
                if flags == 0:
                    self.keys = []
                    self.iv = None
                self.keys.append(data)
                result = bytes(16) if self.bad_key_ack else data
        elif cmd == 7:
            if self.feedback is not None:
                status = 2
            elif len(self.keys) != 11:
                status = 4
            else:
                self.iv = data
                result = data
        elif cmd == 2:
            assert flags == 0
            if len(self.keys) != 11:
                status = 4
            else:
                assert self.feedback is None
                result = aes_encrypt_block(data, self.keys)
                cycles = 10
        elif cmd in (3, 4):
            assert len(self.keys) == 11
            if flags & 1:
                assert self.iv is not None and self.feedback is None
                self.feedback, self.iv = self.iv, None
                self.session_cmd = cmd
                cycles = 12
            else:
                assert self.feedback is not None and self.session_cmd == cmd
                cycles = 10
            stream = aes_encrypt_block(self.feedback, self.keys)
            result = bytes(a ^ b for a, b in zip(data, stream))
            self.feedback = result if cmd == 3 else data
            if flags & 2:
                self.feedback = None
        else:
            status = 3
        body = bytes([0x5A, status]) + result + cycles.to_bytes(4, 'big')
        self.response.extend(body + bytes([checksum(body)]))
        return len(frame)

    def flush(self):
        pass

    def close(self):
        self.closed = True

    def read(self, n):
        count = min(n, 3)
        data = self.response[:count]
        del self.response[:count]
        return bytes(data)


def reject(function, *args):
    try:
        function(*args)
    except (ValueError, OSError):
        return
    raise AssertionError('Input tidak valid diterima')


def main():
    reference_selftest()
    assert key_expansion(MASTER_KEY) == NIST_KEYS
    assert aes_encrypt_block(P2, key_expansion(KEY2)) == E2
    assert cfb128(P, NIST_KEYS, IV, False) == C
    assert cfb128(C, NIST_KEYS, IV, True) == P
    assert cfb128(P2, key_expansion(KEY2), IV2, False) == C2
    print('PASS: 11 RK NIST, 4 blok CFB dua arah, key/IV alternatif')
    assert to_bytes(P[:16].hex()) == P[:16]
    assert to_blocks(P.hex()) == P
    assert to_blocks(' '.join(to_hex(P)[i:i+32] for i in range(0,128,32))) == P
    assert 'Valid input' in input_info(P[:16].hex())
    for t in ('', '00', 'A'*31, 'A'*33, 'G'*32):
        reject(to_bytes,t)
        reject(to_blocks,t)
    reject(to_bytes, P.hex())
    assert hex_to_ascii(ascii_to_hex('SISTEM DIGITAL01')) == 'SISTEM DIGITAL01'
    print('PASS: input HEX/key/IV per blok, pesan multiblock, converter ASCII')
    assert checksum(make_request(6,0,MASTER_KEY)) == 0
    reject(parse_reply, bytes(23))
    reject(run,'ecb-decrypt',b'')
    reject(run,'ecb-decrypt',E[:17])
    reject(run,'ecb-decrypt',E[:16],'',b'bad')
    with patch('app_controller.open_port', side_effect=AssertionError('software should not use FPGA')):
        assert run('ecb-decrypt',E)[0] == P
        assert run('ecb-decrypt',E2,master_key=KEY2)[0] == P2
    print('PASS: ECB decrypt multi-block dan master key baru tanpa FPGA')
    fake = MockSerial()
    with patch('app_controller.open_port',return_value=fake), patch('serial_handler.sleep'):
        for op,data,expected,key,iv,counts in [
            ('ecb-encrypt',P,E,MASTER_KEY,IV,[10]*4),
            ('cfb-encrypt',P,C,MASTER_KEY,IV,[12,10,10,10]),
            ('cfb-decrypt',C,P,MASTER_KEY,IV,[12,10,10,10]),
            ('cfb-encrypt',P[32:48],bytes.fromhex('60367B8A3A31D6A73FF2F6F081A5BE8F'),MASTER_KEY,IV,[12]),
            ('ecb-encrypt',P2,E2,KEY2,IV2,[10]),
            ('cfb-encrypt',P2,C2,KEY2,IV2,[12]),
            ('cfb-decrypt',C2,P2,KEY2,IV2,[12]),
        ]:
            fake.requests.clear()
            result = run(op,data,'COM5',key,iv)
            assert result[0] == expected and result[2] == counts
            assert fake.requests[0][0] == 5
            assert fake.requests[1:12] == [(6,i,rk) for i,rk in enumerate(key_expansion(key))]
            remaining = fake.requests[12:]
            if op.startswith('cfb'):
                assert remaining[0] == (7,0,iv)
                expected_flags = [3] if len(data)==16 else [1]+[0]*(len(data)//16-2)+[2]
                assert [f for _,f,_ in remaining[1:]] == expected_flags
            else:
                assert [f for _,f,_ in remaining] == [0]*(len(data)//16)
            assert f'Total Bits: {len(data)*8}' in performance_text(result)
            if counts == [12,10,10,10]:
                assert 'Total Clock Cycles: 42' in performance_text(result)
                assert '329.14 Mbps' in performance_text(result)
            assert fake.closed
        old = MockSerial(ping_id=b'AES128-DE1-v1\x00\x00\x00')
        reject(ping,old)
        bad = MockSerial(bad_key_ack=True)
        reject(load_round_keys,bad,NIST_KEYS)
        assert len(bad.requests) == 1
    print('PASS: mock UART upload RK0–RK10, IV, flags, v1 rejection, echo error, counts')
    print('ALL PYTHON TESTS PASS (mock, not physical FPGA)')


if __name__ == '__main__':
    main()
