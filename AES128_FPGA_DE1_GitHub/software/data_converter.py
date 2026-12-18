"""Validasi HEX per blok dan pesan multiblock, tanpa padding."""
from string import hexdigits


def clean_hex(text):
    return ''.join(text.split())


def valid_hex(text):
    return all(c in hexdigits for c in text)


def input_info(text):
    clean = clean_hex(text)
    n = len(clean)
    if not valid_hex(clean):
        status = 'Invalid HEX character'
    elif n == 32:
        status = 'Valid input'
    else:
        status = 'Requires exactly 128 bits'
    return f'{n}/32 HEX characters | {n//2}/16 bytes | {n*4}/128 bits | {status}'


def to_bytes(text):
    clean = clean_hex(text)
    if not valid_hex(clean) or len(clean) != 32:
        raise ValueError('Input harus tepat 32 digit HEX (128 bit).')
    return bytes.fromhex(clean)


def to_blocks(text):
    clean = clean_hex(text)
    if not valid_hex(clean) or not clean or len(clean) % 32 != 0:
        raise ValueError('Data harus kelipatan 32 digit HEX (tanpa padding).')
    return bytes.fromhex(clean)


def to_hex(data):
    return data.hex().upper()
