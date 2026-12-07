# -*- coding: utf-8 -*-
"""Menyusun HASIL_BLACKBOX.md (BAB V) dari hasil/*.tsv dan bukti/*.txt hasil jalankan-blackbox.sh.
Hasil Aktual diambil apa adanya dari respons yang tercatat; tidak ada nilai yang dikarang."""
import base64, json, os, re, sys

D = os.path.dirname(os.path.abspath(__file__))
HASIL, BUKTI = os.path.join(D, 'hasil'), os.path.join(D, 'bukti')

AKTOR = {
    'admin': 'Admin', '2310936001': 'Fasil PJ Putra A (2310936001)', '2310936002': 'Fasil PJ Putra B (2310936002)',
    '2310933001': 'Penghuni Putra A (2310933001)', '2310933002': 'Penghuni Putra A (2310933002)', '2310933003': 'Penghuni Putra A (2310933003)',
    '2310933004': 'Penghuni Putra A (2310933004)', '2310933005': 'Penghuni Putra B (2310933005)',
}

FITUR = {
    'M1': [('F1.1', 'Login, Arahan Peran, dan Logout', 1, 13), ('F1.2', 'Login Tersimpan Setelah Refresh', 14, 14),
           ('F1.3', 'Token Login dan Filter Peran', 15, 71), ('F1.4', 'Penyimpanan Password sebagai Hash', 72, 73),
           ('F1.5', 'Lihat dan Ubah Profil', 74, 77), ('F1.6', 'Admin Mengelola Penghuni', 78, 93),
           ('F1.7', 'Ganti Password Sendiri', 94, 99), ('F1.8', 'Admin Mereset Password', 100, 105),
           ('F1.9', 'Unggah Foto Profil', 106, 112), ('F1.10', 'Impor Penghuni dari Excel', 113, 115),
           ('F1.11', 'Cari, Filter, dan Paginasi Penghuni', 116, 119), ('F1.12', 'Endpoint Seeder', 120, 121)],
    'M2': [('F2.1', 'Gedung, GPS, Radius, dan PJ', 1, 13), ('F2.2', 'Penempatan dan Pemindahan Kamar', 14, 21),
           ('F2.3', 'Tambah, Ubah, dan Hapus Gedung', 22, 31), ('F2.4', 'Tambah, Ubah, dan Hapus Kamar', 32, 44),
           ('F2.5', 'Pemilihan Lokasi pada Peta', 45, 46), ('F2.6', 'Buat, Ubah, dan Hapus Event', 47, 62),
           ('F2.7', 'Pengumuman', 63, 74), ('F2.8', 'Penghuni Melihat Pengumuman dan Event', 75, 77),
           ('F2.9', 'Absen Event', 78, 89), ('F2.10', 'Validasi Foto Absen Event', 90, 99),
           ('F2.11', 'Rekap Kehadiran Event', 100, 104), ('F2.12', 'Tidak Hadir Otomatis Event', 105, 107)],
    'M3': [('F3.1', 'Pengaturan Sesi, Libur, Mode Uji, Aturan, dan Template Alasan', 1, 35),
           ('F3.2', 'Presensi Foto dan GPS', 36, 63), ('F3.3', 'Deteksi Lokasi Palsu', 64, 66),
           ('F3.4', 'Dashboard dan Riwayat Penghuni', 67, 70), ('F3.5', 'Koreksi Presensi oleh Fasil', 71, 77),
           ('F3.6', 'Validasi Foto Presensi', 78, 88), ('F3.7', 'Tidak Hadir Otomatis Harian', 89, 94),
           ('F3.8', 'Akses Foto Presensi', 95, 99), ('F3.9', 'Pengingat Sebelum Sesi Ditutup', 100, 100),
           ('F3.10', 'Peringatan Penghuni Sering Tidak Hadir', 101, 101)],
    'M4': [('F4.1', 'Pengajuan Izin', 1, 10), ('F4.2', 'Unggah Bukti Izin', 11, 18), ('F4.3', 'Membuka Bukti Izin', 19, 26),
           ('F4.4', 'Persetujuan Izin oleh Fasil', 27, 34), ('F4.5', 'Pembatalan Izin', 35, 40),
           ('F4.6', 'Admin Melihat Seluruh Presensi dan Izin', 41, 44), ('F4.7', 'Rekap dan Dashboard Fasil', 45, 46),
           ('F4.8', 'Laporan Rekap dan Dashboard Statistik Admin', 47, 48), ('F4.9', 'Filter Laporan', 49, 50),
           ('F4.10', 'Ekspor Laporan PDF dan Excel', 51, 52), ('F4.11', 'Grafik Tren Kehadiran', 53, 53),
           ('F4.12', 'Notifikasi', 54, 56), ('F4.13', 'Log Aktivitas', 57, 64)],
    'E': [('E1', 'Izin hingga Riwayat Berstatus Izin', 1, 5), ('E2', 'Penonaktifan Penghuni', 6, 9),
          ('E3', 'Pemindahan Gedung dan Koreksi oleh PJ Baru', 10, 13), ('E4', 'Event dari Pembuatan hingga Rekap', 14, 18),
          ('E5', 'Jejak Log Aktivitas Alur E1–E4', 19, 22)],
}
BERKAS = {'M1': 'modul1', 'M2': 'modul2', 'M3': 'modul3', 'M4': 'modul4', 'E': 'alur'}
PENGANTAR = {
    'F1.3': 'Setiap endpoint di dalam grup login dikirimi permintaan tanpa token, dengan token yang tanda tangannya diubah, dan dengan token kedaluwarsa; ketiganya diharapkan ditolak dengan HTTP 401.',
}

def md(t):
    return str(t).replace('|', '\\|').replace('\n', ' ').strip()

def aktor(bearer):
    try:
        isi = base64.urlsafe_b64decode(bearer + '=' * (-len(bearer) % 4)).decode('utf-8', 'ignore')
        m = re.search(r'"nim":"([^"]+)', isi)
        if m:
            n = m.group(1)
            return AKTOR.get(n, ('Penghuni uji ' if n[:2] in ('24', '25', '26') else 'Pengguna ') + n)
    except Exception:
        pass
    return 'Pengguna login'

def harapan(kode, ket):
    k = set(kode.split('|'))
    if k <= {'200', '201'}:
        return 'Permintaan diterima (HTTP 200/201) dan data diproses'
    if k == {'200', '403'} or k == {'200', '201', '403'}:
        return 'Ditolak (403) atau nilai identitas di body diabaikan; data pengguna lain tidak berubah'
    if k == {'200', '400', '403'}:
        return 'Presensi gedung lain tidak diproses; hanya presensi gedung sendiri yang divalidasi'
    teks = {'400': 'data tidak valid (HTTP 400)', '401': 'belum login/token tidak sah (HTTP 401)', '403': 'tidak berhak (HTTP 403)',
            '404': 'tidak ditemukan (HTTP 404)', '409': 'bentrok/duplikat (HTTP 409)', '413': 'berkas terlalu besar (HTTP 413)'}
    if len(k) == 1:
        return 'Ditolak: ' + teks.get(kode, 'HTTP ' + kode)
    return 'Ditolak dengan pesan yang jelas (HTTP ' + '/'.join(sorted(k)) + ')'

def baca_bukti(id_):
    f = os.path.join(BUKTI, id_ + '.txt')
    return open(f, encoding='utf-8', errors='replace').read() if os.path.exists(f) else ''

def baris_api(id_, harap, kode, status, pesan):
    b = baca_bukti(id_)
    ket = re.search(r'^Keterangan: (.*)$', b, re.M)
    ket = ket.group(1) if ket else id_
    req = re.search(r'--- PERMINTAAN ---\n(\S+) \S+/api/(\S+)\n(?:Authorization: Bearer (\S+?)…\n)?(?:Content-Type: application/json\n\n(.*?)\n)?--- RESPONS', b, re.S)
    masuk = ''
    if req:
        metode, path, tok, body = req.groups()
        siapa = aktor(tok) if tok else 'Tanpa login'
        masuk = f'{siapa}: {metode} /api/{path}'
        if body:
            body = re.sub(r'\s+', ' ', body.strip())
            masuk += ' — ' + (body[:200] + '…' if len(body) > 200 else body)
    catatan = re.findall(r'^\s{3}(.+)$', b.split('--- KODE DIHARAPKAN')[-1], re.M) if '--- KODE DIHARAPKAN' in b else []
    aktual = f'HTTP {kode}' + (f' — "{pesan}"' if pesan and pesan not in ('(bukan JSON)',) else (' — berkas dikirim' if pesan == '(bukan JSON)' else ''))
    if catatan:
        aktual += '. ' + '; '.join(c.strip() for c in catatan)
    return ket, masuk, harapan(harap, ket), aktual

def baris_auth(id_, harap, kode, status, ep):
    b = baca_bukti(id_)
    body = re.search(r'^Body\s+: (.*)$', b, re.M)
    masuk = f'{ep} dengan (1) tanpa token, (2) token rusak, (3) token kedaluwarsa'
    if body and body.group(1) != '{}':
        isi = body.group(1)
        masuk += '; body: ' + (isi[:120] + '…' if len(isi) > 120 else isi)
    pesan = re.search(r'RESPONS 1 ---\nHTTP \d+\n.*?"(?:message|error)":\s*"((?:[^"\\]|\\.)*)"', b, re.S)
    psn = json.loads('"' + pesan.group(1) + '"') if pesan else ''
    aktual = f'HTTP {kode}' + (f' — "{psn}"' if psn and kode != '401/401/401' else '')
    return f'Akses {ep} tanpa token/token rusak/token kedaluwarsa', masuk, 'Ketiganya ditolak dengan HTTP 401', aktual

JUDUL_UI = {
    'login-admin': 'Login sebagai Admin diarahkan ke halaman Admin', 'login-fasil': 'Login sebagai Fasil diarahkan ke halaman Fasil',
    'login-penghuni': 'Login sebagai Penghuni diarahkan ke halaman Penghuni', 'logout': 'Keluar akun (logout)',
    'refresh': 'Memuat ulang halaman setelah login', 'impor-template': 'Mengunduh template impor dari popup Impor',
    'impor-salah': 'Mengunggah berkas yang tidak sesuai template', 'impor-valid': 'Mengimpor berkas template berisi 1 baris valid dan 1 NIM duplikat',
    'cari': 'Mencari penghuni dengan kata kunci', 'filter-gedung': 'Menyaring daftar per gedung', 'filter-status': 'Menyaring daftar akun nonaktif',
    'paginasi': 'Berpindah halaman tabel penghuni', 'peta-gedung': 'Admin memilih titik gedung di peta', 'peta-event': 'Fasil memilih titik event di peta',
    'dashboard': 'Dashboard penghuni menampilkan status sesi hari ini', 'riwayat': 'Halaman Riwayat menampilkan log presensi',
    'pengingat': 'Pengingat muncul paling lambat 15 menit sebelum sesi ditutup', 'sering-alpa': 'Peringatan penghuni sering tidak hadir untuk Fasil',
    'fasil-dashboard': 'Dashboard Fasil', 'fasil-rekap': 'Rekap kehadiran gedung untuk Fasil', 'admin-dashboard': 'Dashboard statistik Admin',
    'laporan-csv': 'Unduh laporan Presensi Detail (CSV)', 'filter-sesi': 'Filter laporan per sesi',
    'ekspor-pdf': 'Ekspor laporan ke PDF', 'ekspor-excel': 'Ekspor laporan ke Excel', 'grafik-tren': 'Grafik tren kehadiran dan pergantian rentang',
    'notif-izin-baru': 'Notifikasi permohonan izin baru untuk Fasil', 'notif-keputusan': 'Notifikasi keputusan izin untuk Penghuni',
    'notif-event': 'Notifikasi event baru untuk Penghuni', 'riwayat-izin': 'E1-5 Riwayat penghuni berstatus Izin',
}
JUDUL_PERINTAH = {
    'BB-M2-105': 'Event selesai: peserta yang tidak absen dicatat Tidak Hadir', 'BB-M2-106': 'Perintah dijalankan ulang (idempoten)',
    'BB-M2-107': 'Event yang masih berlangsung tidak ikut ditandai', 'BB-M3-90': 'Tanggal libur dilewati',
    'BB-M3-91': 'Penghuni aktif berkamar yang tidak presensi dicatat Tidak Hadir', 'BB-M3-92': 'Penghuni berizin disetujui dilewati',
    'BB-M3-93': 'Akun nonaktif, non-penghuni, dan penghuni tanpa kamar dilewati', 'BB-M3-94': 'Presensi yang sudah ada tidak ditimpa',
    'BB-M3-95': 'Perintah dijalankan ulang tidak menghasilkan baris ganda', 'BB-E-04': 'E1-4 Penandaan otomatis melewati penghuni berizin',
    'BB-E-09': 'E2-4 Penandaan otomatis melewati akun nonaktif',
}

def baris_lain(id_, harap, kode, status, pesan):
    b = baca_bukti(id_)
    if 'Skenario  : UI' in b:
        lang = re.search(r'--- LANGKAH & PENGAMATAN ---\n(.*?)\n--- HARAPAN', b, re.S)
        langkah = [l for l in (lang.group(1).split('\n') if lang else []) if l and not l.startswith(('Ubin', 'Isi dashboard', 'Grafik (', 'Kartu', 'Baris log', 'Baris Sesi', 'Menu tampil'))]
        sk = re.search(r'Skenario  : UI — (\S+)', b)
        judul = JUDUL_UI.get(sk.group(1), harap) if sk else harap
        aktual = pesan + (' (tangkapan layar ' + id_ + '.png)' if os.path.exists(os.path.join(BUKTI, id_ + '.png')) else '')
        return judul, 'Antarmuka: ' + '; '.join(langkah[:4]), harap, aktual
    if pesan in ('E1', 'E2', 'E3', 'E4'):
        rinci = re.findall(r'^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d \| .*$', b, re.M)
        return f'E5 Log aktivitas aksi tulis alur {pesan}', 'Pemeriksaan tabel log aktivitas sejak awal alur', harap, kode + ('. ' + '; '.join(rinci) if rinci else '')
    perintah = re.search(r'^(?:Perintah: |E\d-\d )(.*)$', b, re.M)
    masuk = perintah.group(1) if perintah else 'Hasil perintah penandaan otomatis pada skenario sebelumnya diperiksa di basis data uji'
    rinci = [l.strip() for l in b.splitlines()[1:] if l.strip() and not l.strip().startswith(('Keluaran', 'Perintah', 'E1-', 'E2-', 'ID:', '+', '|'))]
    return JUDUL_PERINTAH.get(id_, harap), masuk, harap, kode + ('. ' + '; '.join(rinci[:2]) if rinci else '')

def muat(modul):
    f = os.path.join(HASIL, BERKAS[modul] + '.tsv')
    rows = {}
    for l in open(f, encoding='utf-8'):
        p = l.rstrip('\n').split('\t')
        if len(p) >= 5:
            rows[p[0]] = p
    return rows

def tabel(no, kode, nama, rows, mulai, akhir, pref):
    out = []
    peng = PENGANTAR.get(kode, f'Pengujian fitur {kode} {nama.lower()} dilakukan dengan masukan valid dan tidak valid (partisi ekuivalen serta nilai batas bila relevan), dengan hasil sebagai berikut.')
    out.append(peng + '\n')
    out.append(f'**Tabel 5.{no} Pengujian Black Box {kode} {nama}**\n')
    out.append('| No | ID | Skenario Pengujian | Masukan | Hasil yang Diharapkan | Hasil Aktual | Status |')
    out.append('|---|---|---|---|---|---|---|')
    hit = {'Berhasil': 0, 'Gagal': 0, 'Tidak Diuji': 0}
    for i, n in enumerate(range(mulai, akhir + 1), 1):
        id_ = f'BB-{pref}-{n:02d}'
        p = rows.get(id_)
        if not p:
            out.append(f'| {i} | {id_} | – | – | – | – | Tidak Diuji |'); hit['Tidak Diuji'] += 1; continue
        _, harap, kode, status, pesan = p[:5]
        if kode == 'UI' or not re.match(r'^[\d|/]+$', harap):
            sk, masuk, hr, ak = baris_lain(id_, harap, kode, status, pesan)
        elif '/' in kode:
            sk, masuk, hr, ak = baris_auth(id_, harap, kode, status, pesan)
        else:
            sk, masuk, hr, ak = baris_api(id_, harap, kode, status, pesan)
        hit[status] = hit.get(status, 0) + 1
        out.append(f'| {i} | {id_} | {md(sk)} | {md(masuk)} | {md(hr)} | {md(ak)} | {status} |')
    return '\n'.join(out) + '\n', hit

def main():
    teks = open(os.path.join(D, 'templat-laporan.md'), encoding='utf-8').read()
    no = 3  # Tabel 5.1 lingkungan, 5.2 akun uji
    rekap = {}
    bagian = {}
    for modul in ['M1', 'M2', 'M3', 'M4', 'E']:
        rows = muat(modul)
        isi = []
        tot = {'Berhasil': 0, 'Gagal': 0, 'Tidak Diuji': 0, 'n': 0}
        for kode, nama, a, z in FITUR[modul]:
            t, h = tabel(no, kode, nama, rows, a, z, modul)
            isi.append(t); no += 1
            for k in h: tot[k] = tot.get(k, 0) + h[k]
            tot['n'] += z - a + 1
        bagian[modul] = '\n'.join(isi)
        rekap[modul] = tot
    teks = teks.replace('{{MODUL1}}', bagian['M1']).replace('{{MODUL2}}', bagian['M2']).replace('{{MODUL3}}', bagian['M3']).replace('{{MODUL4}}', bagian['M4']).replace('{{ALUR}}', bagian['E'])
    nama = {'M1': 'Modul 1 — Akun & Data Penghuni', 'M2': 'Modul 2 — Gedung, Kamar, Event & Pengumuman', 'M3': 'Modul 3 — Presensi Harian', 'M4': 'Modul 4 — Izin, Notifikasi, Laporan & Log', 'E': 'Alur Lintas Modul'}
    baris = [f'**Tabel 5.{no} Rekapitulasi Hasil Pengujian Black Box**\n', '| Modul | Jumlah Skenario | Berhasil | Gagal | Tidak Diuji | % Berhasil |', '|---|---|---|---|---|---|']
    T = {'n': 0, 'Berhasil': 0, 'Gagal': 0, 'Tidak Diuji': 0}
    for m in ['M1', 'M2', 'M3', 'M4', 'E']:
        r = rekap[m]
        pct = r['Berhasil'] / (r['Berhasil'] + r['Gagal']) * 100 if r['Berhasil'] + r['Gagal'] else 0
        baris.append(f"| {nama[m]} | {r['n']} | {r['Berhasil']} | {r['Gagal']} | {r['Tidak Diuji']} | {pct:.1f}% |".replace(f'{pct:.1f}%', f'{pct:.1f}%'.replace('.', ',')))
        for k in T: T[k] += r[k]
    pct = T['Berhasil'] / (T['Berhasil'] + T['Gagal']) * 100
    baris.append(f"| **Total** | **{T['n']}** | **{T['Berhasil']}** | **{T['Gagal']}** | **{T['Tidak Diuji']}** | **{pct:.1f}%** |".replace(f'{pct:.1f}', f'{pct:.1f}'.replace('.', ',')))
    teks = teks.replace('{{REKAP}}', '\n'.join(baris) + '\n').replace('{{NO_REKAP}}', str(no))
    for k, v in (('{{NO_TEMUAN}}', no + 1), ('{{NO_TEMUAN2}}', no + 2), ('{{NO_TEMUAN3}}', no + 3), ('{{NO_TEMUAN4}}', no + 4)):
        teks = teks.replace(k, str(v))
    for m in rekap:
        r = rekap[m]
        teks = teks.replace('{{' + m + '_N}}', str(r['n'])).replace('{{' + m + '_B}}', str(r['Berhasil'])).replace('{{' + m + '_G}}', str(r['Gagal']))
        p = r['Berhasil'] / (r['Berhasil'] + r['Gagal']) * 100 if r['Berhasil'] + r['Gagal'] else 0
        teks = teks.replace('{{' + m + '_P}}', f'{p:.1f}'.replace('.', ','))
    teks = teks.replace('{{T_N}}', str(T['n'])).replace('{{T_B}}', str(T['Berhasil'])).replace('{{T_G}}', str(T['Gagal'])).replace('{{T_P}}', f'{pct:.1f}'.replace('.', ','))
    sisa = re.findall(r'\{\{[A-Z0-9_]+\}\}', teks)
    if sisa:
        sys.exit('Penanda belum terisi: ' + ', '.join(sorted(set(sisa))))
    open(os.path.join(D, 'HASIL_BLACKBOX.md'), 'w', encoding='utf-8', newline='\n').write(teks)
    print('HASIL_BLACKBOX.md ditulis:', T)

if __name__ == '__main__':
    main()
