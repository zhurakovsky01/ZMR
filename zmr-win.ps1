# Zecnero (ZMR) для Windows: ставит xmrig-zecnero в C:\zecnero, создаёт zmr.bat и запускает майнинг.
# Запуск (обычный PowerShell, права админа скрипт запросит сам):
# [Net.ServicePointManager]::SecurityProtocol='Tls12'; irm https://github.com/zhurakovsky01/ZMR/raw/refs/heads/main/zmr-win.ps1 | iex
& {
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Self = 'https://github.com/zhurakovsky01/ZMR/raw/refs/heads/main/zmr-win.ps1'
$Dir  = 'C:\zecnero'
$Zip  = 'xmrig-zecnero-windows-x86_64.zip'
$Url  = "https://downloads.zecnero.org/mainnet-v1.0.0/$Zip"
$Sha  = '1DA140A2ADDCA6CFDAD931897E902A2E71B0CD75D476300EC075EEE04ADE6438'
$Pool = 'zmr.rabidmining.com:9033'

function Say($t)  { Write-Host "[ZMR] $t" -ForegroundColor Green }
function Fail($t) { Write-Host "[ZMR] ОШИБКА: $t" -ForegroundColor Red; Read-Host 'Enter - выход' | Out-Null }

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$admin = ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
  Say 'Нужны права администратора, открываю новое окно...'
  Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -Command `"[Net.ServicePointManager]::SecurityProtocol='Tls12'; irm '$Self' | iex`""
  return
}

try {
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

  $wallet = (Read-Host 'Адрес кошелька ZMR (nu1...)').Trim()
  if ($wallet -notmatch '^nu1[0-9a-z]{40,}$') { throw 'адрес должен начинаться с nu1 (адрес N1... пул не принимает)' }

  $cores = [Environment]::ProcessorCount
  $def = [Math]::Max(1, $cores - 2)
  $t = Read-Host "Сколько потоков CPU занять (всего $cores, Enter = $def)"
  if ([string]::IsNullOrWhiteSpace($t)) { $threads = $def } else { $threads = [int]$t }
  if ($threads -lt 1 -or $threads -gt $cores) { throw "число потоков должно быть от 1 до $cores" }

  New-Item -ItemType Directory -Force $Dir | Out-Null
  try { Add-MpPreference -ExclusionPath $Dir; Say "Папка $Dir добавлена в исключения Защитника" }
  catch { Say "Защитник не ответил (другой антивирус?) - добавь $Dir в исключения вручную" }

  Say 'Скачиваю xmrig-zecnero...'
  Invoke-WebRequest $Url -OutFile "$Dir\$Zip" -UseBasicParsing
  if ((Get-FileHash "$Dir\$Zip" -Algorithm SHA256).Hash -ne $Sha) { throw 'контрольная сумма архива не совпала' }
  Expand-Archive "$Dir\$Zip" -DestinationPath $Dir -Force
  Remove-Item "$Dir\$Zip" -Force
  if (-not (Test-Path "$Dir\xmrig-zecnero.exe")) { throw 'xmrig-zecnero.exe пропал - его удалил антивирус' }
  Say 'Майнер скачан и проверен'

  $bat = @"
@echo off
REM ZMR (Zecnero) - xmrig-zecnero
net session >nul 2>&1 || (powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs" & exit /b)
cd /d "%~dp0"
xmrig-zecnero.exe -o $Pool -u $wallet.%COMPUTERNAME% -a rx/zecnero2 -t $threads
pause
"@
  $bat = $bat -replace "`r?`n", "`r`n"
  Set-Content -Path "$Dir\zmr.bat" -Value $bat -Encoding ASCII
  Say "Создан $Dir\zmr.bat (потоков: $threads, воркер: $env:COMPUTERNAME)"

  Say 'Запускаю майнер в отдельном окне. Дальше запускай двойным кликом C:\zecnero\zmr.bat'
  Start-Process "$Dir\zmr.bat"
}
catch { Fail $_.Exception.Message; return }

Read-Host 'Enter - закрыть это окно' | Out-Null
}
