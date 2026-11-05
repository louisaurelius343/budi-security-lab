param(
  [Parameter(Mandatory)][ValidatePattern('^[a-z0-9-]{1,32}$')][string]$Target,
  [Parameter(Mandatory)][ValidateSet('nmap','nuclei','zap')][string]$Type,
  [string]$RequestedBy = 'manual',
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$Base = 'D:\labs\security'
$cfg = Get-Content "$Base\targets.json" -Raw | ConvertFrom-Json
$t = $cfg.$Target

function Write-Audit($status, $detail) {
  $line = [ordered]@{ time=(Get-Date).ToString('s'); target=$Target; type=$Type; by=$RequestedBy; dryRun=[bool]$DryRun; status=$status; detail=$detail } | ConvertTo-Json -Compress
  Add-Content -Encoding UTF8 "$Base\audit.log" $line
}

if (-not $t) { Write-Audit 'DITOLAK' 'target tidak ada di daftar'; Write-Output "DITOLAK: target '$Target' tidak ada di daftar yang diizinkan."; exit 2 }
if ($t.types -notcontains $Type) { Write-Audit 'DITOLAK' 'jenis scan tidak diizinkan'; Write-Output "DITOLAK: scan '$Type' tidak diizinkan untuk '$Target'."; exit 2 }

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$Out = "D:\labs\reports\$stamp-$Target-$Type"
New-Item -ItemType Directory -Force $Out | Out-Null

switch ($Type) {
  'nmap' {
    $a = @('-sV','-T3','--host-timeout','5m','-oN',"$Out\nmap.txt",'-oX',"$Out\nmap.xml")
    if ($t.ports) { $a += @('-p', $t.ports) } else { $a += @('--top-ports','100') }
    $a += $t.host
    $cmd = 'nmap ' + ($a -join ' ')
  }
  'nuclei' {
    $a = @('-u',$t.url,'-ud','D:\labs\nuclei-templates','-severity','low,medium,high,critical','-rl','20','-c','10','-timeout','10','-jsonl','-o',"$Out\nuclei.jsonl",'-silent')
    $cmd = 'nuclei ' + ($a -join ' ')
  }
  'zap' {
    $plan = @"
env:
  contexts:
    - name: target
      urls: ["$($t.url)"]
  parameters:
    failOnError: true
    progressToStdout: true
jobs:
  - type: spider
    parameters:
      maxDuration: 1
      maxDepth: 3
  - type: passiveScan-wait
    parameters:
      maxDuration: 2
  - type: report
    parameters:
      template: traditional-html
      reportDir: $Out
      reportFile: zap
  - type: report
    parameters:
      template: traditional-json
      reportDir: $Out
      reportFile: zap
"@
    if (-not $DryRun) { New-Item -ItemType Directory -Force $Out | Out-Null; Set-Content -Encoding UTF8 "$Out\plan.yaml" $plan }
    $cmd = "zap.bat -cmd -autorun $Out\plan.yaml"
  }
}

if ($DryRun) { Write-Audit 'DRY-RUN' $cmd; Write-Output "DRY-RUN (tidak dijalankan): $cmd"; exit 0 }

New-Item -ItemType Directory -Force $Out | Out-Null
Write-Audit 'MULAI' $cmd
try {
  switch ($Type) {
    'nmap'   { & nmap @a | Out-Null }
    'nuclei' { & nuclei @a | Out-Null }
    'zap'    {
      Push-Location 'C:\Program Files\ZAP\Zed Attack Proxy'
      try { & .\zap.bat -cmd -autorun "$Out\plan.yaml" | Out-File "$Out\zap-console.txt" -Encoding UTF8 } finally { Pop-Location }
    }
  }
  Write-Audit 'SELESAI' $Out
  Write-Output "SELESAI. Hasil di: $Out"
}
catch { Write-Audit 'GAGAL' $_.Exception.Message; Write-Output "GAGAL: $($_.Exception.Message)"; exit 1 }
finally {
  if ($Type -eq 'zap') {
    Get-CimInstance Win32_Process -Filter "Name='java.exe'" | Where-Object { $_.CommandLine -match 'zap' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Get-CimInstance Win32_Process -Filter "Name='firefox.exe'" | Where-Object { $_.CommandLine -match 'marionette|headless|rust_mozprofile' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
  }
}


