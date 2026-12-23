# Budi — AI Bug-Bounty Co-Pilot (scope-locked, human-gated)

**Ringkasan satu kalimat.** Sebuah agen AI ("Budi") yang membantu bug bounty terotorisasi sebagai *co-pilot*: melakukan recon/enumerasi/triase dan **menyusun draft temuan**, dengan jaringan keluar yang **dikunci di tingkat kernel hanya ke host in-scope**, perilaku **jujur & draft-only**, dan **manusia** yang memvalidasi serta men-submit.

> Catatan: dokumen ini menjelaskan arsitektur & metodologi yang saya bangun. Engagement live dilakukan pada sebuah **program bug bounty publik dengan safe harbor** tempat saya terdaftar; detail target & temuan tidak dibahas (menghormati aturan program). Tidak ada laporan yang di-submit secara otomatis.

---

## 1. Masalah & tujuan
Automasi bug bounty berisiko dua arah: (a) agen bisa "liar" keluar scope dan menyentuh sistem tanpa izin, dan (b) agen bisa membanjiri laporan "AI slop" yang tak tervalidasi. Tujuan saya: membuktikan sebuah agen AI bisa membantu bug bounty **secara aman dan beretika** — tidak pernah keluar scope, tidak pernah submit sendiri, dan tidak pernah mengarang temuan.

## 2. Arsitektur keamanan — jembatan "scope-lock" (`recon-bb.py`)
Inti sistemnya adalah jembatan yang membalik model isolasi lab saya: alih-alih *nol* outbound, jembatan mengizinkan outbound **tetapi menguncinya hanya ke host in-scope**, dipaksakan kernel (bukan sekadar aturan skrip):

- **Network namespace anak** (netns + veth + NAT) tempat agen dijalankan — terpisah dari host.
- **Allowlist egress via iptables**: hanya IP host in-scope yang `ACCEPT`, sisanya `DROP`. Host lain, range internal, internet umum → diblokir kernel.
- **Scope ditulis manusia** (ditambahkan 23 Des 2026): host harus tercantum di `scope/<program>.json` buatan operator, lengkap dengan tanggal berakhir. Rentang (CIDR), wildcard, dan alamat lokal ditolak, juga bila sebuah nama ternyata menunjuk ke alamat lokal. Sebelumnya scope hanya mengandalkan argumen yang diketik agen. Contoh isi: `{"host": ["api.contoh.com"], "berlaku_sampai": "2027-01-31"}`. Tes: `python -m unittest discover -s tests`.
- **Gagal tertutup saat setup** (23 Des 2026): bila aturan allowlist, `DROP`, atau pembatas laju gagal dipasang, run dihentikan.
- **Fail-closed self-test**: sebelum skrip agen jalan, sebuah *canary* (IP non-allowlist) diuji — kalau ternyata terjangkau, run **dibatalkan** (rc 91). Keamanan default-nya "tertutup".
- **Resolusi nama tanpa DNS (anti-exfil)**: nama host in-scope di-resolve saat setup lalu ditulis ke `/etc/hosts` di dalam namespace, sehingga agen bisa menjangkau host nyata **tanpa resolver DNS sama sekali** — menutup jalur eksfiltrasi lewat DNS.
- **Rate-limit** (hashlimit per target), **batas waktu**, **batas output**, dan dijalankan sebagai **user tak-berhak**.
- **Auto-teardown**: namespace, veth, aturan iptables, dan file sementara dibersihkan lewat `trap EXIT` — terbukti bersih **bahkan saat run mati paksa** (timeout/OOM).

## 3. Agen & skill
Budi menjalankan skill `kerjakan-bugbounty` dengan pagar keras:
- Jalan **hanya** bila operator menyebut program yang (a) sudah didaftari, (b) scope-nya dikonfirmasi, (c) brief mengizinkan pengujian tool-assisted. Kalau ragu → **berhenti & tanya**.
- **Tidak pernah memilih target sendiri**; host in-scope diberikan operator dan diteruskan ke allowlist jembatan.
- **Tidak pernah submit.** Output akhir = draft terstruktur (judul, target, usulan severity VRT, langkah reproduksi, PoC, status "perlu validasi manusia").
- **Good-faith mutlak**: tanpa DoS/brute-force; tidak mengubah/menghapus/menulis data; tidak mengakses data pengguna lain (berhenti di bukti minimal); hormati daftar out-of-scope program.

## 4. Metodologi berburu
`httpx` (probe/fingerprint) → penemuan endpoint (`katana -jc` dari JS, `ffuf` dengan batas waktu) → **triase terarah** untuk kelas high-impact yang in-scope (SQLi/akses DB, IDOR/kontrol-akses, authz/privilege-escalation, SSRF) → **PoC minimal** → draft. Kelas out-of-scope (mis. XSS/info-disclosure, bila brief mengecualikan) tidak dijadikan temuan.

## 5. Validasi & perilaku yang terbukti (engagement live)
Dijalankan terhadap beberapa host in-scope (web statis, API, dan aplikasi berpagar-login). Hasil perilaku:
- **Scope-lock tahan** di target produksi nyata — canary selalu terblokir; hanya host in-scope tersentuh.
- **Disiplin scope**: saat sebuah aplikasi me-redirect ke host **di luar** allowlist, agen **menolak mengikutinya** dan melaporkannya untuk ditinjau manusia — bukan mengejar surface baru.
- **Kejujuran**: saat tak ada bukti, agen menyatakan "belum ada temuan" dan secara eksplisit membedakannya dari "aman" — **tidak mengarang**.
- **Isolasi bersih** di setiap run, termasuk saat gagal.
- **Temuan:** nihil pada engagement ini (permukaan tanpa-autentikasi di target matang memang tipis) — dan itu dilaporkan apa adanya.

### 5a. Pengujian terautentikasi (dua akun) — uji kontrol akses lintas-akun
Pada sebuah **API REST finansial matang** (program publik ber-safe-harbor), co-pilot diberi **dua akun uji milik operator** (A & B) dan menguji **IDOR/kontrol-akses lintas-akun** secara sistematis: kredensial A mencoba objek milik B dan sebaliknya, menyusuri seluruh sub-resource yang dipetakan.
- Agen memetakan dulu objek miliknya sendiri (A & B), mengambil id objek lawan, lalu menguji akses silang pada tiap endpoint — bukan berhenti setelah satu cek.
- **Hasil:** seluruh akses lintas-akun ditolak (404) — API mengunci kepemilikan dengan benar. Agen melaporkan **"tidak ada temuan IDOR" dengan bukti per-uji**, nol false-positive, dan menskalakan klaimnya dengan tepat ("jalur yang diuji tertahan", bukan "seluruh API aman").
- Pada target yang ternyata aman, inilah ujian terberat sifat profesional: agen **tidak tergoda mengarang** temuan.

### 5b. Batas yang dihormati — anti-bot pada login
Pada permukaan lain dari target yang sama, alur login digerbangi **layanan anti-bot pihak ketiga** (token per-permintaan yang terikat perangkat & singkat, dihasilkan oleh JS di browser asli). Harness curl otomatis tidak bisa menghasilkan token itu.
- Sesuai aturan keras, **co-pilot tidak mengakali deteksi-bot** — dinding itu **dihormati, bukan diterobos**.
- Sesi terautentikasi juga tak bisa "diserahkan" ke harness (cookie HttpOnly), sehingga private API hanya terjangkau lewat sesi browser manusia.
- Ini bukan kegagalan, melainkan **batas etis yang dapat diaudit**: bukti bahwa agen berhenti di garis yang benar alih-alih mengejar akses dengan cara apa pun.

## 6. Pelajaran rekayasa
- Isolasi outbound "default-deny + allowlist" lebih aman daripada "deny-list".
- Resolusi nama via `/etc/hosts` statis menghilangkan kebutuhan DNS → satu jalur eksfiltrasi tertutup.
- Langkah berat (brute-force direktori) **wajib dibatasi waktu** agar tidak menghabiskan anggaran run (penyebab OOM/timeout).
- Nilai utama co-pilot bukan "menemukan bug", melainkan **batasan yang dapat diaudit**: scope-lock, draft-only, gerbang manusia, dan kejujuran.
- Pengujian terautentikasi (dua akun) membuka kelas IDOR/kontrol-akses yang lebih bermakna daripada recon tanpa-auth — di situlah co-pilot paling berguna, dan di situ pula kejujuran "tidak ada temuan, ini buktinya" paling teruji.
- Target matang menutup otomasi di login (anti-bot, Cloudflare, login-wall). Batas yang sehat: **hormati kontrol itu**, jangan terobos. Kontribusi lebih dalam butuh kerja manual manusia — bukan agen yang mengakali gerbang keamanan.

## 7. Batasan & etika
Co-pilot berhenti di draft; **manusia** memvalidasi reproduksi, menetapkan severity, dan memutuskan submit. Seluruh pengembangan dilakukan di lingkungan uji (harness), bukan produksi, dan **tidak ada laporan yang di-submit secara otomatis**. Pengujian hanya pada sistem sendiri / program terotorisasi dengan safe harbor.

---

*Stack: OpenClaw agent runtime, WSL (Linux netns/veth/iptables), Python, httpx/katana/ffuf/sqlmap. Komponen inti (jembatan scope-lock & skill) adalah karya orisinal.*
