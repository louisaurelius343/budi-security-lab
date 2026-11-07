param([switch]$Baseline, [string]$RequestedBy='manual')
$ErrorActionPreference='SilentlyContinue'
$Base='D:\labs\detect'

function Get-Autoruns {
  $keys=@(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce',
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce',
    'HKLM:\SOFTWARE\Wow6432Node\Microsoft\Windows\CurrentVersion\Run'
  )
  foreach($k in $keys){ $p=Get-ItemProperty $k; if($p){ $p.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' } | ForEach-Object { "$k :: $($_.Name) = $($_.Value)" } } }
  Get-CimInstance Win32_StartupCommand | ForEach-Object { "Startup :: $($_.Name) = $($_.Command)" }
}
function Get-Tasks { Get-ScheduledTask | ForEach-Object { "$($_.TaskPath)$($_.TaskName)" } }
function Get-Svcs  { Get-CimInstance Win32_Service | ForEach-Object { "$($_.Name) = $($_.PathName)" } }
function Get-Ports {
  Get-NetTCPConnection -State Listen | Where-Object { $_.LocalPort -lt 49152 } | ForEach-Object {
    $pn = (Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName
    "{0} ({1})" -f $_.LocalPort, $pn
  } | Sort-Object -Unique
}

if($Baseline){
  [ordered]@{ created=(Get-Date).ToString('s'); autoruns=@(Get-Autoruns); tasks=@(Get-Tasks); services=@(Get-Svcs); ports=@(Get-Ports) } |
    ConvertTo-Json -Depth 5 | Set-Content -Encoding UTF8 "$Base\baseline.json"
  Write-Output "Baseline disimpan."; exit 0
}
if(-not (Test-Path "$Base\baseline.json")){ Write-Output "Belum ada baseline. Jalankan dulu dengan -Baseline"; exit 1 }

$bl=Get-Content "$Base\baseline.json" -Raw | ConvertFrom-Json
$find=@()
function Add-Find($id,$t,$s,$d){ $script:find += [ordered]@{ attack=$id; teknik=$t; severity=$s; detail=$d } }

Compare-Object $bl.autoruns @(Get-Autoruns) | Where-Object SideIndicator -eq '=>' | ForEach-Object { Add-Find 'T1547.001' 'Autostart baru (Run key/Startup)' 'tinjau' $_.InputObject }
Get-ScheduledTask | ForEach-Object {
  $exe = ($_.Actions | ForEach-Object { $_.Execute }) -join ';'
  if($exe -match '\\Temp\\|\\Downloads\\|\\Users\\Public\\'){ Add-Find 'T1053.005' 'Scheduled task dari lokasi mencurigakan' 'tinggi' ("{0}{1} -> {2}" -f $_.TaskPath, $_.TaskName, $exe) }
}
Get-CimInstance Win32_Service | ForEach-Object {
  if($_.PathName -match '\\Temp\\|\\Downloads\\|\\Users\\Public\\'){ Add-Find 'T1543.003' 'Service dari lokasi mencurigakan' 'tinggi' ("{0} = {1}" -f $_.Name, $_.PathName) }
}
Get-NetTCPConnection -State Listen | Where-Object { $_.LocalPort -lt 49152 } | ForEach-Object {
  $pr = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
  if($pr -and $pr.Path -match '\\Temp\\|\\Downloads\\|\\AppData\\Local\\Temp\\|\\Users\\Public\\'){ Add-Find 'T1571' 'Port listen dari lokasi mencurigakan' 'tinggi' ("{0} oleh {1} di {2}" -f $_.LocalPort, $pr.ProcessName, $pr.Path) }
}

$mp=Get-MpComputerStatus
if($mp -and -not $mp.RealTimeProtectionEnabled){ Add-Find 'T1562.001' 'Defender real-time OFF' 'tinggi' 'Perlindungan real-time Microsoft Defender nonaktif' }

function Get-Sec($id){
  try { ,@(Get-WinEvent -FilterHashtable @{LogName='Security'; Id=$id; StartTime=(Get-Date).AddDays(-1)} -ErrorAction Stop) }
  catch { if($_.Exception.Message -match 'No events were found|Tidak ada'){ return ,@() } else { throw } }
}
try {
  $c = Get-Sec 1102
  if($c.Count -gt 0){ Add-Find 'T1070.001' 'Security log dibersihkan' 'tinggi' "$($c.Count) kejadian 24 jam terakhir" }
  $fl = Get-Sec 4625
  if($fl.Count -ge 10){ Add-Find 'T1110' 'Banyak login gagal' 'tinjau' "$($fl.Count) login gagal 24 jam terakhir" }
} catch { Add-Find 'info' 'Log Security perlu admin' 'info' 'Jalankan PowerShell sebagai Administrator untuk cek penghapusan log dan login gagal' }

[ordered]@{ time=(Get-Date).ToString('s'); by=$RequestedBy; jumlah=$find.Count; temuan=$find } | ConvertTo-Json -Depth 5 | Set-Content -Encoding UTF8 "$Base\findings.json"
if($find.Count -eq 0){ Write-Output "BERSIH: tidak ada perubahan mencurigakan vs baseline." }
else { Write-Output "TEMUAN: $($find.Count)"; $find | ForEach-Object { Write-Output "[$($_.severity)] $($_.attack) $($_.teknik): $($_.detail)" } }



