/**
 * OrmaConnect - Provisioning Script Akun Ketua Pertama (Administrator Teknis)
 *
 * Jalankan script ini sekali untuk membuat akun Ketua pertama di Firebase
 * tanpa melalui endpoint publik atau registrasi client.
 *
 * Persyaratan:
 * 1. Letakkan serviceAccountKey.json (dari Firebase Console -> Project Settings -> Service accounts)
 *    di folder root project / scripts.
 * 2. Jalankan: node scripts/seed_admin.js
 */

const path = require('path');
let admin;
try {
  admin = require('firebase-admin');
} catch (_) {
  admin = require(path.join(__dirname, '..', 'functions', 'node_modules', 'firebase-admin'));
}

const serviceAccountPath = path.join(__dirname, 'serviceAccountKey.json');
let serviceAccount;
const fs = require('fs');

if (fs.existsSync(serviceAccountPath)) {
  serviceAccount = require(serviceAccountPath);
} else {
  const files = fs.readdirSync(__dirname).filter(f => f.endsWith('.json'));
  if (files.length > 0) {
    serviceAccount = require(path.join(__dirname, files[0]));
    console.log(`Menggunakan service account: ${files[0]}`);
  } else {
    console.error('File service account JSON belum ditemukan di folder scripts.');
    process.exit(1);
  }
}

try {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
  });
} catch (e) {
  console.error('Inisialisasi Firebase Admin gagal:', e);
  process.exit(1);
}

const db = admin.firestore();

async function seedFirstKetua() {
  const adminEmail = 'ketua.ormaconnect@kampus.ac.id';
  const adminPassword = 'OrmaAdmin2026!';
  const adminName = 'Ketua Umum Organisasi';

  console.log(`Membuat akun Ketua pertama: ${adminEmail}...`);

  try {
    let userRecord;
    try {
      userRecord = await admin.auth().getUserByEmail(adminEmail);
      console.log(`Akun Auth sudah ada dengan UID: ${userRecord.uid}`);
    } catch (_) {
      userRecord = await admin.auth().createUser({
        email: adminEmail,
        password: adminPassword,
        displayName: adminName,
      });
      console.log(`Akun Auth berhasil dibuat dengan UID: ${userRecord.uid}`);
    }

    await db.collection('users').doc(userRecord.uid).set({
      uid: userRecord.uid,
      name: adminName,
      email: adminEmail,
      phone: '081234567890',
      role: 'ketua',
      position: 'Ketua Umum',
      photoUrl: null,
      isActive: true,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    console.log('✅ Profil Ketua di Firestore berhasil di-set dengan role: "ketua"!');
    console.log('====================================');
    console.log(`Email   : ${adminEmail}`);
    console.log(`Password: ${adminPassword}`);
    console.log('====================================');
    console.log('Gunakan kredensial ini untuk login pertama kali ke OrmaConnect.');
  } catch (error) {
    console.error('Gagal membuat akun Ketua:', error);
  }
}

seedFirstKetua();
