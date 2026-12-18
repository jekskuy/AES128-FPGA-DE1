# AES-128 FPGA DE1 — Cara Penggunaan

## Persiapan

- **Board:** Altera DE1 (Cyclone II EP2C20F484C7).
- **FPGA:** Quartus II 13.0.1 SP1, ModelSim-Altera 10.1d.
- **PC:** Python 3.13, adaptor USB-to-RS232 untuk komunikasi serial, dan USB-Blaster untuk pemrograman JTAG.
- **Komunikasi:** UART 115200 bps, 8N1; clock FPGA 27 MHz.

## 1. Instal dan uji program Python

Buka terminal di direktori `software/` dan jalankan:

```powershell
py -3.13 -m pip install -r requirements.txt
py -3.13 selftest.py
```

Pastikan muncul `ALL PYTHON TESTS PASS`. Tes ini berjalan di komputer (termasuk mock UART), bukan pada FPGA.

## 2. Simulasi VHDL (ModelSim)

Buka ModelSim, lalu di jendela **Transcript** jalankan (ganti lokasi sesuai folder proyek):

```tcl
cd {C:/lokasi/AES128_FPGA_DE1_GitHub/testbench}
do run_all.do
```

Periksa pesan **PASS** untuk keenam testbench tanpa `assertion failure`. Untuk membuka waveform secara terpisah, jalankan `do wave_aes.do`, `do wave_modes.do`, atau `do wave_keys.do` dari folder `testbench/`.

## 3. Program FPGA (Quartus)

1. Buka `quartus/AES128_DE1.qpf` di Quartus II 13.0.1 SP1.
2. Gunakan **Processing → Start Compilation** jika ingin membangun ulang firmware. File hasilnya berada di `quartus/output_files/AES128_DE1.sof`.
3. Hubungkan USB-Blaster, nyalakan DE1, pilih konfigurasi **RUN**, dan buka **Tools → Programmer** dalam mode **JTAG**.
4. Pilih `quartus/output_files/AES128_DE1.sof`, centang **Program/Configure**, lalu klik **Start** hingga 100% (Successful).

File `.sof` hasil kompilasi telah disertakan agar bisa langsung diprogram ke board. Untuk perubahan VHDL, wajib kompilasi ulang sebelum diprogram.

## 4. Jalankan AES melalui PC

Hubungkan adaptor **USB-to-RS232** antara PC dan konektor serial DE1 (berbeda dari kabel USB-Blaster). Cek nomor port di Device Manager (misalnya `COM3`). Lalu di folder `software/` jalankan:

```powershell
py -3.13 main_cli.py
```

Pilih atau ubah **COM Port**, lalu **Test FPGA Connection**. Jika terhubung, jalankan operasi dari menu:

- **ECB Encryption:** di FPGA.
- **ECB Decryption:** di Python, tanpa koneksi FPGA.
- **CFB-128 Encryption / Decryption:** di FPGA.

Masukkan **master key**, **IV** untuk CFB, serta data dalam format heksadesimal (masing-masing 32 karakter HEX / 16 byte per blok). Data multiblok dimasukkan satu blok per langkah. Tombol **Enter** pada pilihan key/IV menggunakan contoh bawaan NIST. Proses key expansion (RK0–RK10) dan pengiriman key/IV dilakukan otomatis oleh Python.

Untuk konversi teks ASCII dan HEX, gunakan:

```powershell
py -3.13 ascii_hex_converter.py
```

Jika komunikasi UART terputus saat transaksi, periksa kabel/port dan reset board menggunakan **KEY0** sebelum mengulang. Reset menghapus key dan IV; program akan mengunggah ulang saat operasi berikutnya.
