// Skenario UI Modul 1 — dijalankan per skenario: node ui-modul1.js <skenario> <ID>
// Menulis bukti/<ID>.txt (langkah & pengamatan), bukti/<ID>.png (tangkapan layar), dan satu baris ke hasil/modul1.tsv
const { chromium } = require(process.env.PLAYWRIGHT || 'playwright-core')
const fs = require('fs')
const path = require('path')
const { execSync } = require('child_process')
const XLSX = require(path.resolve(__dirname, '../frontend/node_modules/xlsx'))
const ExcelJS = require(path.resolve(__dirname, '../frontend/node_modules/exceljs'))

const [skenario, ID] = process.argv.slice(2)
const URL = process.env.FRONTEND || 'http://localhost:5173'
const CHROME = process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe'
const BUKTI = path.join(__dirname, 'bukti'), HASIL = path.join(__dirname, 'hasil'), TMP = path.join(__dirname, '.tmp')
const sql = q => execSync(`"${process.env.MYSQL || 'C:/laragon/bin/mysql/mysql-8.4.3-winx64/bin/mysql.exe'}" -uroot ${process.env.DB_UJI || 'asrama_test'} -N -e ${JSON.stringify(q)}`).toString().trim()
const log = []
const catat = t => log.push(t)

async function masuk(b, nim, sandi, opsi = {}) {
  const ctx = await b.newContext({ viewport: { width: 1440, height: 950 }, acceptDownloads: true, ...opsi })
  const p = await ctx.newPage()
  p.on('pageerror', e => catat('!! Galat JavaScript di halaman: ' + e.message.split(String.fromCharCode(10))[0]))
  await p.goto(URL)
  await p.fill('#login-nim', nim); await p.fill('#login-sandi', sandi)
  catat(`Buka ${URL}, isi NIM "${nim}" dan kata sandi, tekan Enter`)
  await p.keyboard.press('Enter')
  await p.locator('aside nav').waitFor({ timeout: 60000 })
  await p.waitForTimeout(1500)
  await p.locator('button[aria-label="Tutup pemberitahuan"]').click().catch(() => {})
  return p
}
const menu = async (p, n) => { await p.locator('aside nav button').filter({ hasText: n }).first().dispatchEvent('click'); await p.waitForTimeout(1800); catat(`Buka menu "${n}"`) }
const menuAda = async (p, n) => (await p.locator('aside nav button').filter({ hasText: n }).count()) > 0

const S = {
  async 'login-admin'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    const ok = await menuAda(p, 'Data Penghuni') && await menuAda(p, 'Log Aktivitas') && !(await menuAda(p, 'Presensi Mandiri'))
    catat(`Menu tampil: ${(await p.locator('aside nav button').allInnerTexts()).map(t => t.split('\n')[0]).join(', ')}`)
    return [p, ok, 'Masuk ke halaman Admin (menu Data Penghuni, Log Aktivitas)', ok ? 'Halaman Admin tampil dengan menu khusus admin' : 'Menu tidak sesuai peran admin']
  },
  async 'login-fasil'(b) {
    const p = await masuk(b, '2310936001', 'fasil123')
    const ok = await menuAda(p, 'Dashboard Fasil') && await menuAda(p, 'Validasi Foto') && !(await menuAda(p, 'Data Penghuni'))
    catat(`Menu tampil: ${(await p.locator('aside nav button').allInnerTexts()).map(t => t.split('\n')[0]).join(', ')}`)
    return [p, ok, 'Masuk ke halaman Fasil (Dashboard Fasil, Validasi Foto)', ok ? 'Halaman Fasil tampil dengan menu khusus fasil' : 'Menu tidak sesuai peran fasil']
  },
  async 'login-penghuni'(b) {
    const p = await masuk(b, '2310933001', 'penghuni123')
    const ok = await menuAda(p, 'Presensi Mandiri') && await menuAda(p, 'Pengajuan Izin') && !(await menuAda(p, 'Data Penghuni'))
    catat(`Menu tampil: ${(await p.locator('aside nav button').allInnerTexts()).map(t => t.split('\n')[0]).join(', ')}`)
    return [p, ok, 'Masuk ke halaman Penghuni (Presensi Mandiri, Pengajuan Izin)', ok ? 'Halaman Penghuni tampil dengan menu khusus penghuni' : 'Menu tidak sesuai peran penghuni']
  },
  async logout(b) {
    const p = await masuk(b, '2310933001', 'penghuni123')
    await p.locator('aside button[aria-label="Keluar akun"]').last().click()
    catat('Klik "Keluar Akun"')
    await p.locator('#login-nim').waitFor({ timeout: 10000 })
    const token = await p.evaluate(() => Object.keys(localStorage).filter(k => /token/i.test(k)).map(k => localStorage.getItem(k)).filter(Boolean).length)
    catat(`Form login tampil kembali; token tersimpan: ${token}`)
    await p.reload(); await p.waitForTimeout(1500)
    const tetapLogin = await p.locator('#login-nim').count() === 1
    catat(`Setelah muat ulang halaman, form login ${tetapLogin ? 'tetap tampil' : 'tidak tampil'}`)
    const ok = token === 0 && tetapLogin
    return [p, ok, 'Kembali ke halaman login, sesi dihapus', ok ? 'Kembali ke form login dan token dihapus; muat ulang tetap di halaman login' : 'Sesi tidak terhapus']
  },
  async refresh(b) {
    const p = await masuk(b, '2310933001', 'penghuni123')
    await p.reload(); await p.waitForTimeout(3000)
    catat('Muat ulang (refresh) halaman')
    const ok = await menuAda(p, 'Presensi Mandiri') && await p.locator('#login-nim').count() === 0
    return [p, ok, 'Tetap login di halaman Penghuni setelah refresh', ok ? 'Setelah refresh tetap di halaman Penghuni tanpa login ulang' : 'Kembali ke halaman login']
  },
  async 'impor-template'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    await menu(p, 'Data Penghuni')
    await p.getByRole('button', { name: 'Impor', exact: true }).click(); await p.waitForTimeout(600)
    catat('Klik tombol "Impor", lalu "Unduh template (.xlsx)"')
    const [dl] = await Promise.all([p.waitForEvent('download', { timeout: 60000 }), p.getByRole('button', { name: /Unduh template/ }).click()])
    const f = path.join(TMP, 'template-impor.xlsx'); await dl.saveAs(f)
    const wb = new ExcelJS.Workbook(); await wb.xlsx.readFile(f)
    const sheet = wb.worksheets.map(w => w.name)
    const kepala = wb.getWorksheet('Data').getRow(1).values.slice(1)
    catat(`Berkas: ${dl.suggestedFilename()}; sheet: ${sheet.join(', ')}; kolom Data: ${kepala.join(' | ')}`)
    const ok = ['Data', 'Contoh', 'Petunjuk', 'Daftar Kamar'].every(s => sheet.includes(s)) && kepala[0] === 'NIM'
    return [p, ok, 'Template .xlsx terunduh berisi sheet Data, Contoh, Petunjuk, Daftar Kamar', ok ? `Template terunduh (${sheet.join(', ')})` : 'Template tidak lengkap']
  },
  async 'impor-salah'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    await menu(p, 'Data Penghuni')
    await p.getByRole('button', { name: 'Impor', exact: true }).click(); await p.waitForTimeout(600)
    const f = path.join(TMP, 'salah.csv'); fs.writeFileSync(f, 'Nama,Kelas\nBudi,A\n')
    await p.locator('input[aria-label="Berkas impor penghuni"]').setInputFiles(f)
    catat('Pilih berkas salah.csv (kolom "Nama,Kelas", tidak sesuai template)')
    const al = p.locator('[role=alert]'); await al.waitFor({ timeout: 30000 })
    const teks = (await al.innerText()).trim(); catat(`Peringatan: "${teks}"`)
    const nonaktif = await p.getByRole('button', { name: /^Impor/ }).last().isDisabled()
    catat(`Tombol Impor nonaktif: ${nonaktif}`)
    const ok = /tidak sesuai template/i.test(teks) && nonaktif
    return [p, ok, 'Muncul peringatan berkas tidak sesuai template, data tidak diimpor', ok ? `Peringatan "${teks.slice(0, 70)}…", tombol Impor nonaktif` : 'Tidak ada peringatan']
  },
  async 'impor-valid'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    await menu(p, 'Data Penghuni')
    await p.getByRole('button', { name: 'Impor', exact: true }).click(); await p.waitForTimeout(600)
    const tpl = path.join(TMP, 'template-impor.xlsx')
    const wb = XLSX.readFile(tpl)
    XLSX.utils.sheet_add_aoa(wb.Sheets['Data'], [
      ['2410939001', 'Impor Uji Satu', 'L', 'impor1@student.unand.ac.id', '081200000001', 'Padang', '103-PA'],
      ['2310933001', 'NIM Sudah Ada', 'L', '', '', '', ''],
    ], { origin: 'A2' })
    const f = path.join(TMP, 'impor-isi.xlsx'); XLSX.writeFile(wb, f)
    await p.locator('input[aria-label="Berkas impor penghuni"]').setInputFiles(f)
    catat('Pilih berkas template berisi 2 baris: 2410939001 (valid, kamar 103-PA) dan 2310933001 (NIM sudah terdaftar)')
    await p.getByText(/baris siap diimpor/).waitFor({ timeout: 30000 })
    catat(`Pratinjau: "${(await p.getByText(/baris siap diimpor/).first().innerText()).replace(/\s+/g, ' ')}"`)
    await p.getByRole('button', { name: /^Impor 1 penghuni/ }).click()
    await p.getByText(/baris berhasil diimpor/).waitFor({ timeout: 90000 })
    const hasil = (await p.getByText(/baris berhasil diimpor/).first().innerText()).trim()
    const db = sql("SELECT CONCAT(Nama,'/',IFNULL(Nomor_kamar,'-')) FROM user WHERE NIM='2410939001'")
    catat(`Hasil: "${hasil}"; DB: ${db}`)
    const ok = /1 dari 2/.test(hasil) && db === 'Impor Uji Satu/103-PA'
    return [p, ok, '1 baris valid diimpor, baris NIM duplikat dilewati dengan alasan', ok ? `"${hasil}"; baris 3 dilewati (NIM sudah terdaftar)` : `Hasil tidak sesuai: ${hasil} / DB ${db}`]
  },
  async cari(b) {
    const p = await masuk(b, 'admin', 'admin123')
    await menu(p, 'Data Penghuni')
    await p.fill('input[placeholder^="Cari nama, NIM"]', 'Budi'); await p.waitForTimeout(600)
    catat('Ketik "Budi" pada kolom pencarian')
    const baris = await p.locator('table tbody tr').allInnerTexts()
    catat(`Baris tampil: ${baris.length} — ${baris.map(t => t.split('\n')[0]).join('; ')}`)
    const ok = baris.length > 0 && baris.every(t => /Budi/.test(t))
    return [p, ok, 'Hanya penghuni yang mengandung kata "Budi" yang tampil', ok ? `${baris.length} baris tampil, semuanya "Budi Santoso"` : 'Hasil pencarian tidak sesuai']
  },
  async 'filter-gedung'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    await menu(p, 'Data Penghuni')
    await p.locator('select[aria-label="Gedung"]').first().selectOption('Asrama Putra B'); await p.waitForTimeout(600)
    catat('Pilih filter gedung "Asrama Putra B"')
    const baris = await p.locator('table tbody tr').allInnerTexts()
    const harap = sql("SELECT COUNT(*) FROM user u JOIN kamar k ON k.Nomor_kamar=u.Nomor_kamar WHERE k.Id_Gedung=2 AND u.Status_aktif='Aktif' AND u.Role IN ('Mahasiswa','Fasil')")
    catat(`Baris tampil: ${baris.length} (DB: ${harap}) — ${baris.map(t => t.replace(/\s+/g, ' ').slice(0, 60)).join('; ')}`)
    const ok = baris.length === Number(harap) && baris.every(t => /Putra B/.test(t))
    return [p, ok, 'Hanya penghuni Asrama Putra B yang tampil', ok ? `${baris.length} baris, semuanya Asrama Putra B` : 'Filter gedung tidak sesuai']
  },
  async 'filter-status'(b) {
    const p = await masuk(b, 'admin', 'admin123')
    await menu(p, 'Data Penghuni')
    await p.getByText('Nonaktif / keluar').first().click(); await p.waitForTimeout(700)
    catat('Klik ubin "Nonaktif / keluar"')
    const baris = await p.locator('table tbody tr').allInnerTexts()
    catat(`Baris tampil: ${baris.length} — ${baris.map(t => t.split('\n')[0]).join('; ')}`)
    const ok = baris.length >= 1 && baris.some(t => /Siti Aminah/.test(t)) && baris.every(t => /Non-?aktif/i.test(t))
    return [p, ok, 'Hanya akun nonaktif yang tampil (Siti Aminah)', ok ? `${baris.length} baris nonaktif tampil termasuk Siti Aminah` : 'Filter status tidak sesuai']
  },
  async paginasi(b) {
    const p = await masuk(b, 'admin', 'admin123')
    await menu(p, 'Data Penghuni')
    const hal1 = await p.locator('table tbody tr').allInnerTexts()
    const info1 = await p.getByText(/Menampilkan \d+–\d+ dari \d+/).first().innerText()
    await p.getByRole('button', { name: /Berikutnya/ }).first().click(); await p.waitForTimeout(600)
    const hal2 = await p.locator('table tbody tr').allInnerTexts()
    const info2 = await p.getByText(/Menampilkan \d+–\d+ dari \d+/).first().innerText()
    catat(`Halaman 1: ${hal1.length} baris ("${info1}"); klik "Berikutnya"; halaman 2: ${hal2.length} baris ("${info2}")`)
    const ok = hal1.length === 8 && hal2.length > 0 && hal2[0] !== hal1[0]
    return [p, ok, 'Halaman 1 berisi 8 baris; tombol Berikutnya menampilkan data berikutnya', ok ? `Halaman 1: 8 baris, halaman 2: ${hal2.length} baris berbeda` : 'Paginasi tidak sesuai']
  },
}

;(async () => {
  const b = await chromium.launch({ executablePath: CHROME })
  let st = 'Gagal', harap = '-', aktual = ''
  try {
    const [p, ok, h, a] = await S[skenario](b)
    harap = h; aktual = a; st = ok ? 'Berhasil' : 'Gagal'
    await p.screenshot({ path: path.join(BUKTI, `${ID}.png`) })
  } catch (e) {
    aktual = 'Galat saat menjalankan skenario: ' + e.message.split('\n')[0]
  }
  fs.writeFileSync(path.join(BUKTI, `${ID}.txt`), [`ID        : ${ID}`, `Waktu     : ${new Date().toLocaleString('id-ID')}`, `Skenario  : UI — ${skenario}`, '--- LANGKAH & PENGAMATAN ---', ...log, '--- HARAPAN ---', harap, '--- HASIL ---', `${st}: ${aktual}`, `Tangkapan layar: ${ID}.png`].join('\n') + '\n')
  fs.appendFileSync(path.join(HASIL, 'modul1.tsv'), [ID, harap, 'UI', st, aktual].join('\t') + '\n')
  console.log(`${ID} ${st} ${aktual}`)
  await b.close()
})()
