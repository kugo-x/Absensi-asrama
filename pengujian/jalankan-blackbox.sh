#!/usr/bin/env bash
# Menjalankan ulang pengujian Black Box Sistem Absensi Asrama UNAND.
#
# Prasyarat (lihat juga HASIL_BLACKBOX.md bagian 5.2):
#   1. Basis data uji `asrama_test` sudah dimigrasi & di-seed (AsramaSeeder) — JANGAN arahkan ke DB asli.
#   2. Backend uji berjalan di http://localhost:8080 dengan .env database.default.database = asrama_test.
#      Disarankan memakai SALINAN folder backend agar backend/.env asli tidak diubah.
#   3. Frontend berjalan di http://localhost:5173 (npm run dev) untuk skenario UI.
#   4. Node.js + paket playwright-core (npm i playwright-core) dan Google Chrome untuk skenario UI.
#
# Variabel lingkungan:
#   BACKEND_UJI  folder backend uji (untuk membaca encryption.key saat membuat token kedaluwarsa) [wajib]
#   PLAYWRIGHT   lokasi paket playwright-core bila tidak terpasang secara global
#   BASE         alamat API (bawaan http://localhost:8080/api)
#   DB_UJI       nama basis data uji (bawaan asrama_test)
#
# Pemakaian:  BACKEND_UJI=/path/backend_uji ./jalankan-blackbox.sh [modul1 modul2 modul3 modul4 alur]
set -u
cd "$(dirname "$0")"
DB_UJI="${DB_UJI:-asrama_test}"
case "$DB_UJI" in absensi_asrama) echo "Menolak: DB_UJI mengarah ke basis data asli." >&2; exit 1;; esac
[ -d fixtures ] || php buat-fixture.php
MODUL_LIST=("$@"); [ ${#MODUL_LIST[@]} -eq 0 ] && MODUL_LIST=(modul1 modul2 modul3 modul4 alur)
for m in "${MODUL_LIST[@]}"; do
  echo "################ $m ################"
  bash ./reset-db-uji.sh            # tiap modul mulai dari data seeder yang sama
  bash "./$m.sh"
done
echo
echo "Selesai. Ringkasan per skenario ada di hasil/*.tsv, bukti mentah di bukti/."
