import * as functions from "firebase-functions";
import * as admin from "firebase-admin";

admin.initializeApp();
const db = admin.firestore();

/**
 * Cloud Function: createAccount
 * Creates a new Firebase Auth user & Firestore profile via Admin SDK
 * Protected: ONLY callable by users with role 'ketua'
 */
export const createAccount = functions.https.onCall(async (data, context) => {
  // 1. Verify caller authentication
  if (!context.auth) {
    throw new functions.https.HttpsError(
      "unauthenticated",
      "Hanya pengguna terautentikasi yang dapat memanggil fungsi ini."
    );
  }

  const callerUid = context.auth.uid;

  // 2. Verify caller role === 'ketua' from Firestore
  const callerDoc = await db.collection("users").doc(callerUid).get();
  if (!callerDoc.exists || callerDoc.data()?.role !== "ketua") {
    throw new functions.https.HttpsError(
      "permission-denied",
      "Hanya Ketua Organisasi yang berwenang membuat akun pengguna."
    );
  }

  const { name, email, phone, position, role } = data;

  if (!email || !name) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "Nama dan email wajib diisi."
    );
  }

  // 3. Generate secure temporary password
  const tempPassword = "Orma@" + Math.random().toString(36).substring(2, 8) + "!";

  try {
    // 4. Create user in Firebase Authentication via Admin SDK
    const userRecord = await admin.auth().createUser({
      email: email.trim(),
      password: tempPassword,
      displayName: name.trim(),
      phoneNumber: phone && phone.startsWith("+") ? phone : undefined,
    });

    const newUid = userRecord.uid;

    // 5. Store user profile in Cloud Firestore
    await db.collection("users").doc(newUid).set({
      uid: newUid,
      name: name.trim(),
      email: email.trim(),
      phone: phone ? phone.trim() : "",
      role: role || "anggota",
      position: position ? position.trim() : "",
      photoUrl: null,
      isActive: true,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    return {
      success: true,
      uid: newUid,
      email: email.trim(),
      tempPassword: tempPassword,
    };
  } catch (err: any) {
    throw new functions.https.HttpsError(
      "internal",
      `Gagal membuat akun: ${err.message}`
    );
  }
});
