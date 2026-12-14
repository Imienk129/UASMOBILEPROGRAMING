const path = require('path');
const fs = require('fs');

let admin;
try {
  admin = require('firebase-admin');
} catch (_) {
  admin = require(path.join(__dirname, '..', 'functions', 'node_modules', 'firebase-admin'));
}

const files = fs.readdirSync(__dirname).filter(f => f.endsWith('.json'));
if (files.length === 0) {
  console.error('File service account JSON tidak ditemukan di folder scripts.');
  process.exit(1);
}

const serviceAccount = require(path.join(__dirname, files[0]));
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

const auth = admin.auth();
const db = admin.firestore();

async function fixProfile() {
  const email = 'mohjufri129@gmail.com';
  try {
    const userRecord = await auth.getUserByEmail(email);
    console.log(`Ditemukan di Auth: ${userRecord.email} (UID: ${userRecord.uid})`);

    const userDocRef = db.collection('users').doc(userRecord.uid);
    const docSnap = await userDocRef.get();

    if (!docSnap.exists) {
      console.log('Dokumen profil belum ada di Firestore. Sedang membuat...');
      await userDocRef.set({
        uid: userRecord.uid,
        name: userRecord.displayName || 'Moh Jufri',
        email: userRecord.email,
        phone: '081234567890',
        role: 'ketua',
        position: 'Ketua Umum',
        photoUrl: null,
        isActive: true,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      console.log('✅ Profil Firestore berhasil dibuat dengan role: ketua!');
    } else {
      console.log('Dokumen profil sudah ada:', docSnap.data());
      await userDocRef.update({
        role: 'ketua',
        position: 'Ketua Umum',
        isActive: true,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      console.log('✅ Profil Firestore diperbarui: role ketua, isActive true.');
    }
  } catch (err) {
    console.error('Error:', err);
  }
}

fixProfile();
