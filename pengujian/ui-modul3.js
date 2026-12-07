// Skenario UI Modul 3 — node ui-modul3.js <skenario> <ID>
const { chromium } = require(process.env.PLAYWRIGHT || 'playwright-core')
const fs = require('fs')
const path = require('path')
const { execSync } = require('child_process')

const [skenario, ID] = process.argv.slice(2)
const URL = process.env.FRONTEND || 'http://localhost:5173'
const CHROME = process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe'
const BUKTI = path.join(__dirname, 'bukti'), HASIL = path.join(__dirname, 'hasil')
const sql = q => execSync(`"${process.env.MYSQL || 'C:/laragon/bin/mysql/mysql-8.4.3-winx64/bin/mysql.exe'}" -uroot ${process.env.DB_UJI || 'asrama_test'} -N -e ${JSON.stringify(q)}`).toString().trim()
const log = []
const catat = t => log.push(t)
const hariIni = new Date().toLocaleDateString('sv-SE')

async function masuk(b, nim, sandi) {
  const p = await (await b.newContext({ viewport: { width: 1440, height: 950 } })).newPage()
  p.on('pageerror', e => catat('!! Galat JavaScript di halaman: ' + e.message.split(String.fromCharCode(10))[0]))
  await p.goto(URL)
  await p.fill('#login-nim', nim); await p.fill('#login-sandi', sandi)
  catat(`Masuk sebagai ${nim}`)
  await p.keyboard.press('Enter')
  await p.locator('aside nav').waitFor({ timeout: 60000 }); await p.waitForTimeout(2500)
  await p.locator('button[aria-label="Tutup pemberitahuan"]').click().catch(() => {})
  return p
}
const menu = async (p, n) => { await p.locator('aside nav button').filter({ hasText: n }).first().dispatchEvent('click'); await p.waitForTimeout(2000); catat(`Buka menu "${n}"`) }
async function bukaNotif(p) {
  await p.locator('button[aria-label^="Notifikasi"]').first().click(); await p.waitForTimeout(1200)
  catat('Buka panel notifikasi (ikon lonceng)')
  return p.evaluate(() => [...document.querySelectorAll('.fixed li, [role=dialog] li')].map(l => l.innerText.replace(/\s+/g, ' ').trim()).filter(Boolean))
}

const S = {
  async dashboard(b) {
    const p = await masuk(b, '2590000001', 'penghuni123')
    const semua = (await p.locator('main').innerText()).replace(/\s+/g, ' ')
    const i = semua.indexOf('Presensi Hari Ini')
    const teks = i >= 0 ? semua.slice(i, i + 260) : ''
    const db = sql(`SELECT CONCAT(Sesi,':',Status) FROM presensi WHERE NIM='2590000001' AND Tanggal='${hariIni}' AND Sesi='Subuh'`)
    catat(`Kartu "Presensi Hari Ini": ${teks.slice(0, 200)}`)
    catat(`Data DB: ${db}`)
    const ok = /Sesi Subuh[^]{0,60}Hadir/.test(teks)
    return [p, ok, 'Dashboard menampilkan status sesi hari ini (Subuh: Hadir) sesuai data', ok ? 'Kartu "Presensi Hari Ini" menampilkan Sesi Subuh berstatus Hadir' : 'Status sesi tidak tampil/tidak sesuai']
  },
  async riwayat(b) {
    const p = await masuk(b, '2590000001', 'penghuni123')
    await menu(p, 'Riwayat Saya')
    const baris = await p.locator('table tbody tr').allInnerTexts()
    const hariIniTampil = baris.filter(t => /Sesi Subuh/.test(t))
    catat(`Baris log tampil: ${baris.length}; contoh: ${(hariIniTampil[0] || baris[0] || '').replace(/\s+/g, ' ').slice(0, 140)}`)
    const ok = hariIniTampil.length > 0
    return [p, ok, 'Halaman Riwayat menampilkan log presensi termasuk sesi hari ini', ok ? `Log riwayat tampil (${baris.length} baris) termasuk Sesi Subuh hari ini` : 'Log riwayat tidak memuat presensi hari ini']
  },
  async pengingat(b) {
    const p = await masuk(b, '2590000097', 'penghuni123')
    await p.waitForTimeout(2000)
    const isi = await bukaNotif(p)
    catat(`Isi notifikasi: ${isi.slice(0, 5).join(' || ').slice(0, 300)}`)
    const ok = isi.some(t => /Sesi Subuh segera ditutup/i.test(t))
    return [p, ok, 'Muncul pengingat "Sesi Subuh segera ditutup" karena sesi tutup ≤ 15 menit lagi dan belum presensi', ok ? 'Notifikasi "Sesi Subuh segera ditutup" tampil' : 'Pengingat tidak tampil']
  },
  async 'sering-alpa'(b) {
    const p = await masuk(b, '2310936001', 'fasil123')
    await p.waitForTimeout(2000)
    const isi = await bukaNotif(p)
    const sering = isi.filter(t => /sering tidak hadir/i.test(t))
    catat(`Notifikasi "sering tidak hadir": ${sering.length} — ${sering.slice(0, 3).join(' || ').slice(0, 300)}`)
    await p.keyboard.press('Escape')
    await menu(p, 'Rekap Kehadiran')
    const ditegur = await p.getByText('Perlu ditegur').count()
    catat(`Label "Perlu ditegur" di Rekap Kehadiran: ${ditegur}`)
    const ok = sering.length > 0 && ditegur > 0
    return [p, ok, 'Fasil mendapat peringatan penghuni yang Tidak Hadir ≥ ambang (ambang diset 1)', ok ? `${sering.length} notifikasi "sering tidak hadir" & label "Perlu ditegur" tampil` : 'Peringatan tidak tampil']
  },
}

;(async () => {
  const b = await chromium.launch({ executablePath: CHROME })
  let st = 'Gagal', harap = '-', aktual = ''
  try {
    const [p, ok, h, a] = await S[skenario](b)
    harap = h; aktual = a; st = ok ? 'Berhasil' : 'Gagal'
    await p.screenshot({ path: path.join(BUKTI, `${ID}.png`) })
  } catch (e) { aktual = 'Galat saat menjalankan skenario: ' + e.message.split('\n')[0] }
  fs.writeFileSync(path.join(BUKTI, `${ID}.txt`), [`ID        : ${ID}`, `Waktu     : ${new Date().toLocaleString('id-ID')}`, `Skenario  : UI — ${skenario}`, '--- LANGKAH & PENGAMATAN ---', ...log, '--- HARAPAN ---', harap, '--- HASIL ---', `${st}: ${aktual}`, `Tangkapan layar: ${ID}.png`].join('\n') + '\n')
  fs.appendFileSync(path.join(HASIL, 'modul3.tsv'), [ID, harap, 'UI', st, aktual].join('\t') + '\n')
  console.log(`${ID} ${st} ${aktual}`)
  await b.close()
})()
