## 5.2 Lingkungan Pengujian

Pengujian dilakukan pada satu komputer yang menjalankan backend, basis data, frontend, dan peramban sekaligus. Basis data pengujian dipisahkan dari basis data pengembangan agar data asli tidak terpengaruh.

**Tabel 5.1 Lingkungan Perangkat Keras dan Perangkat Lunak Pengujian**

| Komponen | Spesifikasi |
|---|---|
| Prosesor | AMD Ryzen 7 4800H with Radeon Graphics |
| Memori (RAM) | 15,4 GB |
| Sistem operasi | Microsoft Windows 11 Home Single Language (build 26300) |
| Bahasa & framework backend | PHP 8.3.16, CodeIgniter 4.7.4 (server `php spark serve`, port 8080) |
| Basis data | MySQL 8.4.3 (Laragon), basis data uji `asrama_test` hasil `php spark migrate` dan `php spark db:seed AsramaSeeder` |
| Frontend | React 19, Vite 8, Tailwind CSS 4 (server pengembangan, port 5173) |
| Node.js / npm | v22.16.0 / 10.9.2 |
| Peramban | Google Chrome 158.0.8127.37, dikendalikan Playwright 1.65.0 untuk skenario antarmuka |
| Alat uji API | curl 8.7.1 dijalankan dari GNU Bash 5.2.26 (skrip `pengujian/jalankan-blackbox.sh` dan `.ps1`) |
| Isolasi data | Backend uji dijalankan dari salinan folder `backend` yang `.env`-nya mengarah ke `asrama_test`; berkas `backend/.env` dan basis data `absensi_asrama` tidak diubah (diverifikasi dengan `CHECKSUM TABLE` sebelum dan sesudah pengujian) |

Akun yang digunakan berasal dari seeder aplikasi (`AsramaSeeder`), ditambah beberapa akun yang dibuat melalui API saat persiapan skenario.

**Tabel 5.2 Akun Uji**

| Peran | NIM / username | Kata sandi | Keterangan |
|---|---|---|---|
| Admin | `admin` | `admin123` | Administrator asrama |
| Fasil | `2310936001` | `fasil123` | PJ Asrama Putra A (gedung penghuni uji) |
| Fasil | `2310936002` | `fasil123` | PJ Asrama Putra B (fasil yang bukan PJ gedung penghuni uji) |
| Penghuni | `2310933001` | `penghuni123` | Penghuni uji utama, Asrama Putra A kamar 101-PA |
| Penghuni | `2310933002` | `penghuni123` | Penghuni lain di gedung yang sama (101-PA) |
| Penghuni | `2310933005` | `penghuni123` | Penghuni di gedung lain (Asrama Putra B) |
| Penghuni nonaktif | `2310933008` | `penghuni123` | Akun berstatus Nonaktif dari seeder |
| Penghuni tanpa kamar | `2410930001` (Modul 1), `2590000098` (Modul 3) | `penghuni123` | Dibuat admin melalui `POST /api/penghuni` tanpa nomor kamar |
| Penghuni tambahan | `2590000001`–`2590000016`, `2600000001`–`2600000003` | `penghuni123` | Dibuat saat persiapan agar setiap skenario presensi memakai penghuni yang belum presensi |

Teknik perancangan kasus uji yang dipakai adalah *Equivalence Partitioning* (masukan valid dan tidak valid, peran berhak dan tidak berhak) dan *Boundary Value Analysis* (jam sesi, radius, ukuran berkas, kapasitas kamar, panjang teks, dan ambang pengaturan). Keluaran yang diamati adalah kode status HTTP beserta pesan JSON, perubahan data yang dapat diamati melalui API atau basis data uji, serta tampilan antarmuka untuk skenario yang memiliki tampilan. Status **Berhasil** diberikan bila kode HTTP dan makna pesan sesuai harapan; selain itu **Gagal**. Untuk penolakan yang kebutuhannya hanya menyebut "ditolak", setiap kode 4xx dengan pesan yang sesuai dianggap memenuhi, dan untuk aturan "identitas wajib dari token" penolakan maupun pengabaian nilai di body dianggap memenuhi selama data pengguna lain tidak berubah. Request dan respons mentah setiap skenario tersimpan di `pengujian/bukti/<ID>.txt`, tangkapan layar skenario antarmuka di `pengujian/bukti/<ID>.png`.

## 5.3 Skenario dan Hasil Pengujian

### 5.3.1 Modul 1 — Akun & Data Penghuni

{{MODUL1}}
### 5.3.2 Modul 2 — Gedung, Kamar, Event & Pengumuman

{{MODUL2}}
### 5.3.3 Modul 3 — Presensi Harian

Untuk menguji batas jam sesi kapan saja, jam sesi Subuh diatur sementara relatif terhadap jam server (misalnya dibuka tepat pada menit berikutnya); permintaan untuk batas tepat dikirim pada detik ke-00. Seluruh respons pengaturan sementara tercatat di `pengujian/bukti/BB-M3-persiapan.txt`. Karena jendela sementara dihitung dari jam sekarang (hingga ±90 menit) dan jam sesi tidak boleh melewati tengah malam, skrip Modul 3 dijalankan di luar rentang pukul 22.30–01.05.

{{MODUL3}}
### 5.3.4 Modul 4 — Izin, Notifikasi, Laporan & Log

{{MODUL4}}
### 5.3.5 Pengujian Alur Lintas Modul

Setiap alur diuji sebagai rangkaian langkah berurutan; setiap langkah dicatat sebagai satu skenario. Pada alur E1 dan E2 penonaktifan akun (E2 langkah 1–3) dilakukan sebelum perintah penandaan otomatis dijalankan, sehingga satu kali eksekusi perintah memeriksa kedua alur sekaligus.

{{ALUR}}
## 5.4 Rekapitulasi Hasil Pengujian

Rekapitulasi seluruh skenario per modul ditunjukkan pada Tabel 5.{{NO_REKAP}}; persentase keberhasilan dihitung dari Berhasil ÷ (Berhasil + Gagal).

{{REKAP}}
Sebagai data pelengkap, pengujian otomatis PHPUnit untuk Modul 3 (`vendor/bin/phpunit tests/feature/Modul3`, 13 berkas tes) dijalankan pada basis data tes terpisah (`absensi_asrama_test`, dibuat ulang pada setiap tes). Hasilnya 130 tes dengan 454 asersi, seluruhnya lulus (0 gagal, 0 error), dengan satu peringatan *"No code coverage driver available"* yang tidak memengaruhi hasil. Pengujian unit/fitur tersebut melengkapi pengujian black box karena memeriksa logika presensi dari sisi kode, sedangkan pengujian black box memeriksa perilaku sistem dari sisi pengguna dan kontrak API.

## 5.5 Temuan dan Rekomendasi

Temuan disusun per modul. Tingkat **Kritis** berarti celah yang dapat dimanfaatkan untuk melewati aturan presensi atau mengubah data tanpa hak; **Sedang** berarti kesalahan fungsi atau validasi yang berdampak pada data atau pengalaman pengguna; **Ringan** berarti penyimpangan kecil dari kontrak atau saran perbaikan.

Tabel temuan berikut berasal dari putaran pengujian pertama. Seluruh temuan Kritis dan Sedang telah diperbaiki, kemudian seluruh skenario dijalankan ulang dari awal (data seeder yang sama); hasil pada Subbab 5.3 dan 5.4 adalah hasil putaran ulang tersebut. Kolom **Status Perbaikan** menjelaskan tindakan yang dilakukan untuk setiap temuan. Selain temuan pada tabel, juga diperbaiki: presensi pada menit penutupan sesi (mis. sesi ditutup 06:00, presensi 06:00:30) kini diterima sampai detik ke-59, dan penambahan gedung menolak nama ganda (409) serta koordinat di luar rentang.

**Tabel 5.{{NO_TEMUAN}} Temuan Modul 1 — Akun & Data Penghuni**

| ID | Deskripsi | Tingkat | Dampak | Saran Perbaikan | Status Perbaikan |
|---|---|---|---|---|---|
| T-M1-01 (BB-M1-120, 121) | Endpoint `GET/POST /api/seed` berada di luar grup login dan dieksekusi tanpa token; pada pengujian seeder gagal dengan HTTP 500 dan pesan galat memuat lokasi berkas di server. | Kritis | Siapa pun dapat memicu seeder (berpotensi menimpa data) dan memperoleh informasi struktur server. | Hapus rute seeder dari lingkungan produksi atau pindahkan ke dalam grup login dengan pemeriksaan peran admin; gunakan `php spark db:seed` saja. | Diperbaiki — rute seeder masuk grup login, hanya admin, hanya pada lingkungan *development* (selain itu 404), pesan galat umum tanpa jalur berkas. |
| T-M1-02 (BB-M1-15, 17) | `POST /api/auth/change-password` dan `auth/profile-photo` tanpa token atau dengan token tidak sah menghasilkan HTTP 500 ("Undefined array key nim") beserta *stack trace*, bukan 401. Data tidak berubah. | Sedang | Membocorkan jalur berkas dan isi kode; perilaku tidak konsisten dengan endpoint lain. | Masukkan ketiga rute `auth/*` (selain login) ke grup filter `api-auth`, atau periksa token di awal metode; set `CI_ENVIRONMENT = production` agar *stack trace* tidak dikirim. | Diperbaiki — `auth/change-password`, `auth/profile-photo`, `auth/profile` masuk grup filter `api-auth` (401). |
| T-M1-03 (BB-M1-16) | `POST /api/auth/profile` tanpa token ditolak dengan HTTP 403, bukan 401. | Ringan | Klien tidak dapat membedakan sesi habis dari akses ditolak. | Sama dengan T-M1-02 (gunakan filter `api-auth`). | Diperbaiki — sama dengan T-M1-02. |
| T-M1-04 (BB-M1-116) | Mengetik pada kolom pencarian Data Penghuni membuat halaman kosong (galat JavaScript `Cannot read properties of null (reading 'toLowerCase')`) bila terdapat penghuni tanpa kamar. | Sedang | Admin tidak dapat mencari penghuni setelah ada penghuni yang belum ditempatkan. | Gunakan nilai cadangan string kosong untuk kolom yang boleh kosong (`(p.nomorKamar ?? '')`, `(p.namaGedung ?? '')`, `(p.asal ?? '')`) pada fungsi penyaring. | Diperbaiki — penyaring pencarian memakai nilai cadangan string kosong. |
| T-M1-05 (BB-M1-109) | Berkas teks yang diberi label `image/jpeg` diterima sebagai foto profil. | Sedang | Berkas bukan gambar tersimpan di server dan ditampilkan sebagai foto. | Validasi isi berkas (mis. `getimagesizefromstring`/`finfo`) seperti pada unggah foto presensi, bukan hanya prefiks data URL. | Diperbaiki — isi berkas divalidasi dengan `getimagesizefromstring` dan MIME harus cocok. |
| T-M1-06 (BB-M1-82) | NIM yang mengandung spasi (`"24 1093"`) diterima saat admin menambah penghuni. | Ringan | NIM tidak konsisten dan sulit dipakai untuk login. | Terapkan aturan format NIM yang sama dengan impor (huruf/angka tanpa spasi). | Diperbaiki — NIM hanya huruf/angka tanpa spasi, maksimal 20 karakter. |
| T-M1-07 (BB-M1-04, 05) | Pesan login berbeda untuk NIM tidak terdaftar (HTTP 404 "User dengan NIM tersebut tidak ditemukan") dan password salah (HTTP 401). | Ringan | Memungkinkan enumerasi NIM yang terdaftar. | Gunakan satu pesan umum ("NIM atau password salah") dengan kode yang sama. | Tidak diubah — perilaku dipertahankan sesuai kebutuhan pesan login yang informatif. |
| T-M1-08 (data seeder) | `AsramaSeeder` mengisi gedung "Asrama Putri A/B" dengan jenis *Putra*. | Ringan | Aturan kesesuaian jenis kelamin gedung dapat salah pada data awal. | Perbaiki nilai `Jenis` pada seeder. | Belum diubah — perlu keputusan tim karena data penghuni seeder bergantung pada jenis gedung. |

**Tabel 5.{{NO_TEMUAN2}} Temuan Modul 2 — Gedung, Kamar, Event & Pengumuman**

| ID | Deskripsi | Tingkat | Dampak | Saran Perbaikan | Status Perbaikan |
|---|---|---|---|---|---|
| T-M2-01 (BB-M2-08, 09) | `POST /api/gedung/update` tidak memeriksa peran: fasil dan penghuni dapat mengubah koordinat dan radius gedung (uji: koordinat 0,0 radius 5000 m diterima). | Kritis | Geofence presensi dapat dibuat tidak berarti sehingga presensi dari lokasi mana pun diterima. | Tambahkan pemeriksaan `tokenUser()` peran admin di awal `updateGedung`. | Diperbaiki — `updateGedung` hanya untuk admin; nama gedung unik. |
| T-M2-02 (BB-M2-13) | `POST /api/gedung/pj` tidak memeriksa peran: fasil dapat menjadikan dirinya PJ gedung lain; PJ gedung asalnya ikut kosong. | Kritis | Fasil memperoleh wewenang memvalidasi izin/foto dan mengoreksi presensi gedung lain. | Batasi `setPjGedung` untuk admin. | Diperbaiki — `setPjGedung` hanya untuk admin. |
| T-M2-03 (BB-M2-103) | Penghuni dapat membuka `GET /api/event/rekap/{id}` (HTTP 200) termasuk daftar dan status kehadiran penghuni lain. | Sedang | Data kehadiran penghuni lain terbuka bagi sesama penghuni. | Batasi rekap event untuk admin dan fasil (PJ). | Diperbaiki — rekap event hanya untuk admin dan fasil (403 untuk penghuni). |
| T-M2-04 (BB-M2-50) | Event dengan jam selesai lebih awal dari jam mulai (10:00 → 09:00) diterima. | Sedang | Event tidak pernah "berlangsung" sehingga absen event tidak dapat dilakukan; status rekap membingungkan. | Validasi `jamSelesai > jamMulai` pada `addEvent` dan `updateEvent`. | Diperbaiki — `addEvent`/`updateEvent` memvalidasi format tanggal/jam dan `jamSelesai > jamMulai`. |
| T-M2-05 (BB-M2-51) | Event dengan jam selesai sama dengan jam mulai diterima. | Ringan | Event berdurasi nol menit. | Sama dengan T-M2-04 (perbandingan ketat). | Diperbaiki — perbandingan ketat (sama dengan T-M2-04). |

**Tabel 5.{{NO_TEMUAN3}} Temuan Modul 3 — Presensi Harian**

| ID | Deskripsi | Tingkat | Dampak | Saran Perbaikan | Status Perbaikan |
|---|---|---|---|---|---|
| T-M3-01 (BB-M3-24, 25) | `POST /api/mode-uji` tidak memeriksa peran: fasil dan penghuni dapat menyalakan "abaikan jam" dan "abaikan radius". | Kritis | Penghuni dapat menonaktifkan aturan jam dan lokasi presensi untuk seluruh asrama. | Tambahkan pemeriksaan peran admin pada `saveModeUji`. | Diperbaiki — `saveModeUji` hanya untuk admin. |
| T-M3-02 (BB-M3-16, 19) | `POST /api/libur` dapat dipanggil fasil (HTTP 201) dan `POST /api/libur/delete` dapat dipanggil penghuni (HTTP 200). | Kritis | Kewajiban presensi seluruh asrama dapat dihapus atau dihidupkan kembali oleh pihak yang tidak berhak. | Tambahkan pemeriksaan peran admin pada `addLibur` dan `deleteLibur` (seperti `updateLibur`). | Diperbaiki — `addLibur`/`deleteLibur` hanya untuk admin; format tanggal divalidasi. |
| T-M3-03 (BB-M3-05) | Jam sesi `25:00–26:00` diterima dan tersimpan. | Sedang | Sesi tidak pernah dibuka; data jadwal tidak valid. | Validasi format `HH:MM` dengan rentang 00:00–23:59. | Diperbaiki — format jam sesi `JJ:MM` 00:00–23:59. |
| T-M3-04 (BB-M3-21) | Menghapus hari libur yang tidak ada dijawab "Hari libur berhasil dihapus" (HTTP 200). | Ringan | Pesan menyesatkan. | Kembalikan HTTP 404 bila data tidak ditemukan. | Diperbaiki — HTTP 404 "Hari libur tidak ditemukan." |
| T-M3-05 (BB-M3-65) | Latitude di luar rentang (95) tidak ditolak sebagai format salah (400); presensi ditolak karena jarak 10.665.204 m (403). | Ringan | Pesan kesalahan tidak menunjukkan penyebab sebenarnya. | Validasi rentang latitude (−90..90) dan longitude (−180..180) sebelum menghitung jarak. | Diperbaiki — rentang latitude/longitude divalidasi (400) sebelum menghitung jarak. |
| T-M3-06 (BB-M3-66) | Ambang akurasi GPS pada Aturan Presensi tidak diterapkan di server: presensi dengan akurasi 150 m (ambang 100 m) diterima dan akurasinya disimpan. Sesuai kesepakatan, deteksi lokasi palsu berpatokan pada radius gedung. | Ringan | Pengaturan "Batas Akurasi GPS" dapat dikira berlaku di server. | Terapkan ambang di server atau perjelas di antarmuka bahwa ambang hanya berlaku sebagai peringatan di perangkat. | Diperbaiki — ambang akurasi diterapkan di server (400 bila akurasi > ambang; ambang 0 = tidak diperiksa) dan di aplikasi penghuni. |

**Tabel 5.{{NO_TEMUAN4}} Temuan Modul 4 dan Alur Lintas Modul**

| ID | Deskripsi | Tingkat | Dampak | Saran Perbaikan | Status Perbaikan |
|---|---|---|---|---|---|
| – | Tidak ditemukan skenario Gagal pada Modul 4 maupun alur E1–E5. Akses bukti izin oleh pihak yang tidak berhak dijawab HTTP 404 (bukan 403), yang tetap menolak akses tanpa membocorkan keberadaan berkas. | – | – | – | – |

Selain temuan di atas, terdapat beberapa perilaku yang dicatat sebagai informasi: (1) percobaan presensi setelah sesi ditutup dan pembukaan daftar presensi langsung menandai penghuni "Tidak Hadir" otomatis, sehingga status dapat tercatat sebelum perintah `presensi:tandai-alpa` dijalankan; (2) event yang sudah selesai juga ditandai otomatis saat diakses melalui API sebelum `event:auto-alpa` dijalankan; (3) perintah `presensi:tandai-alpa` pada tanggal libur menghapus baris "Tidak Hadir" otomatis yang sudah ada tanpa menyentuh presensi berfoto maupun koreksi fasil; (4) validasi foto massal yang memuat presensi gedung lain tidak ditolak secara keseluruhan, tetapi presensi gedung lain dilewati ("1 diterima, 1 dilewati") dan statusnya tetap *Menunggu*.

## 5.6 Kesimpulan Pengujian

**Modul 1 — Akun & Data Penghuni.** Dari {{M1_N}} skenario, {{M1_B}} berhasil dan {{M1_G}} gagal ({{M1_P}}%). Login, arahan peran, penyimpanan sesi, penyimpanan password sebagai hash, pengelolaan penghuni oleh admin, ganti dan reset password, impor Excel, serta filter dan paginasi berjalan sesuai kebutuhan. Setelah perbaikan, seluruh endpoint selain login (termasuk `auth/*` dan seeder) menolak permintaan tanpa token, token rusak, maupun token kedaluwarsa dengan HTTP 401; foto profil divalidasi isinya, format NIM ditegakkan, dan pencarian penghuni tetap berfungsi bila ada penghuni tanpa kamar.

**Modul 2 — Gedung, Kamar, Event & Pengumuman.** Dari {{M2_N}} skenario, {{M2_B}} berhasil dan {{M2_G}} gagal ({{M2_P}}%). Pengelolaan kamar beserta cek kapasitas, penghapusan gedung yang masih berisi kamar, pemilihan lokasi di peta, pengumuman, absen event (termasuk batas radius 99/101 m), validasi foto event, dan penandaan otomatis event berfungsi dengan baik. Pengubahan GPS/radius gedung dan penunjukan PJ kini hanya dapat dilakukan admin, rekap event tertutup bagi penghuni, dan jam event divalidasi.

**Modul 3 — Presensi Harian.** Dari {{M3_N}} skenario, {{M3_B}} berhasil dan {{M3_G}} gagal ({{M3_P}}%). Inti presensi harian berjalan sesuai kebutuhan, termasuk seluruh nilai batas jam sesi (04:59 ditolak, 05:00 dan 06:00 diterima, 06:01 ditolak), radius (99 m diterima, 101 m ditolak), ambang akurasi GPS (100 m diterima, 150 m ditolak), dan ukuran foto (1,9 MB diterima, 2,1 MB ditolak), penolakan pada hari libur, izin, akun nonaktif, penghuni tanpa kamar, serta koreksi, validasi foto, dan penandaan "Tidak Hadir" otomatis yang idempoten. Pengaturan Mode Uji dan hari libur kini hanya dapat diubah admin, serta format jam sesi dan koordinat divalidasi.

**Modul 4 — Izin, Notifikasi, Laporan & Log.** Seluruh {{M4_N}} skenario berhasil ({{M4_P}}%). Pengajuan, bukti, persetujuan, dan pembatalan izin menegakkan hak akses dengan benar, termasuk mengabaikan identitas yang dikirim lewat body; laporan, filter, ekspor PDF/Excel/CSV, grafik, notifikasi, dan log aktivitas berfungsi sesuai kebutuhan.

**Keseluruhan.** Dari {{T_N}} skenario black box, {{T_B}} berhasil dan {{T_G}} gagal ({{T_P}}%), tanpa skenario yang tidak diuji, dan kelima alur lintas modul ({{E_N}} langkah) berjalan utuh dari ujung ke ujung. Logika presensi inti juga didukung 130 tes PHPUnit yang seluruhnya lulus. Seluruh temuan Kritis dan Sedang dari putaran pertama — terutama endpoint pengaturan (`gedung/update`, `gedung/pj`, `mode-uji`, `libur`, `libur/delete`) dan seeder yang sebelumnya tidak memeriksa peran — telah ditutup dan diverifikasi ulang, sehingga aturan presensi tidak lagi dapat dilewati oleh pengguna yang tidak berhak. Dua catatan Ringan (pesan login yang berbeda untuk NIM tidak terdaftar dan nilai jenis gedung pada data seeder) dibiarkan sebagai keputusan desain/data awal.
