#!/usr/bin/env bash
# Modul 1 — Akun & Data Penghuni (API). Skenario UI (F1.1 UI, F1.2, F1.10, F1.11) dijalankan oleh ui-modul1.js
source "$(dirname "$0")/lib.sh"
MODUL=modul1; PREFIX=M1; N_ID=0; : > "$HASIL/$MODUL.tsv"

ADM=$(token admin admin123); FAS=$(token 2310936001 fasil123); FAS2=$(token 2310936002 fasil123)
PNG=$(token 2310933001 penghuni123); PNG2=$(token 2310933002 penghuni123)

# Token kedaluwarsa: token asli yang masa berlakunya diubah ke masa lalu lalu ditandatangani ulang
# dengan kunci aplikasi uji (persiapan data uji; tidak bisa dibuat dari luar tanpa menunggu kedaluwarsa)
KEY=$(grep -E '^\s*encryption\.key' "${BACKEND_UJI:?set BACKEND_UJI}/.env" | sed 's/.*=\s*//')
KADALUWARSA=$(php -r '[$e]=explode(".",$argv[1]); $p=json_decode(base64_decode(strtr($e,"-_","+/")),true); $p["exp"]=time()-3600;
  $n=rtrim(strtr(base64_encode(json_encode($p)),"+/","-_"),"="); echo $n.".".hash_hmac("sha256",$n,$argv[2]);' "$PNG" "$KEY")
RUSAK="${PNG%?????}abcde"

echo "== F1.1 Login"
nid; uji "$ID" 200 POST auth/login "" '{"nim":"admin","password":"admin123"}' "Admin valid"
nid; uji "$ID" 200 POST auth/login "" '{"nim":"2310936001","password":"fasil123"}' "Fasil valid"
nid; uji "$ID" 200 POST auth/login "" '{"nim":"2310933001","password":"penghuni123"}' "Penghuni valid"
nid; uji "$ID" "401|403|404" POST auth/login "" '{"nim":"2310933001","password":"salah123"}' "Password salah"
nid; uji "$ID" "401|403|404" POST auth/login "" '{"nim":"9999999999","password":"penghuni123"}' "NIM tidak terdaftar"
nid; uji "$ID" "401|403" POST auth/login "" '{"nim":"2310933008","password":"penghuni123"}' "Akun nonaktif"
nid; uji "$ID" 400 POST auth/login "" '{"nim":"","password":"penghuni123"}' "NIM kosong"
nid; uji "$ID" 400 POST auth/login "" '{"nim":"2310933001","password":""}' "Password kosong"
nid; uji "$ID" "401|403|404" POST auth/login "" "{\"nim\":\"' OR '1'='1\",\"password\":\"' OR '1'='1\"}" "Injeksi SQL"

echo "== F1.1 (UI) arahan peran & keluar, F1.2 login tersimpan"
for s in login-admin login-fasil login-penghuni logout refresh; do nid; node "$DIR_UJI/ui-modul1.js" "$s" "$ID" >> /dev/null; tail -1 "$HASIL/$MODUL.tsv" | cut -f1,4,5; done

echo "== F1.3 Token & filter peran: tanpa token / token rusak / kedaluwarsa"
# Endpoint auth/* diuji dengan body lengkap & valid, sehingga satu-satunya yang kurang adalah token
nid; uji_auth "$ID" POST auth/change-password '{"nim":"2310933001","passwordLama":"penghuni123","passwordBaru":"dibajak123"}'
nid; uji_auth "$ID" POST auth/profile '{"nim":"2310933001","nama":"Dibajak","email":"x@y.id","noHp":"0811","asal":"X"}'
nid; uji_auth "$ID" POST auth/profile-photo "{\"nim\":\"2310933001\",\"fotoProfil\":\"$(data_url "$FIX/foto.jpg")\"}"
echo "   Nama 2310933001 setelah uji: $(sql "SELECT Nama FROM user WHERE NIM='2310933001'")"
# Pulihkan bila salah satu permintaan tanpa token ternyata berhasil mengubah data
[ -z "$(token 2310933001 penghuni123)" ] && { echo "   !! password 2310933001 berubah tanpa token — dipulihkan lewat reset admin"; curl -s -o /dev/null -X POST -H "Authorization: Bearer $ADM" -H "Content-Type: application/json" --data-binary '{"nim":"2310933001","adminNim":"admin","adminPassword":"admin123"}' "$BASE/penghuni/reset-password"; }
sql "UPDATE user SET Nama='Ahmad Fauzi' WHERE NIM='2310933001'"
for ep in "GET gedung" "POST gedung/add" "POST gedung/update" "POST gedung/delete" "POST gedung/pj"   "GET kamar" "POST kamar/add" "POST kamar/update" "POST kamar/delete"   "GET penghuni" "POST penghuni" "POST penghuni/update" "POST penghuni/toggle-status" "POST penghuni/reset-password"   "GET event" "GET event/rekap/1" "GET event/foto/x.jpg" "GET event/sampul/x.jpg" "GET event/foto-validasi"   "POST event/add" "POST event/update" "POST event/delete" "POST event/absen" "POST event/validasi-foto"   "GET pengumuman" "POST pengumuman/add" "POST pengumuman/update" "POST pengumuman/delete"   "GET presensi" "GET presensi/foto/x.jpg" "GET presensi/riwayat-ditolak" "POST presensi" "POST presensi/koreksi"   "POST presensi/validasi-foto" "POST presensi/validasi-foto-massal"   "GET izin" "GET izin/bukti/x.pdf" "POST izin" "POST izin/status" "POST izin/batal"   "GET sesi" "POST sesi" "POST sesi-gedung" "GET mode-uji" "POST mode-uji" "GET aturan-presensi" "POST aturan-presensi"   "GET template-alasan" "POST template-alasan" "GET libur" "POST libur" "POST libur/update" "POST libur/delete" "GET log"; do
  nid; uji_auth "$ID" ${ep}
done

echo "== F1.4 Password tidak pernah dikirim"
nid; uji "$ID" 200 POST auth/login "" '{"nim":"2310933001","password":"penghuni123"}' "Respons login tidak memuat password/hash"
grep -qiE '"password"|\$2y\$' "$LAST_BODY" && echo "   !! respons login memuat password/hash" | tee -a "$BUKTI/$LAST_ID.txt" || echo "   respons login bersih dari password/hash" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 GET penghuni "$ADM" "" "Daftar penghuni tidak memuat password/hash"
grep -qiE '"password"|\$2y\$' "$LAST_BODY" && echo "   !! daftar penghuni memuat password/hash" | tee -a "$BUKTI/$LAST_ID.txt" || echo "   daftar penghuni bersih dari password/hash" | tee -a "$BUKTI/$LAST_ID.txt"
echo "   isi kolom Password di DB: $(sql "SELECT LEFT(Password,7) FROM user WHERE NIM='2310933001'")…" | tee -a "$BUKTI/$LAST_ID.txt"

echo "== F1.5 Profil"
nid; uji "$ID" 200 POST auth/profile "$PNG" '{"nim":"2310933001","nama":"Ahmad Fauzi","email":"ahmad.f@student.unand.ac.id","noHp":"081234500001","asal":"Padang"}' "Ubah profil valid"
nid; uji "$ID" 400 POST auth/profile "$PNG" '{"nim":"2310933001","nama":"Ahmad Fauzi","email":"bukan-email","noHp":"081234500001","asal":"Padang"}' "Email tidak valid"
nid; uji "$ID" 400 POST auth/profile "$PNG" '{"nim":"2310933001","nama":"","email":"ahmad.f@student.unand.ac.id","noHp":"081234500001","asal":"Padang"}' "Nama kosong"
NAMA2_SEBELUM=$(sql "SELECT Nama FROM user WHERE NIM='2310933002'")
nid; uji "$ID" "200|403" POST auth/profile "$PNG" '{"nim":"2310933002","nama":"DIUBAH ORANG LAIN","email":"x@y.id","noHp":"0811","asal":"X"}' "Mengubah profil orang lain lewat body nim"
echo "   Nama 2310933002 sebelum='$NAMA2_SEBELUM' sesudah='$(sql "SELECT Nama FROM user WHERE NIM='2310933002'")'" | tee -a "$BUKTI/$LAST_ID.txt"

echo "== F1.6 Admin kelola penghuni"
nid; uji "$ID" "200|201" POST penghuni "$ADM" '{"nim":"2410930001","nama":"Penghuni Uji Baru","jenisKelamin":"L","email":"baru@student.unand.ac.id","noHp":"0812","asal":"Solok"}' "Tambah penghuni valid (tanpa kamar)"
nid; uji "$ID" "400|409" POST penghuni "$ADM" '{"nim":"2410930001","nama":"Duplikat","jenisKelamin":"L"}' "NIM duplikat"
nid; uji "$ID" 400 POST penghuni "$ADM" '{"nim":"","nama":"Tanpa NIM","jenisKelamin":"L"}' "NIM kosong"
nid; uji "$ID" 400 POST penghuni "$ADM" '{"nim":"2410930002","nama":"","jenisKelamin":"L"}' "Nama kosong"
nid; uji "$ID" 400 POST penghuni "$ADM" '{"nim":"24 1093","nama":"NIM Berspasi","jenisKelamin":"L"}' "NIM berformat salah (spasi)"
nid; uji "$ID" 403 POST penghuni "$FAS" '{"nim":"2410930003","nama":"Oleh Fasil","jenisKelamin":"L"}' "Fasil menambah penghuni"
nid; uji "$ID" 403 POST penghuni "$PNG" '{"nim":"2410930004","nama":"Oleh Penghuni","jenisKelamin":"L"}' "Penghuni menambah penghuni"
nid; uji "$ID" 200 POST penghuni/update "$ADM" '{"nim":"2410930001","nimBaru":"2410930001","nama":"Penghuni Uji Diubah","email":"baru@student.unand.ac.id","noHp":"0812","asal":"Solok","role":"penghuni","statusAktif":true,"nomorKamar":null,"jenisKelamin":"L"}' "Edit data penghuni"
nid; uji "$ID" 200 POST penghuni/update "$ADM" '{"nim":"2410930001","nimBaru":"2410930001","nama":"Penghuni Uji Diubah","email":"baru@student.unand.ac.id","noHp":"0812","asal":"Solok","role":"fasil","statusAktif":true,"nomorKamar":null,"jenisKelamin":"L"}' "Ubah peran menjadi fasil"
echo "   Role di DB: $(sql "SELECT Role FROM user WHERE NIM='2410930001'")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 POST penghuni/update "$ADM" '{"nim":"2410930001","nimBaru":"2410930001","nama":"Penghuni Uji Diubah","email":"baru@student.unand.ac.id","noHp":"0812","asal":"Solok","role":"penghuni","statusAktif":true,"nomorKamar":null,"jenisKelamin":"L"}' "Kembalikan peran menjadi penghuni"
nid; uji "$ID" 200 POST penghuni/toggle-status "$ADM" '{"nim":"2410930001"}' "Nonaktifkan penghuni"
echo "   Status di DB: $(sql "SELECT Status_aktif FROM user WHERE NIM='2410930001'")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 200 POST penghuni/toggle-status "$ADM" '{"nim":"2410930001"}' "Aktifkan kembali"
echo "   Status di DB: $(sql "SELECT Status_aktif FROM user WHERE NIM='2410930001'")" | tee -a "$BUKTI/$LAST_ID.txt"
nid; uji "$ID" 403 POST penghuni/toggle-status "$FAS" '{"nim":"2410930001"}' "Fasil mengubah status akun"
nid; uji "$ID" 403 POST penghuni/update "$PNG" '{"nim":"2310933001","nimBaru":"2310933001","nama":"Ahmad","role":"fasil","statusAktif":true,"nomorKamar":"101-PA"}' "Penghuni menaikkan perannya sendiri"
nid; uji "$ID" 404 POST penghuni/update "$ADM" '{"nim":"0000000000","nimBaru":"0000000000","nama":"Tidak Ada","role":"penghuni","statusAktif":true,"nomorKamar":null}' "Edit NIM yang tidak ada"
nid; uji "$ID" 200 GET penghuni "$ADM" "" "Admin melihat daftar penghuni"
echo "   Jumlah data: $(ambil 'is_array($j)?count($j["data"]??$j):"-"')" | tee -a "$BUKTI/$LAST_ID.txt"

echo "== F1.7 Ganti password"
nid; uji "$ID" "400|401" POST auth/change-password "$PNG2" '{"nim":"2310933002","passwordLama":"salah123","passwordBaru":"rahasia123"}' "Password lama salah"
nid; uji "$ID" 400 POST auth/change-password "$PNG2" '{"nim":"2310933002","passwordLama":"penghuni123","passwordBaru":"1234567"}' "BVA: password baru 7 karakter"
nid; uji "$ID" 200 POST auth/change-password "$PNG2" '{"nim":"2310933002","passwordLama":"penghuni123","passwordBaru":"12345678"}' "BVA: password baru 8 karakter"
nid; uji "$ID" 200 POST auth/login "" '{"nim":"2310933002","password":"12345678"}' "Login dengan password baru"
nid; uji "$ID" 400 POST auth/change-password "$PNG2" '{"nim":"2310933002","passwordLama":"12345678","passwordBaru":""}' "Password baru kosong"
HASH1=$(sql "SELECT Password FROM user WHERE NIM='2310933001'")
nid; uji "$ID" "400|401|403" POST auth/change-password "$PNG2" '{"nim":"2310933001","passwordLama":"penghuni123","passwordBaru":"dibajak123"}' "Mengganti password orang lain lewat body nim"
[ "$HASH1" = "$(sql "SELECT Password FROM user WHERE NIM='2310933001'")" ] && echo "   password 2310933001 TIDAK berubah" | tee -a "$BUKTI/$LAST_ID.txt" || echo "   !! password 2310933001 BERUBAH" | tee -a "$BUKTI/$LAST_ID.txt"
# kembalikan password 2310933002
curl -s -o /dev/null -X POST -H "Authorization: Bearer $PNG2" -H "Content-Type: application/json" --data-binary '{"nim":"2310933002","passwordLama":"12345678","passwordBaru":"penghuni123"}' "$BASE/auth/change-password"

echo "== F1.8 Reset password oleh admin"
curl -s -o /dev/null -X POST -H "Authorization: Bearer $PNG2" -H "Content-Type: application/json" --data-binary '{"nim":"2310933002","passwordLama":"penghuni123","passwordBaru":"ubahsendiri1"}' "$BASE/auth/change-password"
nid; uji "$ID" 200 POST penghuni/reset-password "$ADM" '{"nim":"2310933002","adminNim":"admin","adminPassword":"admin123"}' "Admin reset password"
nid; uji "$ID" 200 POST auth/login "" '{"nim":"2310933002","password":"penghuni123"}' "Login dengan password bawaan setelah reset"
nid; uji "$ID" "400|401|403" POST penghuni/reset-password "$ADM" '{"nim":"2310933002","adminNim":"admin","adminPassword":"salah"}' "Konfirmasi password admin salah"
nid; uji "$ID" 403 POST penghuni/reset-password "$FAS" '{"nim":"2310933002","adminNim":"2310936001","adminPassword":"fasil123"}' "Fasil mereset password"
nid; uji "$ID" 403 POST penghuni/reset-password "$PNG" '{"nim":"2310933002","adminNim":"admin","adminPassword":"admin123"}' "Penghuni mereset password (mengatasnamakan admin)"
nid; uji "$ID" 404 POST penghuni/reset-password "$ADM" '{"nim":"0000000000","adminNim":"admin","adminPassword":"admin123"}' "Reset NIM tidak terdaftar"

echo "== F1.9 Foto profil"
printf '{"nim":"2310933001","fotoProfil":"%s"}' "$(data_url "$FIX/foto.jpg")" > "$TMP/pf_jpg.json"
printf '{"nim":"2310933001","fotoProfil":"%s"}' "$(data_url "$FIX/foto.png")" > "$TMP/pf_png.json"
printf '{"nim":"2310933001","fotoProfil":"%s"}' "$(data_url "$FIX/foto.gif")" > "$TMP/pf_gif.json"
printf '{"nim":"2310933001","fotoProfil":"data:image/jpeg;base64,%s"}' "$(base64 -w0 "$FIX/palsu.jpg")" > "$TMP/pf_palsu.json"
printf '{"nim":"2310933001","fotoProfil":"%s"}' "$(data_url "$FIX/foto_6mb.jpg")" > "$TMP/pf_besar.json"
printf '{"nim":"2310933002","fotoProfil":"%s"}' "$(data_url "$FIX/foto.jpg")" > "$TMP/pf_orang.json"
nid; uji "$ID" 200 POST auth/profile-photo "$PNG" "@$TMP/pf_jpg.json" "Foto JPEG valid"
nid; uji "$ID" 200 POST auth/profile-photo "$PNG" "@$TMP/pf_png.json" "Foto PNG valid"
nid; uji "$ID" 400 POST auth/profile-photo "$PNG" "@$TMP/pf_gif.json" "Format GIF"
nid; uji "$ID" 400 POST auth/profile-photo "$PNG" "@$TMP/pf_palsu.json" "Bukan gambar (teks berlabel JPEG)"
nid; uji "$ID" "400|413" POST auth/profile-photo "$PNG" "@$TMP/pf_besar.json" "Ukuran 6 MB"
nid; uji "$ID" 400 POST auth/profile-photo "$PNG" '{"nim":"2310933001","fotoProfil":""}' "Foto kosong"
FOTO2=$(sql "SELECT IFNULL(MD5(Foto_profil),'NULL') FROM user WHERE NIM='2310933002'" 2>/dev/null || echo "?")
nid; uji "$ID" "200|403" POST auth/profile-photo "$PNG" "@$TMP/pf_orang.json" "Mengganti foto orang lain lewat body nim"
echo "   Foto 2310933002 sebelum=$FOTO2 sesudah=$(sql "SELECT IFNULL(MD5(Foto_profil),'NULL') FROM user WHERE NIM='2310933002'" 2>/dev/null || echo '?')" | tee -a "$BUKTI/$LAST_ID.txt"

echo "== F1.10 Impor penghuni (UI), F1.11 cari/filter/paginasi (UI)"
for s in impor-template impor-salah impor-valid cari filter-gedung filter-status paginasi; do nid; node "$DIR_UJI/ui-modul1.js" "$s" "$ID" >> /dev/null; tail -1 "$HASIL/$MODUL.tsv" | cut -f1,4,5; done

echo "== F1.12 Endpoint seeder tanpa login (DB uji)"
nid; uji "$ID" "401|403" GET seed "" "" "GET seed tanpa token"
nid; uji "$ID" "401|403" POST seed "" "" "POST seed tanpa token"
