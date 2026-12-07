<?php

namespace App\Libraries;

use CodeIgniter\Database\BaseConnection;
use InvalidArgumentException;
use RuntimeException;

/**
 * Aturan presensi yang dipakai bersama oleh controller API dan command CLI
 */
class PresensiService
{
    // Penanda baris yang dibuat command presensi:tandai-alpa (bukan absen mandiri / koreksi fasil)
    public const KETERANGAN_OTOMATIS = 'Otomatis oleh sistem';

    // Sesi yang jadwalnya diatur fasil PJ per gedung (tabel sesi_gedung), bukan oleh admin
    public const SESI_PER_GEDUNG = 'Malam';

    protected BaseConnection $db;

    public function __construct(?BaseConnection $db = null)
    {
        $this->db = $db ?? \Config\Database::connect();
    }

    public function cariLibur(string $tanggal): ?array
    {
        return $this->db->table('hari_libur')
            ->where('Tanggal_mulai <=', $tanggal)
            ->where('Tanggal_selesai >=', $tanggal)
            ->get()->getRowArray();
    }

    /**
     * Sesi aktif yang berlaku untuk seorang penghuni: sesi global (tabel `sesi`),
     * atau sesi khusus gedung tempat kamarnya berada (tabel `sesi_gedung`).
     * Kunci kembalian sama: Nama, Jam_mulai, Jam_selesai, Aktif, created_at (+ Id_Gedung untuk sesi gedung).
     */
    /**
     * Sesi dianggap ditutup setelah menit jam selesai berakhir:
     * jam tutup 06:00 → 06:00:59 masih diterima, 06:01:00 sudah lewat.
     */
    public static function sudahLewatJamTutup(string $jam, string $jamSelesai): bool
    {
        return substr($jam, 0, 5) > substr($jamSelesai, 0, 5);
    }

    public function cariSesiAktif(string $nim, string $nama, ?string $tanggal = null): ?array
    {
        $global = $this->db->table('sesi')->where('Nama', $nama)->where('Aktif', 1)->get()->getRowArray();
        if ($global) {
            return $global;
        }

        $sg = $this->db->table('sesi_gedung sg')
            ->select('sg.Id_sesi_gedung, sg.Nama, sg.Jam_mulai, sg.Jam_selesai, sg.Aktif, sg.created_at, sg.Id_Gedung')
            ->join('kamar k', 'k.Id_Gedung = sg.Id_Gedung')
            ->join('user u', 'u.Nomor_kamar = k.Nomor_kamar')
            ->where('u.NIM', $nim)
            ->where('sg.Nama', $nama)
            ->where('sg.Aktif', 1)
            ->get()->getRowArray();

        return $sg ? $this->jadwalPadaTanggal($sg, $tanggal ?? date('Y-m-d')) : null;
    }

    /** Hari ISO-8601 (1 = Senin … 7 = Minggu) dari tanggal YYYY-MM-DD */
    public static function hariIso(string $tanggal): int
    {
        return (int) date('N', strtotime($tanggal));
    }

    /**
     * Terapkan pengecualian per hari (tabel sesi_gedung_hari) pada sebuah sesi gedung.
     * null = tidak ada absen pada hari itu (diliburkan fasil).
     */
    public function jadwalPadaTanggal(array $sg, string $tanggal): ?array
    {
        $khusus = $this->db->table('sesi_gedung_hari')
            ->where('Id_sesi_gedung', $sg['Id_sesi_gedung'])
            ->where('Hari', self::hariIso($tanggal))
            ->get()->getRowArray();
        if (! $khusus) {
            return $sg;
        }
        if (! (int) $khusus['Aktif']) {
            return null;
        }

        return array_merge($sg, ['Jam_mulai' => $khusus['Jam_mulai'], 'Jam_selesai' => $khusus['Jam_selesai']]);
    }

    /** Kondisi SQL: izin berlaku pada hari dalam seminggu milik $tanggal (izin rutin berulang) */
    private function kondisiHariIzin(string $tanggal): string
    {
        return '(Hari_berulang IS NULL OR FIND_IN_SET(' . self::hariIso($tanggal) . ', Hari_berulang) > 0)';
    }

    /**
     * Penandaan Tidak Hadir otomatis tanpa bergantung cron: dipanggil dari API (mis. saat daftar presensi dimuat),
     * paling sering sekali tiap $jedaDetik, untuk kemarin dan hari ini. Aman diulang karena tandaiTidakHadir idempoten.
     * Cron presensi:tandai-alpa tetap boleh dipasang di server produksi.
     */
    public function tandaiOtomatisBerkala(int $jedaDetik = 300): void
    {
        $cache    = \Config\Services::cache();
        $kunci    = 'presensi_tandai_alpa_terakhir';
        $terakhir = (int) ($cache->get($kunci) ?? 0);
        if ($jedaDetik > 0 && time() - $terakhir < $jedaDetik) {
            return;
        }
        $cache->save($kunci, time(), 86400);

        foreach ([date('Y-m-d', strtotime('-1 day')), date('Y-m-d')] as $tanggal) {
            try {
                $this->tandaiTidakHadir($tanggal);
            } catch (\Throwable $e) {
                log_message('error', 'Penandaan Tidak Hadir otomatis gagal untuk ' . $tanggal . ': ' . $e->getMessage());
            }
        }
    }

    /** Nama sesi dikenal di sistem (global maupun per gedung), mis. untuk validasi pengajuan izin */
    public function namaSesiDikenal(string $nama): bool
    {
        return $this->db->table('sesi')->where('Nama', $nama)->countAllResults() > 0
            || $this->db->table('sesi_gedung')->where('Nama', $nama)->countAllResults() > 0;
    }

    public function cariIzinDisetujui(string $nim, string $tanggal, string $sesi): ?array
    {
        return $this->db->table('izin')
            ->where('NIM', $nim)
            ->where('Status_persetujuan', 'Disetujui')
            ->where('Tanggal <=', $tanggal)
            ->where('COALESCE(Tanggal_selesai, Tanggal) >= ' . $this->db->escape($tanggal), null, false)
            ->where($this->kondisiHariIzin($tanggal), null, false)
            ->groupStart()->where('Sesi', null)->orWhere('Sesi', $sesi)->groupEnd()
            ->get()->getRowArray();
    }

    /**
     * Seluruh izin disetujui yang mencakup $tanggal, dikelompokkan per NIM (satu query untuk semua penghuni)
     *
     * @return array<string, list<array>>
     */
    private function izinDisetujuiPadaTanggal(string $tanggal): array
    {
        $rows = $this->db->table('izin')
            ->select('Id_izin, NIM, Sesi')
            ->where('Status_persetujuan', 'Disetujui')
            ->where('Tanggal <=', $tanggal)
            ->where('COALESCE(Tanggal_selesai, Tanggal) >= ' . $this->db->escape($tanggal), null, false)
            ->where($this->kondisiHariIzin($tanggal), null, false)
            ->get()->getResultArray();

        $perNim = [];
        foreach ($rows as $r) {
            $perNim[$r['NIM']][] = $r;
        }

        return $perNim;
    }

    /**
     * Kondisi SQL baris otomatis: dibuat command, belum pernah dikoreksi fasil, tanpa foto.
     * Hanya baris seperti ini yang boleh diubah/dihapus ulang oleh command.
     */
    private function kondisiOtomatis(string $alias = ''): string
    {
        $p = $alias !== '' ? $alias . '.' : '';

        return "{$p}Keterangan LIKE " . $this->db->escape(self::KETERANGAN_OTOMATIS . '%')
            . " AND {$p}Dikoreksi_oleh IS NULL AND ({$p}Foto_wajah IS NULL OR {$p}Foto_wajah = '')";
    }

    /**
     * Mencatat 'Tidak Hadir' (atau 'Izin') untuk penghuni yang tidak punya catatan presensi
     * pada setiap sesi aktif yang sudah ditutup pada $tanggal.
     *
     * Idempoten: memakai INSERT IGNORE di atas UNIQUE (NIM, Tanggal, Sesi), sehingga baris yang sudah
     * ada (absen mandiri, koreksi fasil, atau hasil run sebelumnya) tidak pernah ditimpa.
     *
     * Mode Uji sengaja TIDAK dibaca di sini: mode uji hanya melonggarkan validasi check-in agar admin
     * bisa mencoba fitur, bukan mengubah kewajiban presensi. Konsekuensinya, setelah command berjalan,
     * check-in di luar jam (abaikanJam) untuk sesi yang sudah ditandai akan ditolak "sudah tercatat".
     *
     * @param string      $tanggal  YYYY-MM-DD
     * @param string|null $sekarang 'Y-m-d H:i:s' (default: waktu server) — untuk pengujian
     *
     * @return array{tanggal: string, libur: ?string, dihapusLibur: int, sesi: list<array>}
     */
    public function tandaiTidakHadir(string $tanggal, ?string $sekarang = null): array
    {
        $sekarang ??= date('Y-m-d H:i:s');
        $hariIni = substr($sekarang, 0, 10);
        $jamSekarang = substr($sekarang, 11, 8);

        if ($tanggal > $hariIni) {
            throw new InvalidArgumentException('Tanggal ' . $tanggal . ' belum terjadi.');
        }

        $ringkasan = ['tanggal' => $tanggal, 'libur' => null, 'dihapusLibur' => 0, 'sesi' => []];

        // Hari libur: tidak ada kewajiban presensi. Baris otomatis yang telanjur dibuat sebelum
        // libur ditetapkan (libur ditambahkan belakangan) dihapus agar tidak tercatat Tidak Hadir.
        if ($libur = $this->cariLibur($tanggal)) {
            $ringkasan['libur'] = $libur['Keterangan'];
            $this->db->table('presensi')
                ->where('Tanggal', $tanggal)
                ->where($this->kondisiOtomatis(), null, false)
                ->delete();
            $ringkasan['dihapusLibur'] = $this->db->affectedRows();

            return $ringkasan;
        }

        // Hanya sesi yang aktif saat ini. Sesi yang dinonaktifkan di tengah hari tidak diproses,
        // konsisten dengan klien yang juga hanya menampilkan sesi aktif.
        // - Sesi global (admin) berlaku untuk penghuni semua gedung.
        // - Sesi gedung (fasil, mis. Malam) hanya untuk penghuni gedung itu; gedung yang belum
        //   mengatur tidak punya sesi tersebut.
        $daftarSesi = $this->db->table('sesi')->where('Aktif', 1)->orderBy('Jam_mulai', 'ASC')->get()->getResultArray();
        $sesiGedung = $this->db->table('sesi_gedung sg')
            ->select('sg.Id_sesi_gedung, sg.Nama, sg.Jam_mulai, sg.Jam_selesai, sg.created_at, sg.Id_Gedung, g.Nama AS Nama_gedung')
            ->join('gedung g', 'g.Id_Gedung = sg.Id_Gedung')
            ->where('sg.Aktif', 1)
            ->orderBy('sg.Jam_mulai', 'ASC')->orderBy('g.Nama', 'ASC')
            ->get()->getResultArray();
        foreach ($sesiGedung as $sg) {
            // Jadwal khusus hari itu; hari yang diliburkan fasil tidak punya absen malam
            if ($berlaku = $this->jadwalPadaTanggal($sg, $tanggal)) {
                $daftarSesi[] = $berlaku;
            }
        }

        // Penghuni wajib absen saat ini; yang baru masuk setelah $tanggal tidak ditandai (backfill aman)
        $penghuni = $this->db->table('user u')
            ->select('u.NIM, k.Id_Gedung')
            ->join('kamar k', 'k.Nomor_kamar = u.Nomor_kamar')
            ->where('u.Role', 'Mahasiswa')
            ->where('u.Status_aktif', 'Aktif')
            ->groupStart()->where('u.created_at', null)->orWhere('DATE(u.created_at) <= ' . $this->db->escape($tanggal), null, false)->groupEnd()
            ->get()->getResultArray();

        $izinPerNim = $this->izinDisetujuiPadaTanggal($tanggal);
        $now = date('Y-m-d H:i:s');

        $this->db->transStart();

        foreach ($daftarSesi as $s) {
            $perGedung = isset($s['Id_Gedung']);
            // Sesi gedung: hanya penghuni gedung tersebut
            $nimList = array_column($perGedung
                ? array_filter($penghuni, static fn ($p) => (int) $p['Id_Gedung'] === (int) $s['Id_Gedung'])
                : $penghuni, 'NIM');
            $info = [
                'sesi'         => $perGedung ? $s['Nama'] . ' · ' . $s['Nama_gedung'] : $s['Nama'],
                'status'       => 'diproses',
                'tidakHadir'   => 0,
                'izin'         => 0,
                'diperbarui'   => 0,
                'sudahAda'     => 0,
            ];

            // Sesi yang baru dibuat setelah $tanggal belum menjadi kewajiban pada tanggal itu
            $berlakuSejak = $s['created_at'] !== null ? substr($s['created_at'], 0, 10) : null;
            if ($berlakuSejak !== null && $tanggal < $berlakuSejak) {
                $info['status'] = 'belum berlaku (sejak ' . $berlakuSejak . ')';
                $ringkasan['sesi'][] = $info;
                continue;
            }

            // Sesi hari ini yang belum ditutup: belum boleh ditandai (checkIn masih menerima s.d. akhir menit Jam_selesai)
            if ($tanggal === $hariIni && ! self::sudahLewatJamTutup($jamSekarang, $s['Jam_selesai'])) {
                $info['status'] = 'belum ditutup (' . substr($s['Jam_selesai'], 0, 5) . ')';
                $ringkasan['sesi'][] = $info;
                continue;
            }

            $ada = $this->db->table('presensi')
                ->select('Id_presensi, NIM, Status, (' . $this->kondisiOtomatis() . ') AS otomatis', false)
                ->where('Tanggal', $tanggal)
                ->where('Sesi', $s['Nama'])
                ->get()->getResultArray();
            $adaPerNim = array_column($ada, null, 'NIM');

            foreach ($nimList as $nim) {
                $izin = null;
                foreach ($izinPerNim[$nim] ?? [] as $i) {
                    if ($i['Sesi'] === null || $i['Sesi'] === $s['Nama']) {
                        $izin = $i;
                        break;
                    }
                }
                $status = $izin ? 'Izin' : 'Tidak Hadir';
                $keterangan = self::KETERANGAN_OTOMATIS . ($izin ? ' (izin #' . $izin['Id_izin'] . ')' : '');

                if (isset($adaPerNim[$nim])) {
                    $row = $adaPerNim[$nim];
                    // Izin yang disetujui setelah baris otomatis dibuat: naikkan Tidak Hadir -> Izin.
                    // Baris non-otomatis (absen mandiri / koreksi fasil) tidak pernah disentuh.
                    if ($izin && $row['otomatis'] && $row['Status'] === 'Tidak Hadir') {
                        $this->db->table('presensi')->where('Id_presensi', $row['Id_presensi'])->update([
                            'Status'     => 'Izin',
                            'Keterangan' => $keterangan,
                            'updated_at' => $now,
                        ]);
                        $info['diperbarui']++;
                    } else {
                        $info['sudahAda']++;
                    }
                    continue;
                }

                $this->db->table('presensi')->ignore(true)->insert([
                    'NIM'            => $nim,
                    'Tanggal'        => $tanggal,
                    'Sesi'           => $s['Nama'],
                    'Waktu'          => $tanggal . ' ' . $s['Jam_selesai'],
                    'Latitude'       => null,
                    'Longitude'      => null,
                    'Status'         => $status,
                    'Foto_wajah'     => null,
                    'Status_foto'    => null,
                    'Keterangan'     => $keterangan,
                    'Dikoreksi_oleh' => null,
                    'created_at'     => $now,
                    'updated_at'     => $now,
                ]);
                // 0 = bentrok UNIQUE (misal penghuni check-in tepat di sela query di atas)
                if ($this->db->affectedRows() > 0) {
                    $izin ? $info['izin']++ : $info['tidakHadir']++;
                } else {
                    $info['sudahAda']++;
                }
            }

            $ringkasan['sesi'][] = $info;
        }

        $this->db->transComplete();
        if (! $this->db->transStatus()) {
            throw new RuntimeException('Transaksi penandaan presensi gagal dan telah dibatalkan.');
        }

        return $ringkasan;
    }
}
