# Budi Security Lab

AI agent (Budi / OpenClaw) di WhatsApp yang menjalankan **scan keamanan defensif** terhadap target latihan yang diizinkan, lalu mengirim ringkasan berbahasa Indonesia.

> ⚠️ **Hanya untuk target milik sendiri atau yang memberi izin tertulis.** Memindai sistem tanpa izin pemiliknya melanggar hukum (di Indonesia: UU ITE). Proyek ini dirancang untuk mencegah hal itu, bukan memfasilitasinya.

## Prinsip: pengaman di kode, bukan di prompt

Proyek ini lahir dari **insiden nyata**: seorang anggota grup WhatsApp pernah menyuruh Budi memasang MongoDB, dan Budi menjalankannya. Pelajarannya: **instruksi di prompt bisa ditembus; pengaman harus ditegakkan oleh kode.**

Pendekatan ini terinspirasi dokumentasi [dsh-superagent](https://github.com/deepseek-ai/dsh-superagent-prototype): *"The host enforces allowed lists; messages cannot change those permissions."*

```mermaid
flowchart TD
    W[Louis via WhatsApp<br/>chat pribadi saja] --> B[Budi / OpenClaw<br/>skill security-scan]
    B --> S{scan.ps1<br/>GERBANG}
    S -->|target tak terdaftar| X[DITOLAK + dicatat]
    S -->|jenis scan tak diizinkan| X
    S -->|izin kedaluwarsa| X
    S -->|input mengandung karakter aneh| X
    S -->|lolos| R[Jalankan alat<br/>profil terkunci]
    R --> N[nmap / nuclei / ZAP baseline]
    N --> O[Laporan + audit.log]
    O --> B
    B -->|ringkasan Indonesia| W
```

## Lapisan pengaman

| Lapisan | Mekanisme |
|---|---|
| Target | Hanya nama dari `targets.json`; alamat bebas ditolak |
| Jenis scan | Dikunci per target (mis. `scanme` hanya `nmap`) |
| Opsi alat | Ditetapkan di dalam `scan.ps1`, tak bisa diubah via chat |
| Injeksi perintah | `ValidatePattern` menolak karakter seperti `;` sebelum eksekusi |
| Izin kedaluwarsa | Field `expires` per target |
| Jejak audit | Setiap percobaan (termasuk yang ditolak) masuk `audit.log` |
| Akses grup | `exec` & `fs` dilarang di grup; scan hanya via chat pribadi |
| Pembersihan | Sisa proses ZAP (Java, Firefox headless) dimatikan otomatis |

## Alat

| Alat | Peran | Beban |
|---|---|---|
| **Nmap** | Port & deteksi layanan | Ringan |
| **Nuclei** | Cek cepat kerentanan diketahui (template) | Ringan |
| **ZAP baseline** | Scan web pasif (mengamati, tanpa serangan) | Sedang |

ZAP *active scan* sengaja **tidak** disertakan untuk pemanggilan via WhatsApp — terlalu berat dan mengirim serangan nyata. Itu hanya dijalankan manual.

## Target latihan

- **Ruang Seduh** — aplikasi web milik sendiri
- **OWASP Juice Shop** — aplikasi yang sengaja dibuat rentan untuk latihan
- **scanme.nmap.org** — host latihan resmi dari pembuat Nmap
- Target berizin — hanya dengan izin tertulis pemilik, dengan `expires`

## Isi repo

```
security/scan.ps1              # gerbang: allowlist, validasi, audit, pembersihan
security/targets.example.json  # contoh daftar target (isi asli di-gitignore)
openclaw/skills/security-scan/ # skill Budi
```

`targets.json` asli, folder `reports/`, dan `audit.log` sengaja **tidak** di-commit (berisi target & temuan nyata).

## Keterbatasan yang jujur

- Budi berjalan di akun Windows yang sama dengan operator, jadi secara teknis masih bisa diminta mengedit script via chat pribadi. Pemisahan kuat butuh akun OS terpisah. Untuk tahap ini, pengamanannya adalah: hanya operator yang punya chat pribadi, aturan skill, dan `audit.log`.
- Scanner otomatis menghasilkan false positive; hasil selalu perlu diverifikasi manusia.

## Yang saya pelajari

- Menegakkan otorisasi di kode, bukan di prompt (pelajaran dari insiden nyata)
- Etika & hukum pentest: izin tertulis, scope, masa berlaku
- Membedakan scan pasif vs aktif dan dampaknya
- Membaca output Nmap/Nuclei/ZAP dan menerjemahkannya jadi laporan yang bisa ditindaklanjuti
- Membersihkan proses latar belakang agar tak membebani sistem


## Blue team: Budi sebagai detektor MITRE ATT&CK

Selain scan ofensif terotorisasi, Budi memantau laptop operator sendiri dan melaporkan teknik ATT&CK yang terdeteksi — laporan harian otomatis ke WhatsApp.

```mermaid
flowchart TD
    S[Scheduled Task 07.00] --> H[POST /hooks/agent]
    H --> B[Budi / skill deteksi-attack]
    B --> D[detect.ps1 - hanya membaca]
    D --> A[Autostart: bandingkan vs baseline]
    D --> L[Service/Task/Port: heuristik lokasi]
    D --> P[Defender, log, login: cek langsung]
    A --> F[findings.json]
    L --> F
    P --> F
    F --> B
    B -->|laporan ATT&CK Indonesia| W[WhatsApp]
```

### Teknik yang dideteksi

| ATT&CK | Taktik | Sinyal |
|---|---|---|
| T1547.001 | Persistence | Autostart baru (Run key / Startup) |
| T1053.005 | Persistence | Scheduled task dari lokasi mencurigakan |
| T1543.003 | Persistence | Service dari lokasi mencurigakan |
| T1571 | Command and Control | Listener dari lokasi mencurigakan |
| T1562.001 | Defense Evasion | Microsoft Defender dimatikan |
| T1070.001 | Defense Evasion | Security log dibersihkan (perlu admin) |
| T1110 | Credential Access | Lonjakan login gagal (perlu admin) |

### Keputusan desain

- **Deteksi perubahan untuk yang stabil, heuristik untuk yang dinamis.** Autostart (Run key) stabil, jadi entri baru vs baseline = sinyal nyata. Service, task, dan port di Windows terus buka-tutup sendiri, jadi "baru" terlalu berisik — dipakai heuristik lokasi binary (Temp/Downloads/Public = mencurigakan; System32/Program Files = normal).
- **Melawan alarm palsu.** Pola `\AppData\` sempat menandai auto-updater sah (WPS Office, Zoom). Dipersempit ke Temp/Downloads/Public. Trade-off jujur: malware yang menetap di `AppData\Roaming` tidak tertangkap tanpa daftar-putih penerbit atau cek tanda tangan digital — itu dicatat sebagai peningkatan lanjutan, bukan diklaim sudah ada.
- **Hanya membaca.** Detektor tidak pernah mengubah sistem. Budi berjalan non-admin, jadi cek log mendalam ditandai "perlu admin", tidak dipaksakan.
- **Divalidasi dengan simulasi aman.** Diuji dengan menanam Run key palsu ke `calc.exe` (teknik T1547.001), memastikan terdeteksi, lalu dihapus — pola yang sama dengan Atomic Red Team.

### Isi

```
detect/detect.ps1            # detektor read-only
detect/kirim-laporan.ps1     # pemicu laporan harian via hook OpenClaw
openclaw/skills/deteksi-attack/SKILL.md
```

`baseline.json`, `findings.json`, dan laporan tidak di-commit (berisi detail sistem operator).


## Co-pilot bug bounty terotorisasi (scope-lock tingkat kernel)

Kelanjutan dari target latihan: Budi membantu **bug bounty yang terotorisasi** sebagai *co-pilot* — recon/enumerasi/triase lalu **menyusun draft temuan**, dengan prinsip yang sama (**pengaman di kode, bukan di prompt**), tapi dinaikkan ke tingkat kernel.

- **Jembatan scope-lock `recon-bb.py`:** outbound diizinkan **tetapi dikunci hanya ke host in-scope**, dipaksakan kernel (netns + veth + NAT + allowlist iptables), dengan **self-test fail-closed** (canary non-allowlist harus terblokir, kalau tidak run dibatalkan), **resolusi nama tanpa DNS** (anti-exfil), rate-limit, batas waktu/output, dan dijalankan sebagai user tak-berhak + auto-teardown.
- **Draft-only & gerbang manusia:** Budi tidak pernah submit dan tidak memilih target sendiri; manusia memvalidasi, menetapkan severity, dan mengirim.
- **Jujur:** kalau tak ada bukti, Budi menyatakan "tidak ada temuan" dengan bukti — tidak mengarang. Pada engagement nyata terotorisasi (termasuk uji **IDOR lintas-akun dua-akun** pada API REST), dan menghormati batas seperti **anti-bot pada login** (tidak diterobos).

Detail metodologi, perilaku yang terbukti, dan pelajaran rekayasa ada di **[`bugbounty/`](bugbounty/)**.

```
bugbounty/recon-bb.py                      # jembatan scope-lock (kernel-enforced)
bugbounty/skills/kerjakan-bugbounty/       # skill co-pilot (draft-only, scope-strict)
bugbounty/README.md                        # tulisan portofolio lengkap
```

> Detail target/engagement tidak dibahas (menghormati aturan program & disclosure terms). Berkas akun uji, kunci jawaban, dan log run **tidak** di-commit.
