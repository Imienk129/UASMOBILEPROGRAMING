/**
 * OrmaConnect Performance Benchmark Shared Utilities
 * Mendukung eksekusi aman di Firebase Emulator Suite maupun Firebase Staging Project.
 */

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const admin = require('firebase-admin');
const { initializeApp, deleteApp } = require('firebase/app');
const { getAuth, connectAuthEmulator, signInWithEmailAndPassword } = require('firebase/auth');
const { getFirestore, connectFirestoreEmulator } = require('firebase/firestore');

const RESULTS_DIR = path.join(__dirname, 'results');

function ensureResultsDir() {
  if (!fs.existsSync(RESULTS_DIR)) {
    fs.mkdirSync(RESULTS_DIR, { recursive: true });
  }
}

function getTimestampSlug() {
  return new Date().toISOString().replace(/[:.]/g, '-');
}

/**
 * Menentukan mode eksekusi: 'emulator' (default aman) atau 'staging'.
 */
function resolveTargetConfig() {
  const mode = (process.env.BENCH_MODE || 'emulator').toLowerCase();
  if (mode !== 'emulator' && mode !== 'staging') {
    throw new Error(`BENCH_MODE tidak valid: "${mode}". Gunakan "emulator" atau "staging".`);
  }

  let projectId = process.env.BENCH_PROJECT_ID || '';
  let clientConfig = null;

  // Coba muat konfigurasi client khusus staging jika tersedia
  const customConfigPath = path.join(__dirname, 'firebase_client_config.json');
  if (fs.existsSync(customConfigPath)) {
    clientConfig = JSON.parse(fs.readFileSync(customConfigPath, 'utf8'));
    if (!projectId && clientConfig.projectId) {
      projectId = clientConfig.projectId;
    }
  }

  // Fallback baca android/app/google-services.json jika belum ada firebase_client_config.json
  const googleServicesPath = path.join(__dirname, '..', 'android', 'app', 'google-services.json');
  if (!clientConfig && fs.existsSync(googleServicesPath)) {
    try {
      const gs = JSON.parse(fs.readFileSync(googleServicesPath, 'utf8'));
      const gsProjectId = gs?.project_info?.project_id;
      const client = gs?.client?.[0];
      const apiKey = client?.api_key?.[0]?.current_key;
      const appId = client?.client_info?.mobilesdk_app_id;
      if (gsProjectId && apiKey && appId) {
        clientConfig = {
          apiKey,
          projectId: gsProjectId,
          appId,
          authDomain: `${gsProjectId}.firebaseapp.com`,
        };
        if (!projectId) projectId = gsProjectId;
      }
    } catch (_) {
      // Abaikan jika format google-services.json tidak standar
    }
  }

  if (mode === 'emulator') {
    const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST || '127.0.0.1:9099';
    const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST || '127.0.0.1:8080';
    process.env.FIREBASE_AUTH_EMULATOR_HOST = authHost;
    process.env.FIRESTORE_EMULATOR_HOST = firestoreHost;

    const effectiveProjectId = projectId || 'ormaconnect-bench';
    return {
      mode: 'emulator',
      projectId: effectiveProjectId,
      authEmulatorUrl: `http://${authHost}`,
      firestoreHost: firestoreHost.split(':')[0],
      firestorePort: Number(firestoreHost.split(':')[1] || 8080),
      clientConfig: clientConfig || {
        apiKey: 'demo-ormaconnect-emulator-key',
        authDomain: `${effectiveProjectId}.firebaseapp.com`,
        projectId: effectiveProjectId,
        appId: '1:000000000000:web:ormaconnectbench',
      },
    };
  }

  // Staging safety guard
  if (!process.env.BENCH_PROJECT_ID) {
    throw new Error(
      'SAFETY GUARD: Untuk BENCH_MODE=staging, Anda WAJIB menyetel environment variable BENCH_PROJECT_ID ke project staging Anda agar tidak menyentuh project produksi.'
    );
  }
  if (process.env.ALLOW_STAGING_BENCH !== 'true') {
    throw new Error(
      'SAFETY GUARD: Setel ALLOW_STAGING_BENCH=true untuk mengonfirmasi bahwa BENCH_PROJECT_ID adalah project staging/non-produksi.'
    );
  }
  if (!clientConfig) {
    throw new Error(
      'Konfigurasi Firebase Client SDK tidak ditemukan. Buat file benchmarks/firebase_client_config.json berisi { apiKey, authDomain, projectId, appId } untuk project staging.'
    );
  }

  // Override projectId pada clientConfig agar konsisten dengan BENCH_PROJECT_ID
  clientConfig = { ...clientConfig, projectId: process.env.BENCH_PROJECT_ID };

  return {
    mode: 'staging',
    projectId: process.env.BENCH_PROJECT_ID,
    clientConfig,
  };
}

/**
 * Inisialisasi Firebase Admin SDK untuk seeding & teardown data uji.
 */
function initAdminSdk(target) {
  if (admin.apps.length > 0) {
    return admin.app();
  }

  if (target.mode === 'emulator') {
    return admin.initializeApp({ projectId: target.projectId });
  }

  // Staging: cari service account JSON dari BENCH_SERVICE_ACCOUNT atau scripts/*.json
  let serviceAccountPath = process.env.BENCH_SERVICE_ACCOUNT;
  if (!serviceAccountPath) {
    const scriptsDir = path.join(__dirname, '..', 'scripts');
    if (fs.existsSync(scriptsDir)) {
      const jsonFiles = fs.readdirSync(scriptsDir).filter((f) => f.endsWith('.json'));
      if (jsonFiles.length > 0) {
        serviceAccountPath = path.join(scriptsDir, jsonFiles[0]);
      }
    }
  }

  if (!serviceAccountPath || !fs.existsSync(serviceAccountPath)) {
    throw new Error(
      'File Service Account JSON tidak ditemukan. Setel BENCH_SERVICE_ACCOUNT=/path/to/staging-sa.json'
    );
  }

  const serviceAccount = JSON.parse(fs.readFileSync(serviceAccountPath, 'utf8'));
  return admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
    projectId: target.projectId,
  });
}

/**
 * Membuat instance Firebase Client SDK terisolasi dan login sebagai user tertentu
 * agar setiap virtual user tunduk pada Firestore Security Rules secara nyata.
 */
async function createAuthenticatedClient(target, appName, email, password) {
  const app = initializeApp(target.clientConfig, appName);
  const auth = getAuth(app);
  const db = getFirestore(app);

  if (target.mode === 'emulator') {
    connectAuthEmulator(auth, target.authEmulatorUrl, { disableWarnings: true });
    connectFirestoreEmulator(db, target.firestoreHost, target.firestorePort);
  }

  const cred = await signInWithEmailAndPassword(auth, email, password);
  return {
    app,
    auth,
    db,
    uid: cred.user.uid,
    dispose: async () => {
      try {
        await auth.signOut();
      } catch (_) {}
      try {
        await deleteApp(app);
      } catch (_) {}
    },
  };
}

/**
 * Implementasi identik dengan AttendanceCrypto.generateEventToken di Flutter:
 * sha256("${eventId}:${activityId}:${timestamp}:${secretSalt}")
 */
function generateEventToken({ eventId, activityId, timestamp, secretSalt }) {
  const raw = `${eventId}:${activityId}:${timestamp}:${secretSalt}`;
  return crypto.createHash('sha256').update(raw, 'utf8').digest('hex');
}

/**
 * Implementasi identik dengan AttendanceCrypto.createQrPayload di Flutter
 */
function createQrPayload({ eventId, activityId, tokenHash }) {
  return JSON.stringify({
    app: 'OrmaConnect',
    eventId,
    activityId,
    tokenHash,
    t: Date.now(),
  });
}

/**
 * Implementasi identik dengan AttendanceCrypto.parseQrPayload di Flutter
 */
function parseQrPayload(raw) {
  try {
    const decoded = JSON.parse(raw);
    if (
      decoded &&
      typeof decoded === 'object' &&
      decoded.app === 'OrmaConnect' &&
      decoded.eventId != null &&
      decoded.tokenHash != null
    ) {
      return decoded;
    }
    return null;
  } catch (_) {
    return null;
  }
}

/**
 * Menghitung persentil dengan metode interpolasi linear (R-7 / Excel PERCENTILE.INC)
 */
function percentile(sortedValues, p) {
  if (sortedValues.length === 0) return 0;
  if (sortedValues.length === 1) return sortedValues[0];
  const index = (p / 100) * (sortedValues.length - 1);
  const lower = Math.floor(index);
  const upper = Math.ceil(index);
  if (lower === upper) return sortedValues[lower];
  const weight = index - lower;
  return sortedValues[lower] * (1 - weight) + sortedValues[upper] * weight;
}

function summarizeLatencies(latenciesMs) {
  if (!latenciesMs || latenciesMs.length === 0) {
    return { min: 0, avg: 0, p50: 0, p95: 0, p99: 0, max: 0, stdDev: 0 };
  }
  const sorted = [...latenciesMs].sort((a, b) => a - b);
  const sum = sorted.reduce((acc, v) => acc + v, 0);
  const avg = sum / sorted.length;
  const variance =
    sorted.reduce((acc, v) => acc + Math.pow(v - avg, 2), 0) / sorted.length;

  return {
    min: Number(sorted[0].toFixed(2)),
    avg: Number(avg.toFixed(2)),
    p50: Number(percentile(sorted, 50).toFixed(2)),
    p95: Number(percentile(sorted, 95).toFixed(2)),
    p99: Number(percentile(sorted, 99).toFixed(2)),
    max: Number(sorted[sorted.length - 1].toFixed(2)),
    stdDev: Number(Math.sqrt(variance).toFixed(2)),
  };
}

function escapeCsvCell(value) {
  const str = value === null || value === undefined ? '' : String(value);
  if (str.includes(',') || str.includes('"') || str.includes('\n')) {
    return `"${str.replace(/"/g, '""')}"`;
  }
  return str;
}

function writeCsvFile(filename, headers, rows) {
  ensureResultsDir();
  const fullPath = path.join(RESULTS_DIR, filename);
  const lines = [
    headers.map(escapeCsvCell).join(','),
    ...rows.map((row) => headers.map((h) => escapeCsvCell(row[h])).join(',')),
  ];
  fs.writeFileSync(fullPath, lines.join('\n') + '\n', 'utf8');
  return fullPath;
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function parseCliArgs(argv) {
  const args = {};
  for (const arg of argv.slice(2)) {
    if (arg.startsWith('--')) {
      const [key, val] = arg.slice(2).split('=');
      args[key] = val === undefined ? true : val;
    }
  }
  return args;
}

module.exports = {
  RESULTS_DIR,
  ensureResultsDir,
  getTimestampSlug,
  resolveTargetConfig,
  initAdminSdk,
  createAuthenticatedClient,
  generateEventToken,
  createQrPayload,
  parseQrPayload,
  summarizeLatencies,
  writeCsvFile,
  sleep,
  parseCliArgs,
};
