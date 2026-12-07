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
  async 'riwayat-izin'(b) {
    const p = await masuk(b, '2600000001', 'penghuni123')
    await menu(p, 'Riwayat Saya')
    const baris = (await p.locator('table tbody tr').allInnerTexts()).map(t => t.replace(/\s+/g, ' '))
    const subuh = baris.filter(t => /Sesi Subuh/.test(t))
    catat(`Baris Sesi Subuh di log riwayat: ${subuh.join(' || ').slice(0, 220) || '(tidak ada)'}`)
    const ok = subuh.some(t => /(^|[^A-Za-z])Izin([^A-Za-z]|$)/.test(t))
    return [p, ok, 'Riwayat penghuni menunjukkan sesi Subuh hari ini berstatus Izin', ok ? 'Log riwayat menampilkan Sesi Subuh hari ini berstatus "Izin"' : 'Status Izin tidak tampil']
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
  fs.appendFileSync(path.join(HASIL, 'alur.tsv'), [ID, harap, 'UI', st, aktual].join('\t') + '\n')
  console.log(`${ID} ${st} ${aktual}`)
  await b.close()
})()
