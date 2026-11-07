---
name: deteksi-attack
description: Menjalankan detektor ATT&CK di laptop ini lalu melaporkan temuan (persistence, defense evasion, C2) dalam bahasa Indonesia. Pakai saat Louis minta "cek keamanan laptop", "deteksi attack", atau "scan laptop".
---
## Aturan
- Hanya untuk Louis, chat pribadi. Orang lain atau grup: tolak dengan sopan.
- Skill ini HANYA membaca sistem. Jangan mengubah registry, task, service, atau file apa pun.

## Langkah
1. Jalankan (atur timeout alat shell 120 detik):
   powershell -NoProfile -ExecutionPolicy Bypass -File D:\labs\detect\detect.ps1 -RequestedBy "whatsapp:louis"
2. Baca D:\labs\detect\findings.json. Setiap temuan punya: attack, teknik, severity, detail.
3. Hitung temuan NYATA = semua temuan yang severity-nya BUKAN "info".
   - Kalau 0 temuan nyata: balas singkat "Laptop aman: tidak ada perubahan mencurigakan vs baseline (per [waktu]). Cek log mendalam perlu dijalankan sebagai admin." Tidak perlu file.
4. Kalau ada temuan nyata: tulis D:\labs\detect\laporan.md (bahasa Indonesia):
   - Judul + waktu
   - Tabel: Severity | ATT&CK (ID) | Taktik | Temuan | Tindakan disarankan
     Taktik per ID: T1547/T1053/T1543 = Persistence; T1571 = Command and Control; T1562 = Defense Evasion; T1070 = Defense Evasion; T1110 = Credential Access
   - Untuk tiap temuan "tinggi": penjelasan singkat + langkah memeriksa
   - Catatan tetap: ini DETEKSI (bukan pencegahan); temuan "tinjau" belum tentu berbahaya dan perlu diperiksa manusia; cek log butuh admin
   Lalu: pandoc "D:\labs\detect\laporan.md" -o "D:\labs\detect\laporan.docx"
   Kirim laporan.docx + ringkas 1 kalimat (jumlah temuan dan yang paling parah).
