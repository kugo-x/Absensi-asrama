#!/usr/bin/env bash
# Mengembalikan basis data uji ke keadaan awal (migrasi + AsramaSeeder). Hanya untuk DB uji.
set -e
DB_UJI="${DB_UJI:-asrama_test}"
case "$DB_UJI" in absensi_asrama) echo "Menolak: basis data asli." >&2; exit 1;; esac
MYSQL="${MYSQL:-/c/laragon/bin/mysql/mysql-8.4.3-winx64/bin/mysql.exe}"
"$MYSQL" -uroot -e "DROP DATABASE IF EXISTS $DB_UJI; CREATE DATABASE $DB_UJI CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci"
cd "${BACKEND_UJI:?set BACKEND_UJI}"
grep -q "database.default.database = $DB_UJI" .env || { echo "Menolak: .env backend uji tidak mengarah ke $DB_UJI" >&2; exit 1; }
php spark migrate >/dev/null && php spark db:seed AsramaSeeder >/dev/null && echo "DB uji $DB_UJI siap."
