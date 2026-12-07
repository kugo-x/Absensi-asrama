// Skenario UI Modul 4 — node ui-modul4.js <skenario> <ID>
const { chromium } = require(process.env.PLAYWRIGHT || 'playwright-core')
const fs = require('fs')
const path = require('path')
const { execSync } = require('child_process')
const ExcelJS = require(path.resolve(__dirname, '../frontend/node_modules/exceljs'))

const [skenario, ID] = process.argv.slice(2)
const URL = process.env.FRONTEND || 'http://localhost:5173'
const CHROME = process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe'
const BUKTI = path.join(__dirname, 'bukti'), HASIL = path.join(__dirname, 'hasil'), TMP = path.join(__dirname, '.tmp')
const sql = q => execSync(`"${process.env.MYSQL || 'C:/laragon/bin/mysql/mysql-8.4.3-winx64/bin/mysql.exe'}" -uroot ${process.env.DB_UJI || 'asrama_test'} -N -e ${JSON.stringify(q)}`).toString().trim()
const log = []
const catat = t => log.push(t)

async function masuk(b, nim, sandi) {
  const p = await (await b.newContext({ viewport: { width: 1440, height: 950 }, acceptDownloads: true })).newPage()
  p.on('pageerror', e => catat('!! Galat JavaScript di halaman: ' + e.message.split(String.fromCharCode(10))[0]))
  await p.goto(URL)
  await p.fill('#login-nim', nim); await p.fill('#login-sandi', sandi)
  catat(`Masuk sebagai ${nim}`)
  await p.keyboard.press('Enter')
  await p.locator('aside nav').waitFor({ timeout: 60000 }); await p.waitForTimeout(3000)
  await p.locator('button[aria-label="Tutup pemberitahuan"]').click().catch(() => {})
  return p
}
const menu = async (p, n) => { await p.locator('aside nav button').filter({ hasText: n }).first().dispatchEvent('click'); await p.waitForTimeout(2500); catat(`Buka menu "${n}"`) }
const teksMain = async p => (await p.locator('main').innerText()).replace(/\s+/g, ' ')
async function notif(p) {
  await p.locator('button[aria-label^="Notifikasi"]').first().click(); await p.waitForTimeout(1200)
  catat('Buka panel notifikasi (ikon lonceng)')
  return p.evaluate(() => [...document.querySelectorAll('.fixed li, [role=dialog] li')].map(l => l.innerText.replace(/\s+/g, ' ').trim()).filter(Boolean))
}
async function unduh(p, laporan, format) {
  const tombol = p.locator(`button[title="Unduh ${laporan} sebagai ${format}"]`).first()
  await tombol.scrollIntoViewIfNeeded()
  const [dl] = await Promise.all([p.waitForEvent('download', { timeout: 60000 }), tombol.click()])
  const f = path.join(TMP, `${ID}_${dl.suggestedFilename()}`); await dl.saveAs(f)
  catat(`Klik "${format}" pada "${laporan}" → berkas ${dl.suggestedFilename()} (${fs.statSync(f).size} byte)`)
  return f
}
const barisCsv = f => fs.readFileSync(f, 'utf8').replace(/^\uFEFF/, '').split(/\r?\n/).filter(Boolean)

const S = {
  async 'fasil-dashboard'(b) {
    const p = await masuk(b, '2310936001', 'fasil123')
    const t = await teksMain(p)
    catat(`Isi dashboard: ${t.slice(0, 260)}`)
    const ok = /Asrama Putra A/.test(t) && /Izin|Foto|Tren/i.test(t)
    return [p, ok, 'Dashboard Fasil tampil berisi ringkasan gedung binaannya (Asrama Putra A)', ok ? 'Dashboard Fasil tampil dengan ringkasan Asrama Putra A' : 'Dashboard tidak sesuai']
  },
  async 'fasil-rekap'(b) {
    const p = await masuk(b, '2310936001', 'fasil123')
    await menu(p, 'Rekap Kehadiran')
    const t = await teksMain(p)
    const namaA = sql("SELECT GROUP_CONCAT(u.Nama SEPARATOR '|') FROM user u JOIN kamar k ON k.Nomor_kamar=u.Nomor_kamar WHERE k.Id_Gedung=1 AND u.Role='Mahasiswa' AND u.Status_aktif='Aktif'").split('|')
    const namaLain = sql("SELECT GROUP_CONCAT(u.Nama SEPARATOR '|') FROM user u JOIN kamar k ON k.Nomor_kamar=u.Nomor_kamar WHERE k.Id_Gedung<>1 AND u.Role='Mahasiswa'").split('|')
    const adaA = namaA.filter(n => t.includes(n)), adaLain = namaLain.filter(n => t.includes(n))
    catat(`Penghuni Putra A tampil: ${adaA.length}/${namaA.length}; penghuni gedung lain tampil: ${adaLain.join(', ') || '-'}`)
    const ok = /Rekap Kehadiran Asrama Putra A/.test(t) && adaA.length === namaA.length && adaLain.length === 0
    return [p, ok, 'Rekap hanya memuat seluruh penghuni Asrama Putra A', ok ? `Rekap Asrama Putra A tampil (${adaA.length} penghuni, tanpa gedung lain)` : 'Rekap tidak sesuai']
  },
  async 'admin-dashboard'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    const t = await teksMain(p)
    const aktif = sql("SELECT COUNT(*) FROM user WHERE Role='Mahasiswa' AND Status_aktif='Aktif'")
    const m = t.match(/Penghuni\s+(\d+)/)
    catat(`Ubin dashboard: ${t.slice(0, 260)}`); catat(`Angka "Penghuni" di dashboard: ${m ? m[1] : '-'}; DB penghuni aktif: ${aktif}`)
    const ok = !!m && m[1] === aktif && /Kehadiran/.test(t)
    return [p, ok, 'Dashboard statistik admin tampil dan angkanya sesuai data', ok ? `Dashboard tampil; jumlah penghuni ${m[1]} sesuai DB` : 'Statistik tidak sesuai']
  },
  async 'laporan-csv'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    await menu(p, 'Laporan Rekap')
    const f = await unduh(p, 'Presensi Detail', 'CSV')
    const baris = barisCsv(f)
    catat(`Baris CSV: ${baris.length}; cuplikan: ${baris.slice(0, 3).join(' / ').slice(0, 250)}`)
    const ok = f.endsWith('.csv') && baris.length > 3
    return [p, ok, 'Berkas CSV laporan terunduh berisi data presensi', ok ? `CSV terunduh (${baris.length} baris)` : 'CSV tidak terunduh/kosong']
  },
  async 'filter-gedung'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    await menu(p, 'Laporan Rekap')
    await p.locator('main select[aria-label="Gedung"]').first().selectOption('Asrama Putra B'); await p.waitForTimeout(800)
    catat('Pilih filter gedung "Asrama Putra B" pada bilah saring laporan (atas)')
    catat(`Keterangan filter di halaman: ${(await teksMain(p)).match(/Seluruh gedung|Asrama Putra B/)?.[0] || '-'}`)
    const f = await unduh(p, 'Rekap per Penghuni', 'CSV')
    const baris = barisCsv(f)
    const data = baris.filter(l => /^"?\d+"?[,;]/.test(l) || /\d{7,}/.test(l))
    const lain = data.filter(l => /Asrama Putra A|Asrama Putri/.test(l))
    catat(`Baris data: ${data.length}; baris gedung lain: ${lain.length}; filter tercetak: ${baris.find(l => /Putra B/.test(l)) ? 'ya' : 'tidak'}`)
    const ok = data.length > 0 && lain.length === 0 && baris.some(l => /Putra B/.test(l))
    return [p, ok, 'Laporan hanya memuat penghuni Asrama Putra B', ok ? `Laporan berisi ${data.length} baris, semuanya Asrama Putra B` : 'Filter gedung tidak sesuai']
  },
  async 'filter-sesi'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    await menu(p, 'Laporan Rekap')
    await p.locator('main select[aria-label="Sesi"]').first().selectOption('Subuh'); await p.waitForTimeout(800)
    catat('Pilih filter sesi "Subuh"')
    const f = await unduh(p, 'Presensi Detail', 'CSV')
    const baris = barisCsv(f)
    const malam = baris.filter(l => /(^|[,;"])Malam([,;"]|$)/.test(l))
    const subuh = baris.filter(l => /(^|[,;"])Subuh([,;"]|$)/.test(l))
    catat(`Baris sesi Subuh: ${subuh.length}; baris sesi Malam: ${malam.length}`)
    const ok = subuh.length > 0 && malam.length === 0
    return [p, ok, 'Laporan Presensi Detail hanya memuat sesi Subuh', ok ? `${subuh.length} baris, semuanya sesi Subuh` : 'Filter sesi tidak sesuai']
  },
  async 'ekspor-pdf'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    await menu(p, 'Laporan Rekap')
    const f = await unduh(p, 'Rekap per Penghuni', 'PDF')
    const kepala = fs.readFileSync(f).subarray(0, 5).toString()
    catat(`Tanda tangan berkas: ${kepala}`)
    const ok = f.endsWith('.pdf') && kepala === '%PDF-'
    return [p, ok, 'Berkas PDF laporan terunduh dan valid', ok ? `PDF valid terunduh (${fs.statSync(f).size} byte)` : 'PDF tidak valid']
  },
  async 'ekspor-excel'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    await menu(p, 'Laporan Rekap')
    const f = await unduh(p, 'Rekap per Penghuni', 'Excel')
    const wb = new ExcelJS.Workbook(); await wb.xlsx.readFile(f)
    const ws = wb.worksheets[0]
    catat(`Sheet: ${wb.worksheets.map(w => w.name).join(', ')}; baris: ${ws.rowCount}; baris 1: ${String(ws.getRow(1).values.slice(1).join(' ')).slice(0, 80)}`)
    const ok = f.endsWith('.xlsx') && ws.rowCount > 5
    return [p, ok, 'Berkas Excel laporan terunduh dan dapat dibuka', ok ? `Excel valid (${ws.rowCount} baris)` : 'Excel tidak valid']
  },
  async 'grafik-tren'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    const potong = async () => { const t = await teksMain(p); const k = t.indexOf('Tren Kehadiran'); return k >= 0 ? t.slice(k, k + 220) : '' }
    const label7 = await potong()
    const tombol = p.getByRole('radio', { name: '12 minggu' }).first()
    await tombol.scrollIntoViewIfNeeded(); await tombol.click(); await p.waitForTimeout(1000)
    const label12 = await potong()
    const batang = await p.locator('main svg rect, main [class*="rounded-t"]').count()
    catat(`Grafik (7 hari): ${label7.slice(0, 170)}`); catat('Klik "12 minggu"'); catat(`Grafik (12 minggu): ${label12.slice(0, 170)}`); catat(`Elemen batang/grafik terdeteksi: ${batang}`)
    const ok = /Hadir/.test(label7) && label7 !== label12
    return [p, ok, 'Grafik tren tampil dan berganti saat rentang diubah', ok ? 'Grafik tren tampil; label berubah saat pilih 12 minggu' : 'Grafik tidak tampil/tidak berubah']
  },
  async 'notif-izin-baru'(b) {
    const p = await masuk(b, '2310936001', 'fasil123')
    const isi = await notif(p)
    const n = isi.filter(t => /Permohonan izin dari Dani Kurniawan/.test(t))
    catat(`Notifikasi izin: ${n.join(' || ').slice(0, 200) || '(tidak ada)'}`)
    return [p, n.length > 0, 'Fasil mendapat notifikasi permohonan izin baru dari penghuni gedungnya', n.length ? 'Notifikasi "Permohonan izin dari Dani Kurniawan" tampil' : 'Notifikasi tidak tampil']
  },
  async 'notif-keputusan'(b) {
    const p = await masuk(b, '2310933001', 'penghuni123')
    const isi = await notif(p)
    const n = isi.filter(t => /Izin Anda disetujui/.test(t))
    catat(`Notifikasi keputusan: ${n.join(' || ').slice(0, 200) || '(tidak ada)'}`)
    return [p, n.length > 0, 'Penghuni mendapat notifikasi keputusan izin', n.length ? 'Notifikasi "Izin Anda disetujui" tampil' : 'Notifikasi tidak tampil']
  },
  async 'notif-event'(b) {
    const p = await masuk(b, '2310933001', 'penghuni123')
    const isi = await notif(p)
    const n = isi.filter(t => /Event baru: Event Notifikasi Uji/.test(t))
    catat(`Notifikasi event: ${n.join(' || ').slice(0, 200) || '(tidak ada)'}`)
    return [p, n.length > 0, 'Penghuni mendapat notifikasi event baru di gedungnya', n.length ? 'Notifikasi "Event baru: Event Notifikasi Uji" tampil' : 'Notifikasi tidak tampil']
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
  fs.appendFileSync(path.join(HASIL, 'modul4.tsv'), [ID, harap, 'UI', st, aktual].join('\t') + '\n')
  console.log(`${ID} ${st} ${aktual}`)
  await b.close()
})()
