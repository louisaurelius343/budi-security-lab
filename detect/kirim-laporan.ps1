$cfg=@{}; Get-Content D:\budi\.openclaw\.env | ForEach-Object { if($_ -match "^\s*([^#=]+)=(.*)$"){ $cfg[$matches[1].Trim()]=$matches[2].Trim() } }
$body = @{
  message = "Jalankan skill deteksi-attack: periksa keamanan laptop dan laporkan. Kalau aman, balas satu kalimat; kalau ada temuan nyata, kirim laporan.docx."
  name = "deteksi-harian"; agentId = "main"; deliver = $true; channel = "whatsapp"; to = $cfg["WA_TUJUAN"]
} | ConvertTo-Json -Compress
try {
  Invoke-RestMethod -Method Post -Uri "http://127.0.0.1:18789/hooks/agent" -Headers @{ Authorization="Bearer $($cfg['OPENCLAW_HOOK_TOKEN'])"; "Idempotency-Key"="deteksi-$(Get-Date -Format yyyy-MM-dd)" } -ContentType "application/json" -Body $body
} catch { "$(Get-Date -Format s) gagal: $($_.Exception.Message)" | Add-Content D:\labs\detect\kirim.log }
