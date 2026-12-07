#!/usr/bin/env bash
# Pengujian alur lintas modul E1–E5. Setiap langkah alur = satu skenario BB-E-xx.
source "$(dirname "$0")/lib.sh"
MODUL=alur; PREFIX=E; N_ID=0; : > "$HASIL/$MODUL.tsv"

ADM=$(token admin admin123); FAS=$(token 2310936001 fasil123); FAS2=$(token 2310936002 fasil123)
HARI_INI=$(date +%F); MULAI_UJI=$(date '+%F %T')
G1LAT=-0.9144880; G1LNG=100.4665420
FOTO=$(data_url "$FIX/foto.jpg")
jam() { date -d "$1 min" +%H:%M; }
post() { curl -s -o /dev/null -X POST -H "Authorization: Bearer $1" -H "Content-Type: application/json" --data-binary "$3" "$BASE/$2"; }
pr() { printf '{"sesi":"%s","tanggal":"%s","latitude":%s,"longitude":%s,"akurasi":10,"fotoWajah":"%s"}' "$1" "$HARI_INI" "$G1LAT" "$G1LNG" "$FOTO" > "$TMP/pr.json"; echo "@$TMP/pr.json"; }
cmd_alpa() { (cd "$BACKEND_UJI" && php spark presensi:tandai-alpa --tanggal="$HARI_INI" 2>&1 | tail -4 | tr '\n' ' '); }

echo "== Persiapan"
post "$ADM" kamar/add '{"nomorKamar":"401-PA","lantai":4,"kapasitas":10,"idGedung":1}'
for n in 1 2 3; do post "$ADM" penghuni "{\"nim\":\"260000000$n\",\"nama\":\"Penghuni Alur $n\",\"jenisKelamin\":\"L\",\"nomorKamar\":\"401-PA\"}"; done
post "$ADM" sesi "{\"sesi\":[{\"id\":1,\"nama\":\"Subuh\",\"jamMulai\":\"$(jam -30)\",\"jamSelesai\":\"$(jam 30)\",\"aktif\":true}]}"
echo "   Penghuni alur: $(sql "SELECT GROUP_CONCAT(CONCAT(NIM,'@',Nomor_kamar)) FROM user WHERE NIM LIKE '260000000%'"); Subuh: $(sql "SELECT CONCAT(Jam_mulai,'-',Jam_selesai) FROM sesi WHERE Id_sesi=1")"
U1=$(token 2600000001 penghuni123); U2=$(token 2600000002 penghuni123); U3=$(token 2600000003 penghuni123)

echo "== E1 Izin → disetujui → presensi ditolak → auto Tidak Hadir → riwayat Izin"
nid; uji "$ID" "200|201" POST izin "$U1" "{\"alasan\":\"Sakit (alur E1)\",\"sesi\":\"Subuh\",\"tanggal\":\"$HARI_INI\",\"tanggalSelesai\":\"$HARI_INI\"}" "E1-1 Penghuni mengajukan izin sesi Subuh hari ini"
IZ=$(sql "SELECT Id_izin FROM izin WHERE NIM='2600000001' ORDER BY Id_izin DESC LIMIT 1")
nid; uji "$ID" 200 POST izin/status "$FAS" "{\"id\":$IZ,\"status\":\"Disetujui\",\"catatan\":\"Lekas sembuh\"}" "E1-2 Fasil PJ menyetujui izin"
nid; uji "$ID" "400|403" POST presensi "$U1" "$(pr Subuh)" "E1-3 Penghuni berizin mencoba presensi sesi Subuh"
echo "== E2 (langkah 1–3) Nonaktifkan penghuni → tidak bisa login/presensi — dijalankan sebelum command agar satu kali penandaan mencakup E1 & E2"
N_ID=5
nid; uji "$ID" 200 POST penghuni/toggle-status "$ADM" '{"nim":"2600000002"}' "E2-1 Admin menonaktifkan penghuni"
echo "   Status: $(sql "SELECT Status_aktif FROM user WHERE NIM='2600000002'")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" "401|403" POST auth/login "" '{"nim":"2600000002","password":"penghuni123"}' "E2-2 Penghuni nonaktif mencoba login"
nid; uji "$ID" "401|403" POST presensi "$U2" "$(pr Subuh)" "E2-3 Presensi memakai token lama setelah dinonaktifkan"
N_ID=3
post "$ADM" sesi "{\"sesi\":[{\"id\":1,\"nama\":\"Subuh\",\"jamMulai\":\"$(jam -60)\",\"jamSelesai\":\"$(jam -1)\",\"aktif\":true}]}"
OUT=$(cmd_alpa); OUT_CMD="$OUT"
ROW=$(sql "SELECT IFNULL(GROUP_CONCAT(Status),'(tidak ada baris)') FROM presensi WHERE NIM='2600000001' AND Tanggal='$HARI_INI' AND Sesi='Subuh'")
nid; st=Gagal; [ "$ROW" != "Tidak Hadir" ] && st=Berhasil
{ echo "ID: $ID"; echo "E1-4 Sesi Subuh ditutup, lalu: php spark presensi:tandai-alpa --tanggal=$HARI_INI"; echo "Keluaran: $OUT"; echo "Baris presensi Subuh 2600000001: $ROW"; } > "$BUKTI/$ID.txt"
catat "$ID" "Penghuni berizin tidak dicatat Tidak Hadir" "$ROW" "$st" "E1-4 auto Tidak Hadir melewati penghuni berizin"
nid; node "$DIR_UJI/ui-alur.js" riwayat-izin "$ID" >/dev/null; tail -1 "$HASIL/$MODUL.tsv" | cut -f1,4,5

N_ID=8
ROW=$(sql "SELECT IFNULL(GROUP_CONCAT(Status),'(tidak ada baris)') FROM presensi WHERE NIM='2600000002' AND Tanggal='$HARI_INI'")
nid; st=Gagal; [ "$ROW" = "(tidak ada baris)" ] && st=Berhasil
{ echo "ID: $ID"; echo "E2-4 Hasil php spark presensi:tandai-alpa --tanggal=$HARI_INI (dijalankan pada langkah BB-E-04, setelah akun dinonaktifkan)"; echo "Keluaran: $OUT_CMD"; echo "Baris presensi 2600000002 hari ini: $ROW"; } > "$BUKTI/$ID.txt"
catat "$ID" "Penghuni nonaktif tidak dicatat Tidak Hadir" "$ROW" "$st" "E2-4 auto Tidak Hadir melewati akun nonaktif"
N_ID=9
echo "== E3 Pindah gedung → koreksi hanya oleh PJ gedung baru"
upd() { echo "{\"nim\":\"2600000003\",\"nimBaru\":\"2600000003\",\"nama\":\"Penghuni Alur 3\",\"role\":\"penghuni\",\"statusAktif\":true,\"nomorKamar\":$1,\"jenisKelamin\":\"L\"}"; }
nid; uji "$ID" 200 POST penghuni/update "$ADM" "$(upd null)" "E3-1 Admin mengeluarkan penghuni dari kamar 401-PA (Putra A)"
nid; uji "$ID" 200 POST penghuni/update "$ADM" "$(upd '"102-PB"')" "E3-2 Admin menempatkan penghuni ke kamar 102-PB (Putra B)"
echo "   Kamar/gedung sekarang: $(sql "SELECT CONCAT(u.Nomor_kamar,' / ',g.Nama) FROM user u JOIN kamar k ON k.Nomor_kamar=u.Nomor_kamar JOIN gedung g ON g.Id_Gedung=k.Id_Gedung WHERE u.NIM='2600000003'")" | tee -a "$BUKTI/$LAST_ID.txt"
KR='{"nim":"2600000003","tanggal":"'$HARI_INI'","sesi":"Subuh","status":"Izin","keterangan":"Koreksi alur E3","korektorNim":"-"}'
nid; uji "$ID" 403 POST presensi/koreksi "$FAS" "$KR" "E3-3 Koreksi oleh PJ gedung lama (Putra A)"
nid; uji "$ID" 200 POST presensi/koreksi "$FAS2" "$KR" "E3-4 Koreksi oleh PJ gedung baru (Putra B)"
echo "   DB: $(sql "SELECT CONCAT(Status,' oleh ',Dikoreksi_oleh) FROM presensi WHERE NIM='2600000003' AND Tanggal='$HARI_INI' AND Sesi='Subuh'")" | tee -a "$BUKTI/$LAST_ID.txt"

echo "== E4 Event: dibuat fasil → dilihat penghuni → absen → validasi → rekap"
EV="{\"judul\":\"Event Alur E4\",\"deskripsi\":\"Alur lintas modul\",\"tipe\":\"gedung\",\"idGedung\":1,\"tanggal\":\"$HARI_INI\",\"jamMulai\":\"00:01\",\"jamSelesai\":\"23:58\",\"lokasi\":\"Aula\",\"latitude\":$G1LAT,\"longitude\":$G1LNG,\"radiusMeter\":100}"
nid; uji "$ID" "200|201" POST event/add "$FAS" "$EV" "E4-1 Fasil membuat event gedung"
E=$(sql "SELECT id FROM event WHERE judul='Event Alur E4'")
nid; uji "$ID" 200 GET event "$U1" "" "E4-2 Penghuni gedung melihat event"
grep -q "Event Alur E4" "$LAST_BODY" && echo "   Event tampil di daftar penghuni" | tee -a "$BUKTI/$LAST_ID.txt" || { echo "   !! Event tidak tampil" | tee -a "$BUKTI/$LAST_ID.txt"; sed -i "\$s/\tBerhasil\t/\tGagal\t/" "$HASIL/$MODUL.tsv"; }
printf '{"idEvent":%s,"latitude":%s,"longitude":%s,"foto":"%s"}' "$E" "$G1LAT" "$G1LNG" "$FOTO" > "$TMP/ab.json"
nid; uji "$ID" 200 POST event/absen "$U1" "@$TMP/ab.json" "E4-3 Penghuni absen event"
PE=$(sql "SELECT id FROM presensi_event WHERE id_event=$E AND nim='2600000001'")
nid; uji "$ID" 200 POST event/validasi-foto "$FAS" "{\"id\":$PE,\"status\":\"Diterima\",\"catatan\":\"\"}" "E4-4 Fasil menerima foto absen event"
nid; uji "$ID" 200 GET "event/rekap/$E" "$FAS" "" "E4-5 Rekap event ter-update"
R=$(php -r '$j=json_decode(file_get_contents($argv[1]),true); $d=$j["data"]??$j; $p=array_values(array_filter($d["peserta"],fn($x)=>$x["nim"]=="2600000001"))[0]??[]; echo "hadir=".$d["statistik"]["hadir"]." status=".($p["status"]??"-")." foto=".($p["statusFoto"]??"-");' "$LAST_BODY")
echo "   $R" | tee -a "$BUKTI/$LAST_ID.txt"
[[ "$R" == *"hadir=1 status=Hadir foto=Diterima"* ]] || sed -i "\$s/\tBerhasil\t/\tGagal\t/" "$HASIL/$MODUL.tsv"

echo "== E5 Jejak log aktivitas untuk aksi tulis E1–E4"
cek() { # cek LABEL "rute:nim ..."
  local label="$1"; shift; local hasil=() kurang=0
  for x in "$@"; do
    local rute="${x%%:*}" nim="${x##*:}"
    local b; b=$(sql "SELECT CONCAT(Waktu,' | ',NIM,' | ',Aksi,' | ',Rute,' | ',Status) FROM log_aktivitas WHERE Rute='POST /$rute' AND NIM='$nim' AND Waktu >= '$MULAI_UJI' ORDER BY Id_log DESC LIMIT 1")
    [ -z "$b" ] && { kurang=$((kurang+1)); b="(tidak ditemukan) $rute oleh $nim"; }
    hasil+=("$b")
  done
  nid; local st=Gagal; [ $kurang = 0 ] && st=Berhasil
  { echo "ID: $ID"; echo "Jejak log $label (sejak $MULAI_UJI)"; printf '%s\n' "${hasil[@]}"; } > "$BUKTI/$ID.txt"
  catat "$ID" "Semua aksi tulis $label tercatat (siapa, apa, kapan)" "$(( $# - kurang ))/$# aksi tercatat" "$st" "$label"
}
cek "E1" "api/izin:2600000001" "api/izin/status:2310936001"
cek "E2" "api/penghuni/toggle-status:admin"
cek "E3" "api/penghuni/update:admin" "api/presensi/koreksi:2310936002"
cek "E4" "api/event/add:2310936001" "api/event/absen:2600000001" "api/event/validasi-foto:2310936001"
post "$ADM" sesi '{"sesi":[{"id":1,"nama":"Subuh","jamMulai":"04:00","jamSelesai":"06:00","aktif":true}]}'
sort -t- -k3 -n "$HASIL/$MODUL.tsv" -o "$HASIL/$MODUL.tsv"
