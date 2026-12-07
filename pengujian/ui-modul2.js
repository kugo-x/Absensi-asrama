// Skenario UI Modul 2 (peta) — node ui-modul2.js <skenario> <ID>
const { chromium } = require(process.env.PLAYWRIGHT || 'playwright-core')
const fs = require('fs')
const path = require('path')

const [skenario, ID] = process.argv.slice(2)
const URL = process.env.FRONTEND || 'http://localhost:5173'
const CHROME = process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe'
const BUKTI = path.join(__dirname, 'bukti'), HASIL = path.join(__dirname, 'hasil')
const log = []
const catat = t => log.push(t)

async function masuk(b, nim, sandi) {
  const p = await (await b.newContext({ viewport: { width: 1440, height: 950 } })).newPage()
  p.on('pageerror', e => catat('!! Galat JavaScript di halaman: ' + e.message.split(String.fromCharCode(10))[0]))
  await p.goto(URL)
  await p.fill('#login-nim', nim); await p.fill('#login-sandi', sandi)
  catat(`Masuk sebagai ${nim}`)
  await p.keyboard.press('Enter')
  await p.locator('aside nav').waitFor({ timeout: 60000 }); await p.waitForTimeout(1500)
  await p.locator('button[aria-label="Tutup pemberitahuan"]').click().catch(() => {})
  return p
}
const menu = async (p, n) => { await p.locator('aside nav button').filter({ hasText: n }).first().dispatchEvent('click'); await p.waitForTimeout(1800); catat(`Buka menu "${n}"`) }
// Nilai koordinat yang tampil di form: isian angka dan teks berpola koordinat
const koordinat = p => p.evaluate(() => {
  const isi = [...document.querySelectorAll('.fixed input')].map(i => i.value).filter(v => /^-?\d+\.\d{4,}$/.test(v))
  const teks = [...document.querySelectorAll('.fixed')].map(e => e.innerText).join(' ').match(/-?\d+\.\d{4,}/g) || []
  return [...isi, ...teks].join(', ')
})
async function klikPeta(p) {
  const peta = p.locator('.fixed .leaflet-container').first()
  await peta.waitFor({ timeout: 20000 }); await peta.scrollIntoViewIfNeeded(); await p.waitForTimeout(1500)
  const kotak = await peta.boundingBox()
  const sebelum = await koordinat(p)
  await p.mouse.click(kotak.x + kotak.width * 0.25, kotak.y + kotak.height * 0.3)
  await p.waitForTimeout(800)
  const sesudah = await koordinat(p)
  catat(`Koordinat sebelum klik: ${sebelum || '(kosong)'}`)
  catat('Klik pada peta (25% dari kiri, 30% dari atas)')
  catat(`Koordinat sesudah klik: ${sesudah || '(kosong)'}`)
  return [sebelum, sesudah]
}

const S = {
  async 'peta-gedung'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    await menu(p, 'Gedung & Kamar')
    await p.locator('button[aria-label="Edit Asrama Putra B"]').first().click(); await p.waitForTimeout(800)
    catat('Klik tombol Edit pada "Asrama Putra B"')
    const [a, z] = await klikPeta(p)
    const ok = !!z && a !== z
    return [p, ok, 'Klik pada peta memindahkan titik dan mengubah koordinat gedung di form', ok ? 'Koordinat di form berubah sesuai titik yang diklik' : 'Koordinat tidak berubah']
  },
  async 'peta-event'(b) {
    const p = await masuk(b, '2310936001', 'fasil123')
    await menu(p, 'Event Gedung')
    await p.getByRole('button', { name: /Buat Event/ }).first().click(); await p.waitForTimeout(800)
    catat('Klik "Buat Event"')
    const [a, z] = await klikPeta(p)
    const ok = !!z && a !== z
    return [p, ok, 'Klik pada peta menentukan titik lokasi event di form', ok ? 'Koordinat lokasi event di form berubah sesuai titik yang diklik' : 'Koordinat tidak berubah']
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
  fs.appendFileSync(path.join(HASIL, 'modul2.tsv'), [ID, harap, 'UI', st, aktual].join('\t') + '\n')
  console.log(`${ID} ${st} ${aktual}`)
  await b.close()
})()
