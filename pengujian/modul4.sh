#!/usr/bin/env bash
# Modul 4 — Izin, Notifikasi, Laporan & Log (API). Skenario UI (F4.7–F4.12) dijalankan oleh ui-modul4.js
source "$(dirname "$0")/lib.sh"
MODUL=modul4; PREFIX=M4; N_ID=0; : > "$HASIL/$MODUL.tsv"

ADM=$(token admin admin123); FAS=$(token 2310936001 fasil123); FAS2=$(token 2310936002 fasil123)
P1=$(token 2310933001 penghuni123); P2=$(token 2310933002 penghuni123); P3=$(token 2310933003 penghuni123); P4=$(token 2310933004 penghuni123); PB=$(token 2310933005 penghuni123)
tgl() { date -d "+$1 day" +%F; }
iz() { # iz DARI SAMPAI [SESI|null] [BUKTI_DATAURL] [EKSTRA]
  local s="${3:-null}"; [ "$s" != null ] && s="\"$s\""
  local b="null"; [ -n "${4:-}" ] && b="\"$4\""
  printf '{"nim":"-","alasan":"Keperluan keluarga (uji)","sesi":%s,"tanggal":"%s","tanggalSelesai":"%s","buktiFile":%s%s}' "$s" "$1" "$2" "$b" "${5:-}" > "$TMP/iz.json"; echo "@$TMP/iz.json"
}
izid() { sql "SELECT Id_izin FROM izin WHERE NIM='$1' ORDER BY Id_izin DESC LIMIT 1"; }

echo "== F4.1 Ajukan izin"
nid; uji "$ID" "200|201" POST izin "$P1" "$(iz "$(tgl 1)" "$(tgl 2)")" "Izin rentang 2 hari, semua sesi"
nid; uji "$ID" "200|201" POST izin "$P1" "$(iz "$(tgl 5)" "$(tgl 5)" Subuh)" "Izin satu sesi (Subuh)"
nid; uji "$ID" "200|201" POST izin "$P1" "$(printf '{"nim":"-","alasan":"Praktikum lapangan","sesi":null,"tanggalList":["%s","%s"]}' "$(tgl 8)" "$(tgl 10)" > "$TMP/iz.json"; echo "@$TMP/iz.json")" "Izin beberapa tanggal (berulang)"
echo "   Baris izin 2310933001: $(sql "SELECT GROUP_CONCAT(CONCAT(Tanggal,'..',Tanggal_selesai,'/',IFNULL(Sesi,'semua')) ORDER BY Tanggal) FROM izin WHERE NIM='2310933001'")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 400 POST izin "$P2" "$(iz "$(tgl 3)" "$(tgl 2)")" "Tanggal selesai sebelum tanggal mulai"
nid; uji "$ID" "200|201" POST izin "$P2" "$(iz "$(tgl 3)" "$(tgl 3)")" "BVA: tanggal selesai = tanggal mulai"
nid; uji "$ID" 400 POST izin "$P2" "$(printf '{"nim":"-","alasan":"","sesi":null,"tanggal":"%s","tanggalSelesai":"%s"}' "$(tgl 6)" "$(tgl 6)" > "$TMP/iz.json"; echo "@$TMP/iz.json")" "Alasan kosong"
nid; uji "$ID" 400 POST izin "$P2" "$(printf '{"nim":"-","alasan":"Tanpa tanggal","sesi":null}' > "$TMP/iz.json"; echo "@$TMP/iz.json")" "Tanggal kosong"
nid; uji "$ID" "400|404" POST izin "$P2" "$(iz "$(tgl 7)" "$(tgl 7)" Siang)" "Sesi yang tidak ada"
nid; uji "$ID" 403 POST izin "$FAS" "$(iz "$(tgl 1)" "$(tgl 1)")" "Fasil mengajukan izin"
nid; uji "$ID" "200|201" POST izin "$P3" "$(iz "$(tgl 4)" "$(tgl 4)" null "" ',"nim":"2310933004"')" "Mengatasnamakan penghuni lain lewat body nim"
echo "   Izin tanggal $(tgl 4) tercatat atas nama: $(sql "SELECT GROUP_CONCAT(NIM) FROM izin WHERE Tanggal='$(tgl 4)'")" | tee -a "$BUKTI/$LAST_ID.txt"

echo "== F4.2 Bukti izin"
nid; uji "$ID" "200|201" POST izin "$P2" "$(iz "$(tgl 11)" "$(tgl 11)" null "$(data_url "$FIX/bukti.pdf")")" "Bukti PDF"
BUKTI_PDF=$(sql "SELECT File_bukti FROM izin WHERE NIM='2310933002' AND Tanggal='$(tgl 11)'"); echo "   Berkas tersimpan: $BUKTI_PDF" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" "200|201" POST izin "$P2" "$(iz "$(tgl 12)" "$(tgl 12)" null "$(data_url "$FIX/foto.jpg")")" "Bukti JPG"
nid; uji "$ID" "200|201" POST izin "$P2" "$(iz "$(tgl 13)" "$(tgl 13)" null "$(data_url "$FIX/foto.png")")" "Bukti PNG"
nid; uji "$ID" "200|201" POST izin "$P2" "$(iz "$(tgl 14)" "$(tgl 14)" null "$(data_url "$FIX/foto_1_9mb.jpg")")" "BVA bukti 1,9 MB"
nid; uji "$ID" "400|413" POST izin "$P2" "$(iz "$(tgl 15)" "$(tgl 15)" null "$(data_url "$FIX/foto_2_1mb.jpg")")" "BVA bukti 2,1 MB"
nid; uji "$ID" 400 POST izin "$P2" "$(iz "$(tgl 16)" "$(tgl 16)" null "data:text/plain;base64,$(base64 -w0 "$FIX/teks.txt")")" "Bukti berkas teks"
nid; uji "$ID" 400 POST izin "$P2" "$(iz "$(tgl 17)" "$(tgl 17)" null "$(data_url "$FIX/foto.gif")")" "Bukti GIF"
nid; uji "$ID" 400 POST izin "$P2" "$(iz "$(tgl 18)" "$(tgl 18)" null "data:application/pdf;base64,$(base64 -w0 "$FIX/palsu.jpg")")" "Berkas teks berlabel PDF"
echo "   Izin tanggal 15–18 yang tersimpan: $(sql "SELECT COUNT(*) FROM izin WHERE NIM='2310933002' AND Tanggal BETWEEN '$(tgl 15)' AND '$(tgl 18)'")" | tee -a "$BUKTI/$LAST_ID.txt"

echo "== F4.3 Membuka bukti izin"
nid; uji "$ID" 200 GET "izin/bukti/$BUKTI_PDF" "$FAS" "" "Fasil PJ gedung pemohon"
nid; uji "$ID" 200 GET "izin/bukti/$BUKTI_PDF" "$ADM" "" "Admin"
nid; uji "$ID" 200 GET "izin/bukti/$BUKTI_PDF" "$P2" "" "Penghuni pemilik izin"
nid; uji "$ID" "403|404" GET "izin/bukti/$BUKTI_PDF" "$P1" "" "Penghuni lain (satu gedung)"
nid; uji "$ID" "403|404" GET "izin/bukti/$BUKTI_PDF" "$FAS2" "" "Fasil gedung lain"
nid; uji "$ID" 401 GET "izin/bukti/$BUKTI_PDF" "" "" "Tanpa login"
nid; uji "$ID" 404 GET "izin/bukti/..%2F..%2F.env" "$ADM" "" "Path traversal"
nid; uji "$ID" 404 GET "izin/bukti/izin_tidak_ada.pdf" "$ADM" "" "Berkas tidak ada"

echo "== F4.4 Persetujuan izin oleh fasil"
I1=$(sql "SELECT Id_izin FROM izin WHERE NIM='2310933001' AND Tanggal='$(tgl 1)'"); I2=$(sql "SELECT Id_izin FROM izin WHERE NIM='2310933002' AND Tanggal='$(tgl 3)'")
post() { curl -s -o /dev/null -X POST -H "Authorization: Bearer $1" -H "Content-Type: application/json" --data-binary "$3" "$BASE/$2"; }
post "$PB" izin "$(iz "$(tgl 2)" "$(tgl 2)" | sed 's/^@//' | xargs cat)"; IB=$(izid 2310933005)
nid; uji "$ID" 403 POST izin/status "$FAS2" "{\"id\":$I1,\"status\":\"Disetujui\",\"approverNim\":\"2310936002\",\"catatan\":\"ok\"}" "Fasil bukan PJ gedung pemohon"
nid; uji "$ID" 403 POST izin/status "$P1" "{\"id\":$I1,\"status\":\"Disetujui\",\"approverNim\":\"2310936001\",\"catatan\":\"ok\"}" "Penghuni menyetujui izinnya sendiri"
nid; uji "$ID" 400 POST izin/status "$FAS" "{\"id\":$I1,\"status\":\"Mungkin\",\"approverNim\":\"-\",\"catatan\":\"x\"}" "Status tidak valid"
nid; uji "$ID" 200 POST izin/status "$FAS" "{\"id\":$I1,\"status\":\"Disetujui\",\"approverNim\":\"2310936002\",\"catatan\":\"Semoga lekas selesai\"}" "Fasil PJ menyetujui dengan catatan (body approverNim fasil lain)"
echo "   DB: $(sql "SELECT CONCAT(Status_persetujuan,' oleh ',NIM_approver,' — ',IFNULL(Catatan_approver,'')) FROM izin WHERE Id_izin=$I1")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 POST izin/status "$FAS" "{\"id\":$I2,\"status\":\"Ditolak\",\"approverNim\":\"-\",\"catatan\":\"Alasan kurang jelas\"}" "Fasil PJ menolak dengan catatan"
nid; uji "$ID" "400|409" POST izin/status "$FAS" "{\"id\":$I1,\"status\":\"Ditolak\",\"approverNim\":\"-\",\"catatan\":\"berubah pikiran\"}" "Memutuskan ulang izin yang sudah diputuskan"
nid; uji "$ID" 404 POST izin/status "$FAS" '{"id":99999,"status":"Disetujui","approverNim":"-","catatan":""}' "Izin tidak ada"
nid; uji "$ID" 200 POST izin/status "$FAS2" "{\"id\":$IB,\"status\":\"Disetujui\",\"approverNim\":\"-\",\"catatan\":\"ok\"}" "Fasil PJ gedung B menyetujui izin penghuninya"

echo "== F4.5 Batalkan izin"
IP=$(sql "SELECT Id_izin FROM izin WHERE NIM='2310933001' AND Tanggal='$(tgl 5)'")
nid; uji "$ID" "403|404" POST izin/batal "$P2" "{\"id\":$IP}" "Membatalkan izin milik orang lain"
nid; uji "$ID" 403 POST izin/batal "$FAS" "{\"id\":$IP}" "Fasil membatalkan izin"
nid; uji "$ID" 200 POST izin/batal "$P1" "{\"id\":$IP}" "Membatalkan izin Pending milik sendiri"
echo "   Izin $IP masih ada: $(sql "SELECT COUNT(*) FROM izin WHERE Id_izin=$IP")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" "400|409" POST izin/batal "$P1" "{\"id\":$I1}" "Membatalkan izin yang sudah disetujui"
nid; uji "$ID" "400|409" POST izin/batal "$P2" "{\"id\":$I2}" "Membatalkan izin yang sudah ditolak"
nid; uji "$ID" 404 POST izin/batal "$P1" '{"id":99999}' "Izin tidak ada"

echo "== F4.6 Admin melihat seluruh presensi & izin"
nid; uji "$ID" 200 GET izin "$ADM" "" "Admin melihat semua izin"
echo "   Gedung dalam respons: $(ambil 'implode(",",array_unique(array_column($j["data"]??$j,"namaGedung")))'); jumlah: $(ambil 'count($j["data"]??$j)') (DB: $(sql 'SELECT COUNT(*) FROM izin'))" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 GET presensi "$ADM" "" "Admin melihat semua presensi"
echo "   Gedung dalam respons: $(ambil 'implode(",",array_unique(array_column($j["data"]??$j,"namaGedung")))'); jumlah: $(ambil 'count($j["data"]??$j)') (DB: $(sql 'SELECT COUNT(*) FROM presensi'))" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 GET izin "$FAS" "" "Fasil hanya melihat izin gedungnya"
echo "   Gedung dalam respons: $(ambil 'implode(",",array_unique(array_column($j["data"]??$j,"namaGedung")))')" | tee -a "$BUKTI/$LAST_ID.txt"
G=$(ambil 'implode(",",array_unique(array_column($j["data"]??$j,"namaGedung")))'); [ "$G" != "Asrama Putra A" ] && sed -i "\$s/\tBerhasil\t/\tGagal\t/" "$HASIL/$MODUL.tsv"
nid; uji "$ID" 200 GET izin "$P1" "" "Penghuni hanya melihat izinnya sendiri"
N=$(ambil 'implode(",",array_unique(array_column($j["data"]??$j,"nim")))'); echo "   NIM dalam respons: $N" | tee -a "$BUKTI/$LAST_ID.txt"
[ "$N" != 2310933001 ] && sed -i "\$s/\tBerhasil\t/\tGagal\t/" "$HASIL/$MODUL.tsv"

echo "== F4.7–F4.12 (UI)"
post "$FAS" event/add "{\"judul\":\"Event Notifikasi Uji\",\"deskripsi\":\"Uji notifikasi\",\"tipe\":\"gedung\",\"idGedung\":1,\"tanggal\":\"$(tgl 3)\",\"jamMulai\":\"08:00\",\"jamSelesai\":\"10:00\",\"lokasi\":\"Aula\",\"latitude\":-0.9145,\"longitude\":100.4665,\"radiusMeter\":100}"
post "$P4" izin "$(iz "$(tgl 20)" "$(tgl 20)" | sed 's/^@//' | xargs cat)"
for s in fasil-dashboard fasil-rekap admin-dashboard laporan-csv filter-gedung filter-sesi ekspor-pdf ekspor-excel grafik-tren notif-izin-baru notif-keputusan notif-event; do
  nid; node "$DIR_UJI/ui-modul4.js" "$s" "$ID" >/dev/null; tail -1 "$HASIL/$MODUL.tsv" | cut -f1,4,5
done

echo "== F4.13 Log aktivitas"
nid; uji "$ID" 200 GET "log?per=50" "$ADM" "" "Admin melihat log aktivitas"
echo "   Total log: $(ambil '$j["total"]??"-"')" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 403 GET log "$FAS" "" "Fasil melihat log"
nid; uji "$ID" 403 GET log "$P1" "" "Penghuni melihat log"
cek_log() { # cek_log ID_SKENARIO RUTE NIM KETERANGAN
  local baris; baris=$(sql "SELECT CONCAT(Waktu,' | ',IFNULL(NIM,'-'),' | ',Aksi,' | ',IFNULL(Rute,'-'),' | ',Status) FROM log_aktivitas WHERE Rute LIKE '%$2' AND NIM='$3' ORDER BY Id_log DESC LIMIT 1")
  local st=Gagal; [ -n "$baris" ] && st=Berhasil
  { echo "ID: $1"; echo "Pemeriksaan log untuk: $4 (rute $2, pelaku $3)"; echo "Baris log: ${baris:-(tidak ditemukan)}"; } > "$BUKTI/$1.txt"
  catat "$1" "Tercatat: siapa ($3), apa ($2), kapan" "${baris:-tidak ada}" "$st" "$4"
}
nid; cek_log "$ID" izin 2310933001 "Penghuni mengajukan izin"
nid; cek_log "$ID" izin/status 2310936001 "Fasil memutuskan izin"
nid; cek_log "$ID" izin/batal 2310933001 "Penghuni membatalkan izin"
nid; cek_log "$ID" event/add 2310936001 "Fasil membuat event"
nid; uji "$ID" 200 GET "log?entitas=izin&per=50" "$ADM" "" "Admin menyaring log berdasarkan entitas izin"
E=$(ambil 'implode(",",array_unique(array_column($j["data"]??[],"entitas")))'); echo "   Entitas dalam respons: $E" | tee -a "$BUKTI/$LAST_ID.txt"
[ "$E" != izin ] && sed -i "\$s/\tBerhasil\t/\tGagal\t/" "$HASIL/$MODUL.tsv"
