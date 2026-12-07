# Menjalankan ulang pengujian Black Box dari PowerShell.
# Skenario ditulis dalam Bash (curl) agar satu sumber; skrip ini memanggilnya lewat Git Bash.
# Pemakaian:
#   $env:BACKEND_UJI = 'C:\path\backend_uji'      # salinan backend yang .env-nya mengarah ke asrama_test
#   $env:PLAYWRIGHT  = 'C:\path\node_modules\playwright-core'   # bila tidak terpasang global
#   .\jalankan-blackbox.ps1 modul1 modul2
param([string[]]$Modul = @())

$bash = @("$env:ProgramFiles\Git\bin\bash.exe", "${env:ProgramFiles(x86)}\Git\bin\bash.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $bash) { Write-Error 'Git Bash tidak ditemukan. Pasang Git for Windows terlebih dahulu.'; exit 1 }
if (-not $env:BACKEND_UJI) { Write-Error 'Set $env:BACKEND_UJI ke folder backend uji terlebih dahulu.'; exit 1 }
if ($env:DB_UJI -eq 'absensi_asrama') { Write-Error 'Menolak: DB_UJI mengarah ke basis data asli.'; exit 1 }

$skrip = Join-Path $PSScriptRoot 'jalankan-blackbox.sh'
& $bash $skrip @Modul
exit $LASTEXITCODE
