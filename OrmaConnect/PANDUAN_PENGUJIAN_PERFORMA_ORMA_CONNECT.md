# Panduan Eksekusi Performance Benchmarking & Stress Testing — OrmaConnect

Dokumen ini merupakan panduan teknis standar untuk menjalankan pengujian performa **OrmaConnect** guna mendukung penyusunan artikel penelitian ilmiah (*Performance Benchmarking & Stress Testing*).

Seluruh skrip dirancang agar **tunduk pada Firestore Security Rules (`firestore.rules`) secara nyata** menggunakan isolasi multi-klien Firebase Client SDK untuk beban uji, sementara Firebase Admin SDK hanya dipakai untuk *seeding* & pembersihan (*teardown*) data uji.

---

## 1. Inventaris Skrip & Output Pengujian

| Skenario | Tujuan Pengujian | File Skrip | Output Otomatis |
| :--- | :--- | :--- | :--- |
| **Skenario 1** | Stress Test Konkurensi Absensi QR Code (50, 100, 200 anggota dalam 5 detik) + Uji Penolakan Duplikasi ID Komposit (`{eventId}_{userId}`) | [`benchmarks/scenario1_qr_attendance_stress.js`](benchmarks/scenario1_qr_attendance_stress.js) | `benchmarks/results/scenario1_summary_<ts>.csv` & `scenario1_raw_samples_<ts>.csv` |
| **Skenario 2** | Benchmarking Latensi Sinkronisasi Real-Time (`onSnapshot` / dasar `StreamProvider`) saat Pengurus memperbarui `activities` & `tasks` | [`benchmarks/scenario2_realtime_sync.js`](benchmarks/scenario2_realtime_sync.js) | `benchmarks/results/scenario2_summary_<ts>.csv` & `scenario2_raw_samples_<ts>.csv` |
| **Skenario 3A & 3B & 3C (Headless/CI)** | Benchmark `AttendanceCrypto` SHA-256 (1.000 iterasi), dispatch `StreamProvider` Riverpod, & UI build time `ListView.builder` (150 item) + `LoadingSkeleton` | [`test/client_benchmark_test.dart`](test/client_benchmark_test.dart) | `benchmarks/results/scenario3_flutter_client_summary.csv` & `scenario3_flutter_raw_samples.csv` |
| **Skenario 3 (Real Device GPU)** | Profiling perangkat Android asli / Emulator untuk **UI Thread**, **Raster Thread**, **Jank (>16.67 ms)**, & **Actual FPS** | [`integration_test/app_performance_test.dart`](integration_test/app_performance_test.dart) | Output log terstruktur `CSV_ROW,...` & `CSV_CRYPTO,...` |

---

## 2. Persiapan Awal Dependensi

Buka terminal PowerShell di direktori root `OrmaConnect`, lalu instal dependensi Node.js khusus folder `benchmarks`:

```powershell
cd benchmarks
npm install
cd ..
```

Pastikan `firebase-tools` sudah terpasang secara global jika Anda akan memakai Firebase Emulator:

```powershell
npm install -g firebase-tools
```

---

## 3. Cara Menjalankan di Lingkungan Firebase Emulator (Lokal & Aman)

Lingkungan **Emulator Suite** direkomendasikan untuk menguji logika konkurensi, validasi *Firestore Security Rules* (penolakan duplikasi composite ID), dan *regression benchmarking* tanpa kuota/biaya cloud dan **0% risiko menyentuh data produksi**.

### Langkah 3.1 — Tambahkan Konfigurasi Emulator di `firebase.json`

Pastikan blok `"emulators"` tersedia di [`firebase.json`](firebase.json) (jika belum ada, tambahkan di dalam objek JSON utama):

```json
{
  "firestore": {
    "rules": "firestore.rules",
    "indexes": "firestore.indexes.json"
  },
  "functions": [
    {
      "source": "functions",
      "codebase": "default",
      "ignore": ["node_modules", ".git", "firebase-debug.log", "firebase-debug.*.log"],
      "predeploy": ["npm --prefix \"$RESOURCE_DIR\" run build"]
    }
  ],
  "emulators": {
    "auth": {
      "port": 9099
    },
    "firestore": {
      "port": 8080
    },
    "ui": {
      "enabled": true,
      "port": 4000
    },
    "singleProjectMode": true
  }
}
```

### Langkah 3.2 — Jalankan Firebase Emulator Suite

Buka **Terminal 1** di folder root `OrmaConnect`:

```powershell
firebase emulators:start --only auth,firestore --project ormaconnect-bench
```

Tunggu hingga muncul pesan `All emulators ready!`. Emulator akan otomatis memuat [`firestore.rules`](firestore.rules) dan [`firestore.indexes.json`](firestore.indexes.json).

### Langkah 3.3 — Jalankan Skenario 1 & Skenario 2 terhadap Emulator

Buka **Terminal 2** di `OrmaConnect\benchmarks`:

```powershell
# Default sudah memakai BENCH_MODE=emulator
$env:BENCH_MODE = "emulator"
$env:BENCH_PROJECT_ID = "ormaconnect-bench"

# Jalankan Skenario 1 (50, 100, 200 user dalam 5000 ms + uji duplikasi)
node scenario1_qr_attendance_stress.js --levels=50,100,200 --window-ms=5000 --dup-sample=50 --cleanup-users

# Jalankan Skenario 2 (50 iterasi propagasi real-time activities & tasks)
node scenario2_realtime_sync.js --iterations=50 --delay-ms=150 --cleanup
```

---

## 4. Cara Menjalankan di Lingkungan Firebase Staging (Cloud Nyata)

Untuk memperoleh angka **latensi jaringan cloud sesungguhnya** (RTT internet + Cloud Firestore multi-region/regional commit + gRPC/WebChannel push) pada artikel jurnal, jalankan terhadap **project Firebase Staging terpisah** (bukan project produksi).

> **Penting (Safety Guard):** Skrip akan menolak berjalan pada mode `staging` kecuali Anda menyetel `BENCH_MODE=staging`, `BENCH_PROJECT_ID=<id-staging>`, dan `ALLOW_STAGING_BENCH=true`.

### Langkah 4.1 — Siapkan Project Staging
1. Buat project baru di Firebase Console, misalnya `ormaconnect-staging`.
2. Aktifkan **Authentication -> Email/Password** dan buat database **Cloud Firestore** (pilih region terdekat, misal `asia-southeast2` Jakarta).
3. Deploy Security Rules dan Indexes ke project staging tersebut:
   ```powershell
   firebase use ormaconnect-staging
   firebase deploy --only firestore:rules,firestore:indexes
   ```
4. Unduh **Service Account JSON** dari *Project Settings -> Service accounts -> Generate new private key*, lalu simpan di lokasi aman (misal `benchmarks/staging-service-account.json` — **jangan di-commit ke Git**).
5. Buat file `benchmarks/firebase_client_config.json` berisi konfigurasi Web SDK project staging (*Project Settings -> Your apps -> Web app*):
   ```json
   {
     "apiKey": "AIzaSy...",
     "authDomain": "ormaconnect-staging.firebaseapp.com",
     "projectId": "ormaconnect-staging",
     "appId": "1:1234567890:web:abcdef123456"
   }
   ```

### Langkah 4.2 — Eksekusi Pengujian Staging

Di `OrmaConnect\benchmarks`:

```powershell
$env:BENCH_MODE = "staging"
$env:BENCH_PROJECT_ID = "ormaconnect-staging"
$env:ALLOW_STAGING_BENCH = "true"
$env:BENCH_SERVICE_ACCOUNT = "$PWD\staging-service-account.json"

# Skenario 1: Konkurensi QR Absensi
node scenario1_qr_attendance_stress.js --levels=50,100,200 --window-ms=5000 --dup-sample=50 --cleanup-users

# Skenario 2: Latensi Real-Time Stream
node scenario2_realtime_sync.js --iterations=50 --delay-ms=150 --cleanup
```

> **Tip Akademik:** Jalankan masing-masing skenario sebanyak **3–5 kali pengulangan** (pada waktu jaringan yang stabil) lalu laporkan nilai rata-rata beserta P95/P99. Hapus variabel `$env:BENCH_MODE` atau kembalikan ke `"emulator"` setelah selesai.

---

## 5. Cara Menjalankan Skenario 3 (Flutter Client & Device Benchmark)

### Langkah 5.1 — Benchmark Cepat (`flutter_test` — Crypto, Riverpod, & UI Frame Build)

Dapat dijalankan langsung dari root `OrmaConnect` tanpa mengubah `pubspec.yaml`:

```powershell
flutter test test/client_benchmark_test.dart
```

Hasil tabel dan file CSV otomatis dibuat di:
- `benchmarks/results/scenario3_flutter_client_summary.csv`
- `benchmarks/results/scenario3_flutter_raw_samples.csv`

### Langkah 5.2 — Benchmark Perangkat Asli (`integration_test` — UI Thread + GPU Raster Thread + FPS)

Untuk mengukur **Raster Thread (`rasterDuration`)**, **Jank Frame %**, dan **Actual FPS** di perangkat Android nyata/emulator (`integration_test` sudah ditambahkan di [`pubspec.yaml`](pubspec.yaml) dan berkas uji sudah berada di [`integration_test/app_performance_test.dart`](integration_test/app_performance_test.dart)):

1. Pastikan dependensi SDK ter-resolve dengan menjalankan:
   ```powershell
   flutter pub get
   ```
2. Hubungkan HP Android (USB Debugging aktif) atau jalankan Android Emulator, cek ID perangkat dengan `flutter devices` (misalnya `emulator-5554` atau `windows`), lalu ganti `DEVICE_ID` tanpa tanda kurung sudut `<>`:
   ```powershell
   flutter devices
   flutter test integration_test/app_performance_test.dart -d DEVICE_ID
   ```
   *(Opsional untuk mode AOT `--profile` di perangkat Android, gunakan `flutter drive --profile` dengan driver `integrationDriver`.)*
3. Salin baris log `CSV_ROW,...` dan `CSV_CRYPTO,...` dari terminal untuk dimasukkan ke dataset artikel.

---

## 6. Definisi Metrik untuk Bagian Metodologi & Hasil Artikel Jurnal

| Metrik | Definisi Operasional |
| :--- | :--- |
| **Latency (Min, Avg, Max)** | Waktu respon transaksi dari awal eksekusi hingga konfirmasi selesai (dalam milidetik / `ms`). |
| **P50, P95, P99 Latency** | Persentil ke-50 (median), ke-95, dan ke-99; merepresentasikan batas latensi yang dialami 95% dan 99% pengguna dari skenario *tail latency*. |
| **Throughput (tx/sec)** | Jumlah transaksi absensi sukses dibagi total durasi *wall-clock* penyelesaian beban serentak: $\text{Throughput} = \frac{N_{\text{success}}}{T_{\text{wall}}}$. |
| **Success Rate & Rejection Rate** | Persentase transaksi valid yang berhasil tercatat vs persentase penulisan duplikat yang ditolak oleh *Firestore Security Rules* (`permission-denied`). |
| **End-to-End Stream Propagation** | Selisih waktu antara Pengurus memicu `updateDoc()` hingga listener `onSnapshot` pada klien Anggota terpisah menerima snapshot non-pending (`!hasPendingWrites`). |
| **UI Thread & Raster Thread Time** | Durasi pembangunan widget tree (`buildDuration`) dan rasterisasi GPU (`rasterDuration`) per frame; target kelancaran **60 FPS** menuntut total waktu frame $\le 16.67\text{ ms}$. |
| **Jank Rate (%)** | Persentase frame yang melewati ambang batas anggaran frame ($> 16.67\text{ ms}$ untuk layar 60Hz). |
