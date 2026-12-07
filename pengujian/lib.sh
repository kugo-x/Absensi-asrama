#!/usr/bin/env bash
# Pustaka pengujian Black Box — dipakai oleh jalankan-blackbox.sh
# Setiap skenario: kirim permintaan dengan curl, simpan permintaan & respons mentah ke bukti/<ID>.txt,
# dan catat ID, kode yang diharapkan, kode aktual, serta pesan ke hasil/<modul>.tsv.

BASE="${BASE:-http://localhost:8080/api}"
DIR_UJI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUKTI="$DIR_UJI/bukti"
HASIL="$DIR_UJI/hasil"
FIX="$DIR_UJI/fixtures"
TMP="$DIR_UJI/.tmp"
mkdir -p "$BUKTI" "$HASIL" "$TMP"
MODUL="${MODUL:-umum}"

# Potong nilai panjang (base64 foto) agar bukti tetap terbaca
ringkas() { sed -E 's/("[^"]{0,40})[A-Za-z0-9+\/=]{200,}/\1…[base64 dipotong]/g'; }

# pesan(): ambil pesan dari respons JSON (messages.error / message / error)
pesan() {
  php -r '$j=json_decode(stream_get_contents(STDIN),true); if(!is_array($j)){echo "(bukan JSON)";exit;}
    $m=$j["messages"]["error"]??$j["message"]??$j["error"]??($j["status"]??"");
    if(is_array($m))$m=json_encode($m,JSON_UNESCAPED_UNICODE); echo str_replace(["\t","\n"]," ",(string)$m);'
}

# nid: ID skenario berikutnya (urut sesuai tabel), disimpan di $ID
N_ID=${N_ID:-0}
nid() { N_ID=$((N_ID+1)); ID=$(printf 'BB-%s-%02d' "${PREFIX:-M1}" "$N_ID"); }

# uji ID HARAPAN METODE PATH TOKEN [BODY|@berkas] [KETERANGAN]
#   HARAPAN: kode HTTP yang diharapkan, boleh beberapa dipisah "|" (mis. "400|422")
uji() {
  local id="$1" harap="$2" metode="$3" path="$4" token="$5" body="${6:-}" ket="${7:-}"
  local out="$TMP/$id.body" hdr=()
  [ -n "$token" ] && hdr+=(-H "Authorization: Bearer $token")
  local data=()
  if [ -n "$body" ]; then
    hdr+=(-H "Content-Type: application/json")
    if [[ "$body" == @* ]]; then data=(--data-binary "$body"); else data=(--data-binary "$body"); fi
  fi
  local kode
  local tipe
  read -r kode tipe < <(curl -s -o "$out" -w "%{http_code} %{content_type}" -X "$metode" "${hdr[@]}" "${data[@]}" "$BASE/$path")
  local psn; psn=$(pesan < "$out")
  {
    echo "ID        : $id"
    echo "Waktu     : $(date '+%Y-%m-%d %H:%M:%S')"
    [ -n "$ket" ] && echo "Keterangan: $ket"
    echo "--- PERMINTAAN ---"
    echo "$metode $BASE/$path"
    [ -n "$token" ] && echo "Authorization: Bearer ${token:0:24}…"
    if [ -n "$body" ]; then
      echo "Content-Type: application/json"; echo
      if [[ "$body" == @* ]]; then ringkas < "${body:1}"; echo; else echo "$body" | ringkas; fi
    fi
    echo "--- RESPONS ---"
    echo "HTTP $kode"
    [ -n "$tipe" ] && echo "Content-Type: $tipe"
    if [[ "$tipe" =~ ^(image|application/pdf|application/octet) ]]; then
      echo "[isi biner tidak ditampilkan: $(wc -c < "$out") byte, tanda awal: $(head -c 8 "$out" | od -An -tx1 | tr -s ' ')]"
    else
      head -c 4000 "$out" | ringkas; echo
    fi
    echo "--- KODE DIHARAPKAN: $harap ---"
  } > "$BUKTI/$id.txt"
  local st="Gagal"; [[ "|$harap|" == *"|$kode|"* ]] && st="Berhasil"
  printf '%s\t%s\t%s\t%s\t%s\n' "$id" "$harap" "$kode" "$st" "$psn" >> "$HASIL/$MODUL.tsv"
  printf '%-14s harap=%-8s aktual=%s %-8s %s\n' "$id" "$harap" "$kode" "$st" "${psn:0:90}"
  LAST_BODY="$out"; LAST_KODE="$kode"; LAST_ID="$id"
}

# catat ID HARAPAN AKTUAL STATUS PESAN — hasil skenario non-HTTP (UI, command, gabungan)
catat() { printf '%s	%s	%s	%s	%s
' "$1" "$2" "$3" "$4" "$5" >> "$HASIL/$MODUL.tsv"; printf '%-14s %-8s %s
' "$1" "$4" "${5:0:100}"; }

# uji_auth ID METODE PATH: tanpa token, token rusak, token kedaluwarsa → semuanya harus 401
uji_auth() {
  local id="$1" metode="$2" path="$3" isi="${4:-}" k1 k2 k3 body=() f="$BUKTI/$1.txt"
  [ -z "$isi" ] && isi='{}'
  [ "$metode" = POST ] && body=(-H "Content-Type: application/json" --data-binary "$isi")
  k1=$(curl -s -o "$TMP/a1" -w "%{http_code}" -X "$metode" "${body[@]}" "$BASE/$path")
  k2=$(curl -s -o "$TMP/a2" -w "%{http_code}" -X "$metode" -H "Authorization: Bearer $RUSAK" "${body[@]}" "$BASE/$path")
  k3=$(curl -s -o "$TMP/a3" -w "%{http_code}" -X "$metode" -H "Authorization: Bearer $KADALUWARSA" "${body[@]}" "$BASE/$path")
  {
    echo "ID        : $id"; echo "Waktu     : $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Keterangan: $metode /$path tanpa token, token rusak, token kedaluwarsa"
    [ "$metode" = POST ] && echo "Body      : $isi"
    for i in 1 2 3; do
      local lbl=("" "tanpa token" "token rusak (tanda tangan diubah)" "token kedaluwarsa (exp di masa lalu)"); local k; eval "k=\$k$i"
      echo "--- PERMINTAAN $i: ${lbl[$i]} ---"; echo "$metode $BASE/$path"
      [ $i -gt 1 ] && echo "Authorization: Bearer …"
      echo "--- RESPONS $i ---"; echo "HTTP $k"; head -c 600 "$TMP/a$i"; echo
    done
    echo "--- KODE DIHARAPKAN: 401 / 401 / 401 ---"
  } > "$f"
  local st=Gagal; [ "$k1$k2$k3" = 401401401 ] && st=Berhasil
  printf '%s	%s	%s	%s	%s
' "$id" "401/401/401" "$k1/$k2/$k3" "$st" "$metode /$path" >> "$HASIL/$MODUL.tsv"
  printf '%-14s %-6s %-28s %s/%s/%s %s
' "$id" "$metode" "/$path" "$k1" "$k2" "$k3" "$st"
}

# token NIM SANDI → cetak token login
token() {
  curl -s -X POST -H "Content-Type: application/json" --data-binary "{\"nim\":\"$1\",\"password\":\"$2\"}" "$BASE/auth/login" \
    | php -r '$j=json_decode(stream_get_contents(STDIN),true); echo $j["token"]??"";'
}

# json_foto BERKAS → data URL base64 dari berkas gambar
data_url() { php -r '$f=$argv[1]; $t=mime_content_type($f)?:"application/octet-stream"; echo "data:$t;base64,".base64_encode(file_get_contents($f));' "$1"; }

# Ambil nilai dari respons terakhir dengan ekspresi PHP atas $j
ambil() { php -r '$j=json_decode(file_get_contents($argv[1]),true); echo '"$1"';' "$LAST_BODY"; }

sql() { "${MYSQL:-/c/laragon/bin/mysql/mysql-8.4.3-winx64/bin/mysql.exe}" -uroot "${DB_UJI:-asrama_test}" -N -e "$1"; }
