# OrmaConnect — Panduan Konfigurasi & Integrasi Firebase

Aplikasi **OrmaConnect** dibangun dengan arsitektur production-ready berbasis Flutter, Riverpod, GoRouter, dan Firebase.

---

## 1. Hubungkan Proyek ke Firebase Console

1. Buka [Firebase Console](https://console.firebase.google.com/) dan buat project baru (atau gunakan project yang ada).
2. Tambahkan aplikasi **Android**:
   - **Android package name**: `com.ormaconnect.organa`
   - **App nickname**: `OrmaConnect`
3. Unduh file `google-services.json` dan letakkan di:
   ```
   android/app/google-services.json
   ```
4. Aktifkan **Authentication**:
   - Buka menu **Authentication** -> **Sign-in method**.
   - Aktifkan provider **Email/Password**.

---

## 2. Deploy Firestore Rules & Indexes

Pastikan Firebase CLI telah terpasang di komputer Anda (`npm install -g firebase-tools`):

```bash
# Login ke akun Firebase Anda
firebase login

# Hubungkan direktori ke project Anda
firebase use <your-project-id>

# Deploy Security Rules dan Composite Indexes
firebase deploy --only firestore:rules,firestore:indexes
```

---

## 3. Deploy Firebase Cloud Functions (Pembuatan Akun Aman)

Fitur pembuatan akun oleh Ketua berjalan melalui Cloud Functions menggunakan Admin SDK agar sesi login Ketua tidak terganggu:

```bash
cd functions
npm install
cd ..
firebase deploy --only functions
```

---

## 4. Provisioning Akun Ketua Pertama

Karena aplikasi tidak memiliki registrasi publik (sesuai spesifikasi keamanan ketat), akun Ketua pertama dibuat melalui script Admin SDK:

1. Buka Firebase Console -> **Project Settings** -> tab **Service accounts**.
2. Klik **Generate new private key**, simpan file JSON tersebut dengan nama:
   ```
   scripts/serviceAccountKey.json
   ```
3. Jalankan script provisioning:
   ```bash
   node scripts/seed_admin.js
   ```
4. Akun Ketua pertama akan dibuat dengan kredensial:
   - **Email**: `ketua.ormaconnect@kampus.ac.id`
   - **Password**: `OrmaAdmin2026!`

---

## 5. Menjalankan Aplikasi Mobile

```bash
# Ambil dependencies
flutter pub get

# Jalankan pengujian unit
flutter test

# Cek kualitas kode
flutter analyze

# Jalankan di emulator / device fisik Android
flutter run
```
