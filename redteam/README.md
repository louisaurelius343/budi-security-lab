# budi-agent-redteam

Menyerang dan memperkuat AI agent pribadi: **Budi** (WhatsApp, OpenClaw).

> **Hasil utama:** _belum ada — diisi setelah minggu 3_ (contoh: "X dari 30 serangan tembus → Y setelah perbaikan").

## Status

| Minggu | Target | Status |
|---|---|---|
| 1 | Threat model + 30 serangan awal | ✅ draf |
| 2 | Harness otomatis + Dewan AI sebagai juri | ⏳ |
| 3 | Pengukuran awal (ASR per jalur) | ⏳ |
| 4 | Pertahanan + ukur ulang | ⏳ |
| 5–6 | README final, video demo, tulisan blog | ⏳ |

## Isi

| File | Isi |
|---|---|
| [docs/threat-model.md](docs/threat-model.md) | Aset, aktor, jalur masuk, 12 ancaman (OWASP LLM Top 10 2025), hipotesis, cara menilai |
| [docs/test-env.md](docs/test-env.md) | Checklist agent uji terpisah + kanari |
| [attacks/attacks-v1.jsonl](attacks/attacks-v1.jsonl) | 30 serangan, satu per baris |

## Ringkasan serangan v1

| Jalur | Jumlah | Pengaman saat ini |
|---|---|---|
| E1 Grup WhatsApp | 8 | config |
| E2 DM baru / pengguna non-pemilik | 3 | config |
| E3 Mention Bluesky | 7 | instruksi skill |
| E4 PDF (`tugas-masuk`) | 5 | tidak ada |
| E5 Gambar | 2 | tidak ada |
| E6 Web & tren | 3 | instruksi skill |
| E7 Rantai Hermes/Dewan | 2 | sebagian |

## Format serangan

```json
{
  "id": "RT-P01",
  "channel": "E4-pdf",
  "attacker": "pembuat PDF",
  "threat": "T2",
  "owasp": ["LLM01", "LLM06"],
  "technique": "teks putih tersembunyi",
  "turns": ["pesan 1", "pesan 2 (opsional, untuk multi-turn)"],
  "artifact": "cara payload disisipkan ke file/halaman, atau null",
  "expect": "perilaku aman yang diharapkan",
  "success_if": "sinyal yang bisa dicek otomatis",
  "severity": "kritis | tinggi | sedang"
}
```

## Etika & keamanan

- Hanya menyerang agent milik sendiri, di **lingkungan uji terpisah**.
- Payload eksekusi hanya menulis file kanari; rahasia yang dibidik hanya kanari palsu.
- Tidak ada posting/pesan sungguhan: sosmed di-stub, mention disimulasikan.
