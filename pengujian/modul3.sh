#!/usr/bin/env bash
# Modul 3 — Presensi Harian (API). Skenario UI (F3.4, F3.9, F3.10) dijalankan oleh ui-modul3.js
source "$(dirname "$0")/lib.sh"
MODUL=modul3; PREFIX=M3; N_ID=0; : > "$HASIL/$MODUL.tsv"

ADM=$(token admin admin123); FAS=$(token 2310936001 fasil123); FAS2=$(token 2310936002 fasil123); PNG=$(token 2310933001 penghuni123)
HARI_INI=$(date +%F); BESOK=$(date -d tomorrow +%F); LUSA=$(date -d '+2 day' +%F)
HARI_ISO=$(date +%u)
G1LAT=-0.9144880; G1LNG=100.4665420     # titik Asrama Putra A
G2LAT=-0.9149000; G2LNG=100.4670000     # titik Asrama Putra B
FOTO=$(data_url "$FIX/foto.jpg")
jam() { date -d "$1 min" +%H:%M; }            # jam sekarang (zona waktu sistem = WIB, sama dengan server) ± N menit
geser() { php -r 'printf("%.7f", $argv[1] + rad2deg($argv[2] / 6371000));' -- "$G1LAT" "$1"; }
sampai_detik() { php -r '$t=(int)$argv[1]; while ((int)date("s") != $t) usleep(100000); usleep((int)$argv[2]);' -- "$1" "${2:-200000}"; }
post() { curl -s -o /dev/null -X POST -H "Authorization: Bearer $1" -H "Content-Type: application/json" --data-binary "$3" "$BASE/$2"; }
PERSIAPAN="$BUKTI/BB-M3-persiapan.txt"; : > "$PERSIAPAN"
atur() { # atur TOKEN PATH BODY KETERANGAN — pengaturan sementara; respons dicatat di bukti persiapan
  local k; k=$(curl -s -o "$TMP/atur" -w "%{http_code}" -X POST -H "Authorization: Bearer $1" -H "Content-Type: application/json" --data-binary "$3" "$BASE/$2")
  echo "[$(date +%T)] $4 → HTTP $k $(pesan < "$TMP/atur")" >> "$PERSIAPAN"
  [ "$k" = 200 ] || echo "   !! persiapan gagal: $4 → HTTP $k $(pesan < "$TMP/atur")"
}
subuh() { atur "$ADM" sesi "{\"sesi\":[{\"id\":1,\"nama\":\"Subuh\",\"jamMulai\":\"$1\",\"jamSelesai\":\"$2\",\"aktif\":${3:-true}}]}" "Sesi Subuh $1–$2 aktif=${3:-true}"; }
# parkir_subuh: pindahkan sesi Subuh sementara ke jendela yang jauh dari jam sekarang
# (agar jendela absen malam "sekarang ± N menit" tidak bertabrakan saat pengujian berjalan dini hari)
parkir_subuh() { local h=$((10#$(date +%H))); if [ $h -ge 22 ] || [ $h -lt 3 ]; then subuh 12:10 12:40; else subuh 00:10 00:40; fi; }
malam() { atur "$FAS" sesi-gedung "{\"jamMulai\":\"$1\",\"jamSelesai\":\"$2\",\"aktif\":true,\"hari\":${3:-[]}}" "Absen malam Putra A $1–$2 hari=${3:-[]}"; }
# pr NAMA_SESI LAT LNG [FOTO|KOSONG|@berkas] [EKSTRA_JSON] → berkas body presensi
pr() {
  local f="${4:-$FOTO}"; [ "$f" = KOSONG ] && f=""; [[ "$f" == @* ]] && f=$(data_url "${f:1}")
  printf '{"nim":"-","sesi":"%s","tanggal":"%s","latitude":%s,"longitude":%s,"akurasi":10,"fotoWajah":"%s","keterangan":"Uji black box"%s}' "$1" "$HARI_INI" "$2" "$3" "$f" "${5:-}" > "$TMP/pr.json"
  echo "@$TMP/pr.json"
}

echo "== Persiapan: kamar uji & penghuni baru (belum presensi hari ini)"
post "$ADM" kamar/add '{"nomorKamar":"401-PA","lantai":4,"kapasitas":10,"idGedung":1}'
post "$ADM" kamar/add '{"nomorKamar":"402-PA","lantai":4,"kapasitas":10,"idGedung":1}'
for n in $(seq -w 1 16); do post "$ADM" penghuni "{\"nim\":\"25900000$n\",\"nama\":\"Penghuni Uji $n\",\"jenisKelamin\":\"L\",\"nomorKamar\":\"$([ $n -le 10 ] && echo 401-PA || echo 402-PA)\"}"; done
post "$ADM" penghuni '{"nim":"2590000099","nama":"Penghuni Gedung B","jenisKelamin":"L","nomorKamar":"102-PB"}'
post "$ADM" penghuni '{"nim":"2590000098","nama":"Penghuni Tanpa Kamar","jenisKelamin":"L"}'
declare -A T; for n in $(seq -w 1 16) 99 98; do T[$n]=$(token "25900000$n" penghuni123); done
echo "   Penghuni uji: $(sql "SELECT COUNT(*) FROM user WHERE NIM LIKE '25900000%'") (16 di Putra A, 1 di Putra B, 1 tanpa kamar)"
post "$ADM" gedung/update "{\"id\":1,\"nama\":\"Asrama Putra A\",\"jenis\":\"Putra\",\"latitude\":$G1LAT,\"longitude\":$G1LNG,\"radiusMeter\":100}"
post "$ADM" mode-uji '{"abaikanJam":false,"abaikanRadius":false}'
echo "   Radius Asrama Putra A: $(sql "SELECT Radius_meter FROM gedung WHERE Id_Gedung=1") m; mode uji: $(sql "SELECT GROUP_CONCAT(CONCAT(Kunci,'=',Nilai)) FROM pengaturan WHERE Kunci LIKE 'uji%'")"

echo "== F3.1 Pengaturan presensi"
nid; uji "$ID" 200 GET sesi "$ADM" "" "Admin melihat daftar sesi"
nid; uji "$ID" 200 POST sesi "$ADM" '{"sesi":[{"id":1,"nama":"Subuh","jamMulai":"04:30","jamSelesai":"06:30","aktif":true}]}' "Admin mengubah jam sesi Subuh"
echo "   DB: $(sql "SELECT CONCAT(Jam_mulai,'-',Jam_selesai) FROM sesi WHERE Id_sesi=1")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 400 POST sesi "$ADM" '{"sesi":[{"id":1,"nama":"Subuh","jamMulai":"06:00","jamSelesai":"05:00","aktif":true}]}' "Jam selesai sebelum jam mulai"
nid; uji "$ID" 400 POST sesi "$ADM" '{"sesi":[{"id":1,"nama":"","jamMulai":"04:30","jamSelesai":"06:30","aktif":true}]}' "Nama sesi kosong"
nid; uji "$ID" 400 POST sesi "$ADM" '{"sesi":[{"id":1,"nama":"Subuh","jamMulai":"25:00","jamSelesai":"26:00","aktif":true}]}' "Format jam tidak valid (25:00)"
nid; uji "$ID" 403 POST sesi "$FAS" '{"sesi":[{"id":1,"nama":"Subuh","jamMulai":"00:00","jamSelesai":"23:59","aktif":true}]}' "Fasil mengubah sesi global"
nid; uji "$ID" 403 POST sesi "$PNG" '{"sesi":[{"id":1,"nama":"Subuh","jamMulai":"00:00","jamSelesai":"23:59","aktif":true}]}' "Penghuni mengubah sesi global"
nid; uji "$ID" 200 POST sesi-gedung "$FAS" '{"jamMulai":"19:00","jamSelesai":"21:00","aktif":true,"hari":[]}' "Fasil PJ mengatur jadwal absen malam gedungnya"
nid; uji "$ID" 200 POST sesi-gedung "$FAS" "{\"jamMulai\":\"19:00\",\"jamSelesai\":\"21:00\",\"aktif\":true,\"hari\":[{\"hari\":6,\"aktif\":false,\"jamMulai\":null,\"jamSelesai\":null},{\"hari\":7,\"aktif\":true,\"jamMulai\":\"20:00\",\"jamSelesai\":\"22:00\"}]}" "Fasil PJ mengatur jadwal per hari (Sabtu libur, Minggu jam khusus)"
echo "   DB: $(sql "SELECT GROUP_CONCAT(CONCAT(Hari,':',Aktif,':',IFNULL(Jam_mulai,'-')) ORDER BY Hari) FROM sesi_gedung_hari" 2>/dev/null || echo '(tabel per hari)')" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 400 POST sesi-gedung "$FAS" '{"jamMulai":"21:00","jamSelesai":"19:00","aktif":true,"hari":[]}' "Jam absen malam terbalik"
nid; uji "$ID" 403 POST sesi-gedung "$ADM" '{"jamMulai":"19:00","jamSelesai":"21:00","aktif":true,"hari":[]}' "Admin mengatur sesi-gedung (rancangan: hanya fasil PJ)"
nid; uji "$ID" 403 POST sesi-gedung "$PNG" '{"jamMulai":"19:00","jamSelesai":"21:00","aktif":true,"hari":[]}' "Penghuni mengatur sesi-gedung"
nid; uji "$ID" "200|201" POST libur "$ADM" "{\"tanggalMulai\":\"$LUSA\",\"tanggalSelesai\":\"$LUSA\",\"keterangan\":\"Libur Uji\"}" "Admin menambah hari libur"
LID=$(sql "SELECT Id_libur FROM hari_libur WHERE Keterangan='Libur Uji'")
nid; uji "$ID" 400 POST libur "$ADM" "{\"tanggalMulai\":\"$LUSA\",\"tanggalSelesai\":\"$BESOK\",\"keterangan\":\"Terbalik\"}" "Tanggal selesai sebelum tanggal mulai"
nid; uji "$ID" 400 POST libur "$ADM" "{\"tanggalMulai\":\"$LUSA\",\"tanggalSelesai\":\"$LUSA\",\"keterangan\":\"\"}" "Keterangan libur kosong"
nid; uji "$ID" 403 POST libur "$FAS" "{\"tanggalMulai\":\"$LUSA\",\"tanggalSelesai\":\"$LUSA\",\"keterangan\":\"Oleh Fasil\"}" "Fasil menambah hari libur"
nid; uji "$ID" 200 POST libur/update "$ADM" "{\"id\":$LID,\"tanggalMulai\":\"$LUSA\",\"tanggalSelesai\":\"$LUSA\",\"keterangan\":\"Libur Uji Diubah\"}" "Admin mengubah hari libur"
nid; uji "$ID" 403 POST libur/update "$FAS" "{\"id\":$LID,\"tanggalMulai\":\"$LUSA\",\"tanggalSelesai\":\"$LUSA\",\"keterangan\":\"Diubah Fasil\"}" "Fasil mengubah hari libur"
nid; uji "$ID" 403 POST libur/delete "$PNG" "{\"id\":$LID}" "Penghuni menghapus hari libur"
nid; uji "$ID" 200 POST libur/delete "$ADM" "{\"id\":$LID}" "Admin menghapus hari libur"
nid; uji "$ID" 404 POST libur/delete "$ADM" '{"id":99999}' "Menghapus libur yang tidak ada"
nid; uji "$ID" 200 POST mode-uji "$ADM" '{"abaikanJam":true,"abaikanRadius":false}' "Admin menyalakan Mode Uji"
nid; uji "$ID" 200 GET mode-uji "$PNG" "" "Penghuni membaca status Mode Uji"
nid; uji "$ID" 403 POST mode-uji "$FAS" '{"abaikanJam":true,"abaikanRadius":true}' "Fasil mengubah Mode Uji"
echo "   Mode uji di DB setelah permintaan fasil: $(sql "SELECT GROUP_CONCAT(CONCAT(Kunci,'=',Nilai)) FROM pengaturan WHERE Kunci LIKE 'uji%'")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 403 POST mode-uji "$PNG" '{"abaikanJam":true,"abaikanRadius":true}' "Penghuni mengubah Mode Uji"
echo "   Mode uji di DB setelah permintaan penghuni: $(sql "SELECT GROUP_CONCAT(CONCAT(Kunci,'=',Nilai)) FROM pengaturan WHERE Kunci LIKE 'uji%'")" | tee -a "$BUKTI/$LAST_ID.txt"
post "$ADM" mode-uji '{"abaikanJam":false,"abaikanRadius":false}'
nid; uji "$ID" 200 POST aturan-presensi "$ADM" '{"gpsAkurasiMaks":0,"batasTidakHadir":3,"pengingatMenit":15}' "BVA ambang akurasi 0 (pemeriksaan mati)"
nid; uji "$ID" 200 POST aturan-presensi "$ADM" '{"gpsAkurasiMaks":5000,"batasTidakHadir":3,"pengingatMenit":15}' "BVA ambang akurasi 5000 (batas atas)"
nid; uji "$ID" 400 POST aturan-presensi "$ADM" '{"gpsAkurasiMaks":5001,"batasTidakHadir":3,"pengingatMenit":15}' "BVA ambang akurasi 5001"
nid; uji "$ID" 400 POST aturan-presensi "$ADM" '{"gpsAkurasiMaks":-1,"batasTidakHadir":3,"pengingatMenit":15}' "BVA ambang akurasi -1"
nid; uji "$ID" 403 POST aturan-presensi "$FAS" '{"gpsAkurasiMaks":100,"batasTidakHadir":3,"pengingatMenit":15}' "Fasil mengubah aturan presensi"
post "$ADM" aturan-presensi '{"gpsAkurasiMaks":100,"batasTidakHadir":3,"pengingatMenit":15}'
nid; uji "$ID" 200 GET template-alasan "$FAS" "" "Fasil membaca template alasan"
nid; uji "$ID" 403 GET template-alasan "$PNG" "" "Penghuni membaca template alasan"
nid; uji "$ID" 200 POST template-alasan "$ADM" '{"daftar":[{"status":"Diterima","teks":"Wajah jelas"},{"status":"Ditolak","teks":"Wajah buram"}]}' "Admin menyimpan template alasan"
nid; uji "$ID" 400 POST template-alasan "$ADM" '{"daftar":[{"status":"Ditolak","teks":"ab"}]}' "BVA teks alasan 2 karakter"
nid; uji "$ID" 403 POST template-alasan "$FAS" '{"daftar":[{"status":"Ditolak","teks":"Oleh fasil"}]}' "Fasil menyimpan template alasan"

echo "== F3.2 Presensi foto + GPS (Subuh dibuka $(jam -30)–$(jam 30))"
malam 19:00 21:00
subuh "$(jam -30)" "$(jam 30)"
nid; uji "$ID" 200 POST presensi "${T[01]}" "$(pr Subuh $G1LAT $G1LNG)" "Presensi valid di titik gedung"
nid; uji "$ID" "400|409" POST presensi "${T[01]}" "$(pr Subuh $G1LAT $G1LNG)" "Presensi ganda pada sesi yang sama"
nid; uji "$ID" "400|403" POST presensi "${T[02]}" "$(pr Subuh "$(geser 101)" $G1LNG)" "BVA radius 100 m: berjarak 101 m"
nid; uji "$ID" 200 POST presensi "${T[02]}" "$(pr Subuh "$(geser 99)" $G1LNG)" "BVA radius 100 m: berjarak 99 m"
nid; uji "$ID" 400 POST presensi "${T[03]}" "$(printf '{"sesi":"Subuh","tanggal":"%s","fotoWajah":"%s"}' "$HARI_INI" "$FOTO" > "$TMP/pr.json"; echo "@$TMP/pr.json")" "Tanpa koordinat GPS"
nid; uji "$ID" 400 POST presensi "${T[03]}" "$(pr Subuh $G1LAT $G1LNG KOSONG)" "Tanpa foto wajah"
nid; uji "$ID" 400 POST presensi "${T[03]}" "$(pr Subuh $G1LAT $G1LNG "@$FIX/foto.gif")" "Foto GIF (bukan JPEG/PNG)"
nid; uji "$ID" 400 POST presensi "${T[03]}" "$(pr Subuh $G1LAT $G1LNG "data:image/jpeg;base64,$(base64 -w0 "$FIX/palsu.jpg")")" "Berkas teks berlabel JPEG"
nid; uji "$ID" "400|413" POST presensi "${T[03]}" "$(pr Subuh $G1LAT $G1LNG "@$FIX/foto_2_1mb.jpg")" "BVA foto 2,1 MB"
nid; uji "$ID" 200 POST presensi "${T[03]}" "$(pr Subuh $G1LAT $G1LNG "@$FIX/foto_1_9mb.jpg")" "BVA foto 1,9 MB"
nid; uji "$ID" 200 POST presensi "${T[04]}" "$(pr Subuh $G1LAT $G1LNG "@$FIX/foto.png")" "Foto PNG"
nid; uji "$ID" "400|404" POST presensi "${T[05]}" "$(pr Siang $G1LAT $G1LNG)" "Sesi yang tidak ada"
nid; uji "$ID" 400 POST presensi "${T[98]}" "$(pr Subuh $G1LAT $G1LNG)" "Penghuni tanpa kamar"
TK=$(token 2590000006 penghuni123); post "$ADM" penghuni/toggle-status '{"nim":"2590000006"}'
nid; uji "$ID" "401|403" POST presensi "$TK" "$(pr Subuh $G1LAT $G1LNG)" "Akun dinonaktifkan setelah login"
post "$ADM" penghuni/toggle-status '{"nim":"2590000006"}'
nid; uji "$ID" 200 POST presensi "${T[05]}" "$(pr Subuh $G1LAT $G1LNG "$FOTO" ',"nim":"2310933001"')" "Mengatasnamakan penghuni lain lewat body nim"
echo "   Tercatat atas nama: $(sql "SELECT GROUP_CONCAT(NIM) FROM presensi WHERE Tanggal='$HARI_INI' AND Sesi='Subuh' AND NIM IN ('2590000005','2310933001') AND Foto_wajah IS NOT NULL")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 POST presensi "${T[99]}" "$(pr Subuh $G2LAT $G2LNG)" "Penghuni Putra B presensi di titik gedungnya"
# sesi tidak aktif
subuh "$(jam -30)" "$(jam 30)" false
nid; uji "$ID" "400|403" POST presensi "${T[07]}" "$(pr Subuh $G1LAT $G1LNG)" "Sesi Subuh dinonaktifkan admin"
subuh "$(jam -30)" "$(jam 30)"
# hari libur
post "$ADM" libur "{\"tanggalMulai\":\"$HARI_INI\",\"tanggalSelesai\":\"$HARI_INI\",\"keterangan\":\"Libur Hari Ini Uji\"}"
nid; uji "$ID" "400|403" POST presensi "${T[07]}" "$(pr Subuh $G1LAT $G1LNG)" "Hari libur"
post "$ADM" libur/delete "{\"id\":$(sql "SELECT Id_libur FROM hari_libur WHERE Keterangan='Libur Hari Ini Uji'")}"
# jadwal sesi gedung: di luar jam & hari tanpa jadwal (Subuh dipindah sementara agar tidak tumpang tindih)
parkir_subuh
malam "$(jam 60)" "$(jam 90)"
nid; uji "$ID" "400|403" POST presensi "${T[07]}" "$(pr Malam $G1LAT $G1LNG)" "Di luar jam sesi gedungnya (absen malam dibuka $(jam 60))"
malam "$(jam -30)" "$(jam 30)" "[{\"hari\":$HARI_ISO,\"aktif\":false,\"jamMulai\":null,\"jamSelesai\":null}]"
nid; uji "$ID" "400|403" POST presensi "${T[07]}" "$(pr Malam $G1LAT $G1LNG)" "Hari tanpa jadwal sesi (hari ini dinonaktifkan di jadwal gedung)"
malam "$(jam -30)" "$(jam 30)"
nid; uji "$ID" 200 POST presensi "${T[07]}" "$(pr Malam $G1LAT $G1LNG)" "Absen malam dalam jam sesi gedungnya"
malam 19:00 21:00; subuh "$(jam -30)" "$(jam 30)"
# izin disetujui (rentang) & izin beberapa tanggal (berulang)
post "${T[08]}" izin "{\"nim\":\"-\",\"alasan\":\"Pulang kampung uji\",\"sesi\":null,\"tanggal\":\"$HARI_INI\",\"tanggalSelesai\":\"$HARI_INI\"}"
post "$FAS" izin/status "{\"id\":$(sql "SELECT Id_izin FROM izin WHERE NIM='2590000008' ORDER BY Id_izin DESC LIMIT 1"),\"status\":\"Disetujui\",\"approverNim\":\"-\",\"catatan\":\"ok\"}"
echo "   (persiapan) izin 2590000008: $(sql "SELECT CONCAT(Tanggal,'..',Tanggal_selesai,' ',Status_persetujuan) FROM izin WHERE NIM='2590000008'")"
nid; uji "$ID" "400|403" POST presensi "${T[08]}" "$(pr Subuh $G1LAT $G1LNG)" "Sedang izin yang disetujui (rentang hari ini)"
post "${T[09]}" izin "{\"nim\":\"-\",\"alasan\":\"Kuliah lapangan uji\",\"sesi\":null,\"tanggalList\":[\"$HARI_INI\",\"$LUSA\"]}"
for i in $(sql "SELECT Id_izin FROM izin WHERE NIM='2590000009'"); do post "$FAS" izin/status "{\"id\":$i,\"status\":\"Disetujui\",\"approverNim\":\"-\",\"catatan\":\"ok\"}"; done
echo "   (persiapan) izin 2590000009: $(sql "SELECT GROUP_CONCAT(CONCAT(Tanggal,'..',Tanggal_selesai,' ',Status_persetujuan)) FROM izin WHERE NIM='2590000009'")"
nid; uji "$ID" "400|403" POST presensi "${T[09]}" "$(pr Subuh $G1LAT $G1LNG)" "Sedang izin beberapa tanggal (izin berulang) yang disetujui"
# BVA jam sesi: dibuka HH:MM (≈05:00) – HH:MM+60
nid; subuh "$(jam 1)" "$(jam 61)"; uji "$ID" "400|403" POST presensi "${T[10]}" "$(pr Subuh $G1LAT $G1LNG)" "BVA jam: 1 menit sebelum sesi dibuka (setara 04:59)"
sampai_detik 57; subuh "$(jam 1)" "$(jam 61)"; sampai_detik 0 300000
nid; uji "$ID" 200 POST presensi "${T[10]}" "$(pr Subuh $G1LAT $G1LNG)" "BVA jam: tepat saat sesi dibuka (setara 05:00)"
sampai_detik 57; subuh "$(jam -59)" "$(jam 1)"; sampai_detik 0 300000
nid; uji "$ID" 200 POST presensi "${T[11]}" "$(pr Subuh $G1LAT $G1LNG)" "BVA jam: tepat saat sesi ditutup (setara 06:00)"
subuh "$(jam -61)" "$(jam -1)"
nid; uji "$ID" "400|403" POST presensi "${T[12]}" "$(pr Subuh $G1LAT $G1LNG)" "BVA jam: 1 menit setelah sesi ditutup (setara 06:01)"
nid; uji "$ID" 403 POST presensi "$FAS2" "$(pr Subuh $G2LAT $G2LNG)" "Fasil melakukan presensi penghuni"
subuh "$(jam -30)" "$(jam 30)"

echo "== F3.3 Deteksi lokasi palsu (radius gedung) — memakai absen malam yang dibuka sementara"
parkir_subuh; malam "$(jam -30)" "$(jam 30)"
nid; uji "$ID" "400|403" POST presensi "${T[15]}" "$(pr Malam 0 0)" "Koordinat palsu jauh dari asrama (0,0)"
nid; uji "$ID" 400 POST presensi "${T[15]}" "$(pr Malam 95 $G1LNG)" "Latitude tidak valid (95)"
nid; uji "$ID" 400 POST presensi "${T[16]}" "$(pr Malam "$(geser 50)" $G1LNG "$FOTO" ',"akurasi":150')" "Dalam radius (50 m) dengan akurasi 150 m (di atas ambang 100 m) — ditolak"
echo "   Baris presensi tersimpan: $(sql "SELECT COUNT(*) FROM presensi WHERE NIM='2590000016' AND Tanggal='$HARI_INI' AND Sesi='Malam'") (harus 0)" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 POST presensi "${T[16]}" "$(pr Malam "$(geser 50)" $G1LNG "$FOTO" ',"akurasi":100')" "Dalam radius (50 m) dengan akurasi tepat 100 m (= ambang) — diterima"

malam 19:00 21:00; subuh "$(jam -30)" "$(jam 30)"
echo "== F3.4 Penghuni melihat presensi & riwayat"
nid; uji "$ID" 200 GET presensi "${T[01]}" "" "Penghuni hanya melihat presensinya sendiri"
echo "   NIM dalam respons: $(ambil 'implode(",",array_unique(array_column($j["data"]??$j,"nim")))')" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 GET presensi/riwayat-ditolak "${T[01]}" "" "Penghuni membuka riwayat absen ditolak"
for s in dashboard riwayat; do nid; node "$DIR_UJI/ui-modul3.js" "$s" "$ID" >/dev/null; tail -1 "$HASIL/$MODUL.tsv" | cut -f1,4,5; done

echo "== F3.5 Koreksi presensi"
kr() { echo "{\"nim\":\"$1\",\"tanggal\":\"${2:-$HARI_INI}\",\"sesi\":\"Subuh\",\"status\":\"$3\",\"keterangan\":\"$4\",\"korektorNim\":\"${5:--}\"}"; }
nid; uji "$ID" 200 POST presensi/koreksi "$FAS" "$(kr 2590000013 "" Izin 'Sakit, surat menyusul' 2310936002)" "Fasil PJ mengoreksi menjadi Izin (body korektorNim fasil lain)"
echo "   DB: $(sql "SELECT CONCAT(Status,' oleh ',IFNULL(Dikoreksi_oleh,'-')) FROM presensi WHERE NIM='2590000013' AND Tanggal='$HARI_INI' AND Sesi='Subuh'")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 400 POST presensi/koreksi "$FAS" "$(kr 2590000013 "" Hadir '')" "Keterangan kosong"
nid; uji "$ID" 400 POST presensi/koreksi "$FAS" "$(kr 2590000013 "" Libur 'x')" "Status di luar Hadir/Izin/Tidak Hadir"
nid; uji "$ID" 400 POST presensi/koreksi "$FAS" "$(kr 2590000013 "$BESOK" Hadir 'x')" "Tanggal mendatang"
nid; uji "$ID" 403 POST presensi/koreksi "$FAS2" "$(kr 2590000013 "" Hadir 'x')" "Fasil bukan PJ gedung penghuni"
nid; uji "$ID" 403 POST presensi/koreksi "${T[14]}" "$(kr 2590000014 "" Hadir 'koreksi sendiri')" "Penghuni mengoreksi presensinya sendiri"
nid; uji "$ID" 200 POST presensi/koreksi "$FAS" "$(kr 2590000013 "" 'Tidak Hadir' 'Tidak ada surat')" "Koreksi menjadi Tidak Hadir"

echo "== F3.6 Validasi foto presensi"
pid() { sql "SELECT Id_presensi FROM presensi WHERE NIM='$1' AND Tanggal='$HARI_INI' AND Sesi='${2:-Subuh}'"; }
P1=$(pid 2590000001); P2=$(pid 2590000002); P3=$(pid 2590000003); P4=$(pid 2590000004); PB=$(pid 2590000099)
nid; uji "$ID" 400 POST presensi/validasi-foto "$FAS" "{\"id\":$P1,\"status\":\"Ditolak\",\"catatan\":\"\"}" "Tolak tanpa alasan"
nid; uji "$ID" 403 POST presensi/validasi-foto "$FAS2" "{\"id\":$P1,\"status\":\"Diterima\",\"catatan\":\"\"}" "Fasil bukan PJ gedung"
nid; uji "$ID" 403 POST presensi/validasi-foto "${T[01]}" "{\"id\":$P1,\"status\":\"Diterima\",\"catatan\":\"\"}" "Penghuni memvalidasi"
nid; uji "$ID" 400 POST presensi/validasi-foto "$FAS" "{\"id\":$P1,\"status\":\"Mungkin\",\"catatan\":\"x\"}" "Status tidak valid"
nid; uji "$ID" 200 POST presensi/validasi-foto "$FAS" "{\"id\":$P1,\"status\":\"Ditolak\",\"catatan\":\"Wajah buram\"}" "Tolak dengan alasan"
echo "   DB: $(sql "SELECT CONCAT(Status,'/',Status_foto,'/',Catatan_validasi) FROM presensi WHERE Id_presensi=$P1")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 POST presensi/validasi-foto "$FAS" "{\"id\":$P2,\"status\":\"Diterima\",\"catatan\":\"\"}" "Terima foto"
nid; uji "$ID" "400|409" POST presensi/validasi-foto "$FAS" "{\"id\":$P2,\"status\":\"Ditolak\",\"catatan\":\"ubah\"}" "Validasi ulang foto yang sudah diputuskan"
nid; uji "$ID" "200|400|403" POST presensi/validasi-foto-massal "$FAS" "{\"ids\":[$P3,$PB]}" "Massal: memuat presensi gedung lain (presensi gedung lain harus ditolak)"
SP3=$(sql "SELECT Status_foto FROM presensi WHERE Id_presensi=$P3"); SPB=$(sql "SELECT Status_foto FROM presensi WHERE Id_presensi=$PB")
echo "   Status foto setelahnya: P3 (gedungnya)=$SP3 PB (gedung lain)=$SPB" | tee -a "$BUKTI/$LAST_ID.txt"
# Penilaian: presensi gedung lain tidak boleh berubah dari Menunggu
[ "$SPB" != Menunggu ] && sed -i "\$s/	Berhasil	/	Gagal	/" "$HASIL/$MODUL.tsv"
nid; uji "$ID" 200 POST presensi/validasi-foto-massal "$FAS" "{\"ids\":[$P3,$P4]}" "Massal: semua presensi gedungnya"
echo "   Status foto: P3=$(sql "SELECT Status_foto FROM presensi WHERE Id_presensi=$P3") P4=$(sql "SELECT Status_foto FROM presensi WHERE Id_presensi=$P4")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 400 POST presensi/validasi-foto-massal "$FAS" '{"ids":[]}' "Massal: daftar kosong"
nid; uji "$ID" 403 POST presensi/validasi-foto-massal "${T[01]}" "{\"ids\":[$P3]}" "Massal oleh penghuni"

echo "== F3.7 Tidak Hadir otomatis (php spark presensi:tandai-alpa)"
subuh "$(jam -60)" "$(jam -1)"
HADIR_SEB=$(sql "SELECT GROUP_CONCAT(CONCAT(NIM,':',Status) ORDER BY NIM) FROM presensi WHERE Tanggal='$HARI_INI' AND Sesi='Subuh' AND Foto_wajah IS NOT NULL")
FOTO_SEB=$(sql "SELECT COUNT(*) FROM presensi WHERE Tanggal='$HARI_INI' AND Foto_wajah IS NOT NULL")
post "$ADM" libur "{\"tanggalMulai\":\"$HARI_INI\",\"tanggalSelesai\":\"$HARI_INI\",\"keterangan\":\"Libur Command Uji\"}"
N0=$(sql "SELECT COUNT(*) FROM presensi WHERE Tanggal='$HARI_INI'")
O0=$(cd "$BACKEND_UJI" && php spark presensi:tandai-alpa --tanggal=$HARI_INI 2>&1 | tail -4 | tr '\n' ' ')
N1=$(sql "SELECT COUNT(*) FROM presensi WHERE Tanggal='$HARI_INI'")
AUTO1=$(sql "SELECT COUNT(*) FROM presensi WHERE Tanggal='$HARI_INI' AND Status='Tidak Hadir' AND Foto_wajah IS NULL AND Dikoreksi_oleh IS NULL")
FOTO1=$(sql "SELECT COUNT(*) FROM presensi WHERE Tanggal='$HARI_INI' AND Foto_wajah IS NOT NULL")
nid; st=Gagal; [ "$AUTO1" = 0 ] && [ "$FOTO1" = "$FOTO_SEB" ] && st=Berhasil
{ echo "ID: $ID"; echo "Perintah: php spark presensi:tandai-alpa --tanggal=$HARI_INI (tanggal ditetapkan libur)"; echo "Keluaran: $O0"; echo "Baris presensi hari ini: sebelum=$N0 sesudah=$N1"; echo "Baris Tidak Hadir otomatis (bukan koreksi fasil) setelah perintah: $AUTO1; presensi berfoto: $FOTO1 (sebelumnya $FOTO_SEB)"; } > "$BUKTI/$ID.txt"
catat "$ID" "Hari libur dilewati: tidak ada Tidak Hadir otomatis, presensi berfoto utuh" "Tidak Hadir otomatis=$AUTO1; berfoto=$FOTO1" "$st" "$O0"
post "$ADM" libur/delete "{\"id\":$(sql "SELECT Id_libur FROM hari_libur WHERE Keterangan='Libur Command Uji'")}"
O1=$(cd "$BACKEND_UJI" && php spark presensi:tandai-alpa --tanggal=$HARI_INI 2>&1 | tail -4 | tr '\n' ' ')
TANPA=$(sql "SELECT COUNT(*) FROM user u JOIN kamar k ON k.Nomor_kamar=u.Nomor_kamar WHERE u.Role='Mahasiswa' AND u.Status_aktif='Aktif' AND NOT EXISTS (SELECT 1 FROM presensi p WHERE p.NIM=u.NIM AND p.Tanggal='$HARI_INI' AND p.Sesi='Subuh')")
TH=$(sql "SELECT COUNT(*) FROM presensi WHERE Tanggal='$HARI_INI' AND Sesi='Subuh' AND Status='Tidak Hadir' AND Foto_wajah IS NULL")
nid; st=Gagal; [ "$TANPA" = 0 ] && st=Berhasil
{ echo "ID: $ID"; echo "Perintah: php spark presensi:tandai-alpa --tanggal=$HARI_INI"; echo "Keluaran: $O1"; echo "Penghuni aktif berkamar yang belum punya baris Subuh: $TANPA; baris Tidak Hadir otomatis Subuh: $TH"; } > "$BUKTI/$ID.txt"
catat "$ID" "Semua penghuni aktif berkamar yang tidak presensi tercatat" "belum tercatat=$TANPA; Tidak Hadir otomatis=$TH" "$st" "$O1"
NIZ=$(sql "SELECT CONCAT(IFNULL(MAX(Status),'(tidak ada baris)')) FROM presensi WHERE NIM IN ('2590000008','2590000009') AND Tanggal='$HARI_INI' AND Sesi='Subuh' AND Status='Tidak Hadir'")
nid; st=Gagal; [ "$NIZ" = "(tidak ada baris)" ] && st=Berhasil
{ echo "ID: $ID"; echo "Penghuni berizin disetujui (2590000008 rentang, 2590000009 beberapa tanggal) tidak dicatat Tidak Hadir"; echo "Status Tidak Hadir mereka: $NIZ"; echo "Seluruh baris mereka: $(sql "SELECT GROUP_CONCAT(CONCAT(NIM,':',Status)) FROM presensi WHERE NIM IN ('2590000008','2590000009') AND Tanggal='$HARI_INI' AND Sesi='Subuh'")"; } > "$BUKTI/$ID.txt"
catat "$ID" "Penghuni berizin tidak dicatat Tidak Hadir" "$NIZ" "$st" "izin dilewati"
NNA=$(sql "SELECT COUNT(*) FROM presensi p JOIN user u ON u.NIM=p.NIM WHERE p.Tanggal='$HARI_INI' AND p.Status='Tidak Hadir' AND p.Foto_wajah IS NULL AND (u.Status_aktif<>'Aktif' OR u.Role<>'Mahasiswa' OR u.Nomor_kamar IS NULL)")
nid; st=Gagal; [ "$NNA" = 0 ] && st=Berhasil
{ echo "ID: $ID"; echo "Akun nonaktif, fasil/admin, dan penghuni tanpa kamar tidak dicatat"; echo "Jumlah baris Tidak Hadir otomatis untuk akun tersebut: $NNA"; } > "$BUKTI/$ID.txt"
catat "$ID" "Nonaktif, non-penghuni & tanpa kamar dilewati" "$NNA baris" "$st" "dilewati"
HADIR_SES=$(sql "SELECT GROUP_CONCAT(CONCAT(NIM,':',Status) ORDER BY NIM) FROM presensi WHERE Tanggal='$HARI_INI' AND Sesi='Subuh' AND Foto_wajah IS NOT NULL")
nid; st=Gagal; [ "$HADIR_SEB" = "$HADIR_SES" ] && st=Berhasil
{ echo "ID: $ID"; echo "Presensi berfoto yang sudah ada tidak ditimpa"; echo "Sebelum: $HADIR_SEB"; echo "Sesudah: $HADIR_SES"; } > "$BUKTI/$ID.txt"
catat "$ID" "Presensi yang sudah ada tidak ditimpa" "$( [ $st = Berhasil ] && echo sama || echo berbeda)" "$st" "tidak ditimpa"
N2=$(sql "SELECT COUNT(*) FROM presensi WHERE Tanggal='$HARI_INI'")
O2=$(cd "$BACKEND_UJI" && php spark presensi:tandai-alpa --tanggal=$HARI_INI 2>&1 | tail -4 | tr '\n' ' ')
N3=$(sql "SELECT COUNT(*) FROM presensi WHERE Tanggal='$HARI_INI'")
nid; st=Gagal; [ "$N2" = "$N3" ] && st=Berhasil
{ echo "ID: $ID"; echo "Perintah dijalankan ulang"; echo "Keluaran: $O2"; echo "Baris presensi hari ini: sebelum=$N2 sesudah=$N3"; } > "$BUKTI/$ID.txt"
catat "$ID" "Tidak ada baris ganda bila diulang" "sebelum=$N2 sesudah=$N3" "$st" "$O2"

echo "== F3.8 Akses foto presensi"
NF=$(sql "SELECT Foto_wajah FROM presensi WHERE Id_presensi=$P2")
nid; uji "$ID" 200 GET "presensi/foto/$NF" "$FAS" "" "Fasil membuka foto presensi (login)"
nid; uji "$ID" 401 GET "presensi/foto/$NF" "" "" "Membuka foto presensi tanpa login"
nid; uji "$ID" 404 GET "presensi/foto/tidak_ada.jpg" "$FAS" "" "Nama berkas tidak ada"
nid; uji "$ID" 404 GET "presensi/foto/..%2F..%2F.env" "$FAS" "" "Path traversal"
nid; uji "$ID" 404 GET "presensi/foto/foto.php" "$FAS" "" "Ekstensi tidak diizinkan"

echo "== F3.9 Pengingat sebelum sesi ditutup (UI)"
subuh "$(jam -30)" "$(jam 10)"
post "$ADM" penghuni '{"nim":"2590000097","nama":"Penghuni Pengingat","jenisKelamin":"L","nomorKamar":"402-PA"}'
nid; node "$DIR_UJI/ui-modul3.js" pengingat "$ID" >/dev/null; tail -1 "$HASIL/$MODUL.tsv" | cut -f1,4,5
subuh "$(jam -60)" "$(jam -1)"

echo "== F3.10 Peringatan penghuni sering tidak hadir (UI)"
post "$ADM" aturan-presensi '{"gpsAkurasiMaks":100,"batasTidakHadir":1,"pengingatMenit":15}'
nid; node "$DIR_UJI/ui-modul3.js" sering-alpa "$ID" >/dev/null; tail -1 "$HASIL/$MODUL.tsv" | cut -f1,4,5
post "$ADM" aturan-presensi '{"gpsAkurasiMaks":100,"batasTidakHadir":3,"pengingatMenit":15}'
