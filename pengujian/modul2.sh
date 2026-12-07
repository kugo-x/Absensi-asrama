#!/usr/bin/env bash
# Modul 2 — Gedung, Kamar, Event & Pengumuman (API). Skenario peta (F2.5) dijalankan oleh ui-modul2.js
source "$(dirname "$0")/lib.sh"
MODUL=modul2; PREFIX=M2; N_ID=0; : > "$HASIL/$MODUL.tsv"

ADM=$(token admin admin123); FAS=$(token 2310936001 fasil123); FAS2=$(token 2310936002 fasil123)
PNG=$(token 2310933001 penghuni123); PNG2=$(token 2310933002 penghuni123); PNGB=$(token 2310933005 penghuni123)
HARI_INI=$(date +%F); BESOK=$(date -d tomorrow +%F)
# Titik event uji & titik yang berjarak tepat d meter ke utara (haversine, R = 6.371.000 m)
LAT=-0.9150000; LNG=100.4660000
geser() { php -r 'printf("%.7f", $argv[1] + rad2deg($argv[2] / 6371000));' -- "$LAT" "$1"; }
FOTO=$(data_url "$FIX/foto.jpg")

echo "== F2.1 Gedung: lihat, GPS & radius, PJ"
nid; uji "$ID" 200 GET gedung "$ADM" "" "Admin melihat daftar gedung"
nid; uji "$ID" 200 GET kamar "$ADM" "" "Admin melihat daftar kamar"
nid; uji "$ID" 200 POST gedung/update "$ADM" '{"id":2,"nama":"Asrama Putra B","jenis":"Putra","latitude":-0.9149,"longitude":100.467,"radiusMeter":75}' "Atur GPS & radius 75 m"
echo "   DB: $(sql "SELECT CONCAT(Latitude,',',Longitude,' r=',Radius_meter) FROM gedung WHERE Id_Gedung=2")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 400 POST gedung/update "$ADM" '{"id":2,"nama":"Asrama Putra B","jenis":"Putra","latitude":95,"longitude":100.467,"radiusMeter":75}' "Latitude di luar rentang (95)"
nid; uji "$ID" 400 POST gedung/update "$ADM" '{"id":2,"nama":"Asrama Putra B","jenis":"Putra","latitude":-0.9149,"longitude":100.467,"radiusMeter":0}' "BVA radius 0 m"
nid; uji "$ID" 200 POST gedung/update "$ADM" '{"id":2,"nama":"Asrama Putra B","jenis":"Putra","latitude":-0.9149,"longitude":100.467,"radiusMeter":1}' "BVA radius 1 m"
nid; uji "$ID" 400 POST gedung/update "$ADM" '{"id":2,"nama":"Asrama Putra B","jenis":"Putra","latitude":-0.9149,"longitude":100.467,"radiusMeter":-10}' "Radius negatif"
curl -s -o /dev/null -X POST -H "Authorization: Bearer $ADM" -H "Content-Type: application/json" --data-binary '{"id":2,"nama":"Asrama Putra B","jenis":"Putra","latitude":-0.9149,"longitude":100.467,"radiusMeter":50}' "$BASE/gedung/update"
nid; uji "$ID" 403 POST gedung/update "$FAS" '{"id":1,"nama":"Asrama Putra A","jenis":"Putra","latitude":0,"longitude":0,"radiusMeter":5000}' "Fasil mengubah GPS gedung"
nid; uji "$ID" 403 POST gedung/update "$PNG" '{"id":1,"nama":"Asrama Putra A","jenis":"Putra","latitude":0,"longitude":0,"radiusMeter":5000}' "Penghuni mengubah GPS gedung"
nid; uji "$ID" 200 POST gedung/pj "$ADM" '{"id":2,"nimPj":"2310936002"}' "Tunjuk PJ fasil aktif"
nid; uji "$ID" 400 POST gedung/pj "$ADM" '{"id":2,"nimPj":"2310933005"}' "Tunjuk PJ dari akun penghuni"
curl -s -o /dev/null -X POST -H "Authorization: Bearer $ADM" -H "Content-Type: application/json" --data-binary '{"nim":"2310936004"}' "$BASE/penghuni/toggle-status"
echo "   (persiapan) status 2310936004: $(sql "SELECT Status_aktif FROM user WHERE NIM='2310936004'")"
nid; uji "$ID" 400 POST gedung/pj "$ADM" '{"id":2,"nimPj":"2310936004"}' "Tunjuk PJ fasil nonaktif"
curl -s -o /dev/null -X POST -H "Authorization: Bearer $ADM" -H "Content-Type: application/json" --data-binary '{"nim":"2310936004"}' "$BASE/penghuni/toggle-status"
nid; uji "$ID" 403 POST gedung/pj "$FAS" '{"id":2,"nimPj":"2310936001"}' "Fasil menunjuk dirinya sebagai PJ gedung lain"
echo "   PJ setelah permintaan: gedung1=$(sql "SELECT IFNULL(NIM_Pj,'-') FROM gedung WHERE Id_Gedung=1") gedung2=$(sql "SELECT IFNULL(NIM_Pj,'-') FROM gedung WHERE Id_Gedung=2")" | tee -a "$BUKTI/$LAST_ID.txt"
# Pulihkan PJ awal agar skenario berikutnya tidak terpengaruh bila permintaan di atas ternyata berhasil
curl -s -o /dev/null -X POST -H "Authorization: Bearer $ADM" -H "Content-Type: application/json" --data-binary '{"id":2,"nimPj":"2310936002"}' "$BASE/gedung/pj"
curl -s -o /dev/null -X POST -H "Authorization: Bearer $ADM" -H "Content-Type: application/json" --data-binary '{"id":1,"nimPj":"2310936001"}' "$BASE/gedung/pj"
echo "   (dipulihkan) PJ gedung1=$(sql "SELECT NIM_Pj FROM gedung WHERE Id_Gedung=1") gedung2=$(sql "SELECT NIM_Pj FROM gedung WHERE Id_Gedung=2")"

echo "== F2.2 Penempatan kamar & kapasitas (kamar 103-PA kapasitas 2, kosong)"
for n in 1 2 3; do curl -s -o /dev/null -X POST -H "Authorization: Bearer $ADM" -H "Content-Type: application/json" --data-binary "{\"nim\":\"249000000$n\",\"nama\":\"Calon Penghuni $n\",\"jenisKelamin\":\"L\"}" "$BASE/penghuni"; done
echo "   (persiapan) 3 penghuni tanpa kamar: $(sql "SELECT GROUP_CONCAT(NIM) FROM user WHERE NIM LIKE '249000000%' AND Nomor_kamar IS NULL")"
upd() { echo "{\"nim\":\"$1\",\"nimBaru\":\"$1\",\"nama\":\"Calon Penghuni ${1: -1}\",\"role\":\"penghuni\",\"statusAktif\":true,\"nomorKamar\":$2,\"jenisKelamin\":\"L\"}"; }
nid; uji "$ID" 200 POST penghuni/update "$ADM" "$(upd 2490000001 '"103-PA"')" "Tempatkan ke kamar kosong (terisi 0 dari 2)"
nid; uji "$ID" 200 POST penghuni/update "$ADM" "$(upd 2490000002 '"103-PA"')" "BVA: terisi kapasitas−1 (1 dari 2) → diterima"
nid; uji "$ID" "400|409" POST penghuni/update "$ADM" "$(upd 2490000003 '"103-PA"')" "BVA: kamar penuh (2 dari 2) → ditolak"
echo "   Penghuni 103-PA: $(sql "SELECT GROUP_CONCAT(NIM) FROM user WHERE Nomor_kamar='103-PA'")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" "400|409" POST penghuni/update "$ADM" "$(upd 2490000001 '"202-PA"')" "Pindah langsung ke kamar lain tanpa dikeluarkan dulu (aturan sistem: harus dikeluarkan dulu)"
nid; uji "$ID" 200 POST penghuni/update "$ADM" "$(upd 2490000001 null)" "Pindah tahap 1: keluarkan dari kamar"
nid; uji "$ID" 200 POST penghuni/update "$ADM" "$(upd 2490000001 '"202-PA"')" "Pindah tahap 2: tempatkan ke kamar baru"
echo "   Kamar 2490000001: $(sql "SELECT IFNULL(Nomor_kamar,'-') FROM user WHERE NIM='2490000001'")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" "400|404" POST penghuni/update "$ADM" "$(upd 2490000003 '"999-XX"')" "Kamar tidak terdaftar"
nid; uji "$ID" 403 POST penghuni/update "$FAS" "$(upd 2490000003 '"103-PA"')" "Fasil menempatkan penghuni"

echo "== F2.3 Gedung: tambah/edit/hapus"
nid; uji "$ID" "200|201" POST gedung/add "$ADM" '{"nama":"Gedung Uji Kosong","jenis":"Putra","latitude":-0.9145,"longitude":100.4665,"radiusMeter":60}' "Tambah gedung valid"
GID=$(sql "SELECT Id_Gedung FROM gedung WHERE Nama='Gedung Uji Kosong'")
nid; uji "$ID" 400 POST gedung/add "$ADM" '{"nama":"","jenis":"Putra","latitude":-0.9145,"longitude":100.4665,"radiusMeter":60}' "Nama gedung kosong"
nid; uji "$ID" 400 POST gedung/add "$ADM" '{"nama":"Gedung Tanpa Jenis","latitude":-0.9145,"longitude":100.4665,"radiusMeter":60}' "Jenis gedung tidak diisi"
nid; uji "$ID" 403 POST gedung/add "$FAS" '{"nama":"Gedung Fasil","jenis":"Putra","latitude":-0.9145,"longitude":100.4665,"radiusMeter":60}' "Fasil menambah gedung"
nid; uji "$ID" 200 POST gedung/update "$ADM" "{\"id\":$GID,\"nama\":\"Gedung Uji Diubah\",\"jenis\":\"Putra\",\"latitude\":-0.9145,\"longitude\":100.4665,\"radiusMeter\":60}" "Ubah nama gedung"
nid; uji "$ID" "400|409" POST gedung/delete "$ADM" '{"id":1}' "Hapus gedung yang masih berisi kamar & penghuni"
echo "   Gedung 1 masih ada: $(sql "SELECT COUNT(*) FROM gedung WHERE Id_Gedung=1"); kamar gedung 1: $(sql "SELECT COUNT(*) FROM kamar WHERE Id_Gedung=1")" | tee -a "$BUKTI/$LAST_ID.txt"
curl -s -o /dev/null -X POST -H "Authorization: Bearer $ADM" -H "Content-Type: application/json" --data-binary "{\"nomorKamar\":\"901-UJ\",\"lantai\":9,\"kapasitas\":2,\"idGedung\":$GID}" "$BASE/kamar/add"
nid; uji "$ID" "400|409" POST gedung/delete "$ADM" "{\"id\":$GID}" "Hapus gedung yang berisi kamar kosong (tanpa penghuni)"
curl -s -o /dev/null -X POST -H "Authorization: Bearer $ADM" -H "Content-Type: application/json" --data-binary '{"nomorKamar":"901-UJ"}' "$BASE/kamar/delete"
nid; uji "$ID" 403 POST gedung/delete "$FAS" "{\"id\":$GID}" "Fasil menghapus gedung"
nid; uji "$ID" 200 POST gedung/delete "$ADM" "{\"id\":$GID}" "Hapus gedung kosong"
echo "   Gedung uji tersisa: $(sql "SELECT COUNT(*) FROM gedung WHERE Id_Gedung=$GID")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 404 POST gedung/delete "$ADM" '{"id":99999}' "Hapus gedung yang tidak ada"

echo "== F2.4 Kamar: tambah/edit/hapus"
nid; uji "$ID" "200|201" POST kamar/add "$ADM" '{"nomorKamar":"301-PA","lantai":3,"kapasitas":2,"idGedung":1}' "Tambah kamar valid"
nid; uji "$ID" "400|409" POST kamar/add "$ADM" '{"nomorKamar":"301-PA","lantai":3,"kapasitas":2,"idGedung":1}' "Nomor kamar duplikat"
nid; uji "$ID" 400 POST kamar/add "$ADM" '{"nomorKamar":"302-PA","lantai":3,"kapasitas":0,"idGedung":1}' "BVA kapasitas 0"
nid; uji "$ID" "200|201" POST kamar/add "$ADM" '{"nomorKamar":"303-PA","lantai":3,"kapasitas":1,"idGedung":1}' "BVA kapasitas 1"
nid; uji "$ID" 400 POST kamar/add "$ADM" '{"nomorKamar":"304-PA","lantai":-1,"kapasitas":2,"idGedung":1}' "Lantai negatif"
nid; uji "$ID" 400 POST kamar/add "$ADM" '{"nomorKamar":"","lantai":3,"kapasitas":2,"idGedung":1}' "Nomor kamar kosong"
nid; uji "$ID" "400|404" POST kamar/add "$ADM" '{"nomorKamar":"305-PA","lantai":3,"kapasitas":2,"idGedung":99999}' "Gedung tidak ada"
nid; uji "$ID" 403 POST kamar/add "$FAS" '{"nomorKamar":"306-PA","lantai":3,"kapasitas":2,"idGedung":1}' "Fasil menambah kamar"
nid; uji "$ID" 200 POST kamar/update "$ADM" '{"nomorKamar":"301-PA","lantai":3,"kapasitas":4,"idGedung":1}' "Ubah kapasitas kamar"
echo "   Kapasitas 301-PA: $(sql "SELECT Kapasitas FROM kamar WHERE Nomor_kamar='301-PA'")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" "400|409" POST kamar/update "$ADM" '{"nomorKamar":"101-PA","lantai":1,"kapasitas":1,"idGedung":1}' "Kapasitas di bawah jumlah penghuni (101-PA berisi 2)"
nid; uji "$ID" 200 POST kamar/delete "$ADM" '{"nomorKamar":"303-PA"}' "Hapus kamar kosong"
nid; uji "$ID" "400|409" POST kamar/delete "$ADM" '{"nomorKamar":"101-PA"}' "Hapus kamar yang masih berpenghuni"
echo "   101-PA masih ada: $(sql "SELECT COUNT(*) FROM kamar WHERE Nomor_kamar='101-PA'")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 403 POST kamar/delete "$FAS" '{"nomorKamar":"301-PA"}' "Fasil menghapus kamar"

echo "== F2.5 Peta (UI)"
for s in peta-gedung peta-event; do nid; node "$DIR_UJI/ui-modul2.js" "$s" "$ID" >/dev/null; tail -1 "$HASIL/$MODUL.tsv" | cut -f1,4,5; done

echo "== F2.6 Event: buat/edit/hapus"
ev() { # ev JUDUL TANGGAL MULAI SELESAI [TIPE] [ID_GEDUNG] [RADIUS] [EKSTRA]
  echo "{\"judul\":\"$1\",\"deskripsi\":\"Uji black box\",\"tipe\":\"${5:-gedung}\",\"idGedung\":${6:-1},\"tanggal\":\"$2\",\"jamMulai\":\"$3\",\"jamSelesai\":\"$4\",\"lokasi\":\"Aula Uji\",\"latitude\":$LAT,\"longitude\":$LNG,\"radiusMeter\":${7:-100}${8:-}}"
}
evid() { sql "SELECT id FROM event WHERE judul='$1' ORDER BY id DESC LIMIT 1"; }
nid; uji "$ID" "200|201" POST event/add "$FAS" "$(ev 'Event Berlangsung' "$HARI_INI" 00:01 23:58)" "Fasil membuat event gedungnya (sedang berlangsung)"
E1=$(evid 'Event Berlangsung')
printf '%s' "$(ev 'Event Bersampul' "$BESOK" 08:00 10:00 gedung 1 100 ",\"fotoSampul\":\"$FOTO\"")" > "$TMP/ev_sampul.json"
nid; uji "$ID" "200|201" POST event/add "$FAS" "@$TMP/ev_sampul.json" "Event dengan foto sampul JPEG"
SAMPUL=$(sql "SELECT IFNULL(foto_sampul,'') FROM event WHERE judul='Event Bersampul'")
printf '%s' "$(ev 'Event Sampul Teks' "$BESOK" 08:00 10:00 gedung 1 100 ",\"fotoSampul\":\"data:image/jpeg;base64,$(base64 -w0 "$FIX/palsu.jpg")\"")" > "$TMP/ev_palsu.json"
nid; uji "$ID" 400 POST event/add "$FAS" "@$TMP/ev_palsu.json" "Sampul bukan gambar"
nid; uji "$ID" 400 POST event/add "$FAS" "$(ev 'Event Jam Terbalik' "$BESOK" 10:00 09:00)" "Jam selesai lebih awal dari jam mulai"
nid; uji "$ID" 400 POST event/add "$FAS" "$(ev 'Event Jam Sama' "$BESOK" 10:00 10:00)" "BVA: jam selesai = jam mulai"
nid; uji "$ID" "200|201" POST event/add "$FAS" "$(ev 'Event Satu Menit' "$BESOK" 10:00 10:01)" "BVA: jam selesai = jam mulai + 1 menit"
nid; uji "$ID" 400 POST event/add "$FAS" "$(ev '' "$BESOK" 08:00 10:00)" "Judul kosong"
nid; uji "$ID" 400 POST event/add "$FAS" "$(ev 'Event Tanpa Tanggal' '' 08:00 10:00)" "Tanggal kosong"
nid; uji "$ID" "200|201|403" POST event/add "$FAS" "$(ev 'Event Gedung Lain' "$BESOK" 08:00 10:00 gedung 2)" "Fasil membuat event untuk gedung lain (harus ditolak atau diabaikan)"
echo "   Gedung event tersimpan: $(sql "SELECT IFNULL(id_gedung,'-') FROM event WHERE judul='Event Gedung Lain'") (gedung binaan fasil = 1)" | tee -a "$BUKTI/$LAST_ID.txt"
[ "$LAST_KODE" != 403 ] && [ "$(sql "SELECT IFNULL(id_gedung,'-') FROM event WHERE judul='Event Gedung Lain'")" != 1 ] && sed -i "\$s/	Berhasil	/	Gagal	/" "$HASIL/$MODUL.tsv"
nid; uji "$ID" 403 POST event/add "$PNG" "$(ev 'Event Oleh Penghuni' "$BESOK" 08:00 10:00)" "Penghuni membuat event"
nid; uji "$ID" 200 POST event/update "$FAS" "$(ev 'Event Satu Menit Diubah' "$BESOK" 10:00 11:00 gedung 1 100 ",\"id\":$(evid 'Event Satu Menit')")" "Fasil mengubah event miliknya"
nid; uji "$ID" 403 POST event/update "$FAS2" "$(ev 'Diubah Fasil Lain' "$BESOK" 10:00 11:00 gedung 1 100 ",\"id\":$(evid 'Event Satu Menit Diubah')")" "Fasil lain mengubah event gedung lain"
nid; uji "$ID" 200 GET "event/sampul/$SAMPUL" "$PNG" "" "Penghuni mengambil foto sampul (login)"
nid; uji "$ID" 404 GET "event/sampul/..%2F..%2F.env" "$PNG" "" "Path traversal pada sampul"
nid; uji "$ID" 403 POST event/delete "$FAS2" "{\"id\":$(evid 'Event Satu Menit Diubah')}" "Fasil lain menghapus event"
nid; uji "$ID" 200 POST event/delete "$FAS" "{\"id\":$(evid 'Event Satu Menit Diubah')}" "Fasil menghapus event miliknya"

echo "== F2.7 Pengumuman"
pg() { echo "{\"judul\":\"$1\",\"isi\":\"Isi pengumuman uji\",\"penting\":${2:-false},\"tipe\":\"${3:-seluruh}\",\"idGedung\":${4:-null},\"berlakuSampai\":${5:-null}}"; }
nid; uji "$ID" "200|201" POST pengumuman/add "$ADM" "$(pg 'Pengumuman Admin' true)" "Admin menulis pengumuman seluruh asrama"
nid; uji "$ID" "200|201" POST pengumuman/add "$FAS" "$(pg 'Pengumuman Fasil')" "Fasil menulis pengumuman"
echo "   Cakupan pengumuman fasil di DB: $(sql "SELECT CONCAT(tipe,'/',IFNULL(id_gedung,'-')) FROM pengumuman WHERE judul='Pengumuman Fasil'")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 403 POST pengumuman/add "$PNG" "$(pg 'Pengumuman Penghuni')" "Penghuni menulis pengumuman"
nid; uji "$ID" 400 POST pengumuman/add "$ADM" "$(pg '')" "Judul kosong"
nid; uji "$ID" 400 POST pengumuman/add "$ADM" "$(pg 'Ab')" "BVA judul 2 karakter"
nid; uji "$ID" "200|201" POST pengumuman/add "$ADM" "$(pg 'Abc')" "BVA judul 3 karakter"
nid; uji "$ID" 400 POST pengumuman/add "$ADM" "$(pg 'Pengumuman Kedaluwarsa' false seluruh null "\"$(date -d yesterday +%F)\"")" "Tanggal berlaku sampai kemarin (sudah lewat)"
PA=$(sql "SELECT id FROM pengumuman WHERE judul='Pengumuman Admin'"); PF=$(sql "SELECT id FROM pengumuman WHERE judul='Pengumuman Fasil'")
nid; uji "$ID" 403 POST pengumuman/update "$FAS" "$(pg 'Diubah Fasil' | sed "s/^{/{\"id\":$PA,/")" "Fasil mengubah pengumuman admin"
nid; uji "$ID" 200 POST pengumuman/update "$FAS" "$(pg 'Pengumuman Fasil Diubah' | sed "s/^{/{\"id\":$PF,/")" "Fasil mengubah pengumuman miliknya"
nid; uji "$ID" 403 POST pengumuman/delete "$PNG" "{\"id\":$PA}" "Penghuni menghapus pengumuman"
nid; uji "$ID" 200 POST pengumuman/delete "$FAS" "{\"id\":$PF}" "Fasil menghapus pengumuman miliknya"
nid; uji "$ID" 200 POST pengumuman/update "$ADM" "$(pg 'Pengumuman Admin Diubah' true | sed "s/^{/{\"id\":$PA,/")" "Admin mengubah pengumuman"

echo "== F2.8 Penghuni melihat pengumuman & event"
nid; uji "$ID" 200 GET pengumuman "$PNG" "" "Penghuni membaca pengumuman"
echo "   Judul diterima: $(ambil 'implode(" | ",array_column($j["data"]??$j,"judul"))')" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 GET event "$PNG" "" "Penghuni Putra A melihat event"
echo "   Judul diterima: $(ambil 'implode(" | ",array_column($j["data"]??$j,"judul"))')" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 GET event "$PNGB" "" "Penghuni Putra B melihat event (event gedung A tidak tampil)"
echo "   Judul diterima: $(ambil 'implode(" | ",array_column($j["data"]??$j,"judul"))')" | tee -a "$BUKTI/$LAST_ID.txt"

echo "== F2.9 Absen event"
# ab ID_EVENT LAT LNG [FOTO|KOSONG] [EKSTRA_JSON]
ab() { local f="${4:-$FOTO}"; [ "$f" = KOSONG ] && f=""; printf '{"idEvent":%s,"latitude":%s,"longitude":%s,"foto":"%s"%s}' "$1" "$2" "$3" "$f" "${5:-}" > "$TMP/ab.json"; echo "@$TMP/ab.json"; }
nid; uji "$ID" "400|403" POST event/absen "$PNG" "$(ab "$E1" "$(geser 101)" "$LNG")" "BVA radius 100 m: berjarak 101 m"
nid; uji "$ID" 200 POST event/absen "$PNG" "$(ab "$E1" "$(geser 99)" "$LNG")" "BVA radius 100 m: berjarak 99 m"
nid; uji "$ID" "400|409" POST event/absen "$PNG" "$(ab "$E1" "$LAT" "$LNG")" "Absen ganda"
nid; uji "$ID" 400 POST event/absen "$PNG2" "$(ab "$E1" "$LAT" "$LNG" KOSONG)" "Tanpa foto"
nid; uji "$ID" 400 POST event/absen "$PNG2" "$(ab "$E1" "$LAT" "$LNG" "data:image/jpeg;base64,$(base64 -w0 "$FIX/palsu.jpg")")" "Foto bukan gambar"
nid; uji "$ID" 400 POST event/absen "$PNG2" "$(printf '{"idEvent":%s,"foto":"%s"}' "$E1" "$FOTO" > "$TMP/ab.json"; echo "@$TMP/ab.json")" "Tanpa koordinat GPS"
nid; uji "$ID" 403 POST event/absen "$PNGB" "$(ab "$E1" "$LAT" "$LNG")" "Bukan peserta (penghuni gedung lain)"
nid; uji "$ID" "400|403" POST event/absen "$PNG2" "$(ab "$(evid 'Event Bersampul')" "$LAT" "$LNG")" "Event belum dimulai (besok)"
curl -s -o /dev/null -X POST -H "Authorization: Bearer $FAS" -H "Content-Type: application/json" --data-binary "$(ev 'Event Sudah Selesai' "$HARI_INI" 00:00 00:01)" "$BASE/event/add"
nid; uji "$ID" "400|403" POST event/absen "$PNG2" "$(ab "$(evid 'Event Sudah Selesai')" "$LAT" "$LNG")" "Event sudah selesai"
nid; uji "$ID" 404 POST event/absen "$PNG2" "$(ab 99999 "$LAT" "$LNG")" "Event tidak ada"
nid; uji "$ID" 200 POST event/absen "$PNG2" "$(ab "$E1" "$LAT" "$LNG" "$FOTO" ',"nim":"2310933003"')" "Mengatasnamakan penghuni lain lewat body nim"
echo "   Tercatat atas nama: $(sql "SELECT GROUP_CONCAT(nim) FROM presensi_event WHERE id_event=$E1 AND nim IN ('2310933002','2310933003')")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 403 POST event/absen "$FAS" "$(ab "$E1" "$LAT" "$LNG")" "Fasil melakukan absen event"

echo "== F2.10 Validasi foto absen event"
PE1=$(sql "SELECT id FROM presensi_event WHERE id_event=$E1 AND nim='2310933001'"); PE2=$(sql "SELECT id FROM presensi_event WHERE id_event=$E1 AND nim='2310933002'")
nid; uji "$ID" 200 GET event/foto-validasi "$FAS" "" "Fasil melihat daftar foto absen event"
echo "   Jumlah foto: $(ambil 'count($j["data"]??$j)')" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 400 POST event/validasi-foto "$FAS" "{\"id\":$PE1,\"status\":\"Ditolak\",\"catatan\":\"\"}" "Tolak tanpa catatan"
nid; uji "$ID" 400 POST event/validasi-foto "$FAS" "{\"id\":$PE1,\"status\":\"Mungkin\",\"catatan\":\"x\"}" "Status tidak valid"
nid; uji "$ID" 403 POST event/validasi-foto "$FAS2" "{\"id\":$PE1,\"status\":\"Diterima\",\"catatan\":\"\"}" "Fasil gedung lain memvalidasi"
nid; uji "$ID" 403 POST event/validasi-foto "$PNG" "{\"id\":$PE1,\"status\":\"Diterima\",\"catatan\":\"\"}" "Penghuni memvalidasi"
nid; uji "$ID" 200 POST event/validasi-foto "$FAS" "{\"id\":$PE1,\"status\":\"Ditolak\",\"catatan\":\"Wajah tertutup\"}" "Tolak dengan catatan"
echo "   DB: $(sql "SELECT CONCAT(status,'/',Status_foto) FROM presensi_event WHERE id=$PE1")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 POST event/validasi-foto "$FAS" "{\"id\":$PE2,\"status\":\"Diterima\",\"catatan\":\"\"}" "Terima foto"
nid; uji "$ID" "400|409" POST event/validasi-foto "$FAS" "{\"id\":$PE2,\"status\":\"Ditolak\",\"catatan\":\"ubah\"}" "Validasi ulang foto yang sudah diputuskan"
nid; uji "$ID" 200 GET "event/foto/$(sql "SELECT foto FROM presensi_event WHERE id=$PE2")" "$FAS" "" "Fasil membuka foto absen event"
nid; uji "$ID" 404 GET "event/foto/..%2F..%2F.env" "$FAS" "" "Path traversal pada foto event"

echo "== F2.11 Rekap kehadiran event"
nid; uji "$ID" 200 GET "event/rekap/$E1" "$FAS" "" "Fasil melihat rekap event gedungnya"
echo "   Statistik: $(ambil 'json_encode(($j["data"]??$j)["statistik"]??null)')" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 GET "event/rekap/1" "$FAS" "" "Fasil melihat rekap event seluruh asrama (hanya gedungnya)"
echo "   Gedung peserta: $(ambil 'implode(",",array_unique(array_column(($j["data"]??$j)["peserta"]??[],"namaGedung")))')" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" "403|404" GET "event/rekap/$E1" "$FAS2" "" "Fasil gedung lain melihat rekap event gedung A (kepemilikan)"
nid; uji "$ID" 403 GET "event/rekap/$E1" "$PNG" "" "Penghuni melihat rekap"
nid; uji "$ID" 404 GET "event/rekap/99999" "$ADM" "" "Rekap event yang tidak ada"

echo "== F2.12 Tidak Hadir otomatis event (command)"
# Event baru yang sudah selesai, langsung diproses command tanpa diakses lewat API lebih dulu
curl -s -o /dev/null -X POST -H "Authorization: Bearer $FAS" -H "Content-Type: application/json" --data-binary "$(ev 'Event Selesai Untuk Command' "$HARI_INI" 00:02 00:03)" "$BASE/event/add"
ES=$(evid 'Event Selesai Untuk Command')
SEB=$(sql "SELECT COUNT(*) FROM presensi_event WHERE id_event=$ES")
OUT1=$(cd "$BACKEND_UJI" && php spark event:auto-alpa 2>&1 | tail -3 | tr '\n' ' ')
S1=$(sql "SELECT COUNT(*) FROM presensi_event WHERE id_event=$ES AND status='Tidak Hadir'")
PESERTA=$(sql "SELECT COUNT(*) FROM user u JOIN kamar k ON k.Nomor_kamar=u.Nomor_kamar WHERE k.Id_Gedung=1 AND u.Role='Mahasiswa' AND u.Status_aktif='Aktif'")
nid; st=Gagal; [ "$S1" = "$PESERTA" ] && [ "$SEB" = 0 ] && st=Berhasil
{ echo "ID: $ID"; echo "Perintah: php spark event:auto-alpa"; echo "Keluaran: $OUT1"; echo "Event 'Selesai Untuk Command' (id $ES): sebelum=$SEB baris, sesudah=$S1 baris Tidak Hadir, peserta aktif gedung A=$PESERTA"; } > "$BUKTI/$ID.txt"
catat "$ID" "Peserta aktif ($PESERTA) dicatat Tidak Hadir" "$S1 baris Tidak Hadir" "$st" "$OUT1"
OUT2=$(cd "$BACKEND_UJI" && php spark event:auto-alpa 2>&1 | tail -3 | tr '\n' ' ')
S2=$(sql "SELECT COUNT(*) FROM presensi_event WHERE id_event=$ES")
nid; st=Gagal; [ "$S2" = "$S1" ] && st=Berhasil
{ echo "ID: $ID"; echo "Perintah: php spark event:auto-alpa (dijalankan ulang)"; echo "Keluaran: $OUT2"; echo "Jumlah baris event $ES: sebelum=$S1 sesudah=$S2"; } > "$BUKTI/$ID.txt"
catat "$ID" "Tidak ada baris ganda (tetap $S1)" "$S2 baris" "$st" "$OUT2"
S3=$(sql "SELECT COUNT(*) FROM presensi_event WHERE id_event=$E1")
nid; st=Gagal; [ "$S3" = "2" ] && st=Berhasil
{ echo "ID: $ID"; echo "Event yang masih berlangsung (id $E1) tidak ikut ditandai"; echo "Jumlah baris presensi_event: $S3 (hanya 2 absen penghuni)"; } > "$BUKTI/$ID.txt"
catat "$ID" "Event yang belum selesai tidak ditandai" "$S3 baris (hanya absen asli)" "$st" "event berlangsung tidak tersentuh"
