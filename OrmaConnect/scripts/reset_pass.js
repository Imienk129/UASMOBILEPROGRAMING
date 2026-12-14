const path = require('path');
const fs = require('fs');

let admin;
try {
  admin = require('firebase-admin');
} catch (_) {
  admin = require(path.join(__dirname, '..', 'functions', 'node_modules', 'firebase-admin'));
}

const files = fs.readdirSync(__dirname).filter(f => f.endsWith('.json'));
const serviceAccount = require(path.join(__dirname, files[0]));
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

const auth = admin.auth();

async function resetPass() {
  const email = 'mohjufri129@gmail.com';
  const newPassword = 'Jufri129.';
  try {
    const userRecord = await auth.getUserByEmail(email);
    console.log(`Akun ditemukan. UID: ${userRecord.uid}`);
    console.log(`Email verified: ${userRecord.emailVerified}`);
    console.log(`Disabled: ${userRecord.disabled}`);
    
    await auth.updateUser(userRecord.uid, {
      password: newPassword,
    });
    console.log(`Password berhasil di-update menjadi: "${newPassword}"`);
  } catch (err) {
    console.error('Error reset password:', err);
  }
}

resetPass();
