/**
 * SKENARIO 1: Stress Testing Konkurensi Absensi QR Code (Write Load)
 *
 * Mensimulasikan 50, 100, dan 200 anggota melakukan pemindaian QR & penulisan dokumen
 * ke `attendance_records/{eventId}_{userId}` secara bersamaan dalam rentang 5 detik.
 *
 * Mengukur:
 * - End-to-end Scan+Write Latency (Min, Avg, P50, P95, P99, Max ms)
 * - Isolated Firestore Write (`setDoc`) Latency
 * - Throughput (transaksi/detik)
 * - Success Rate & Duplicate Composite-ID Rejection Rate (via Firestore Security Rules)
 *
 * Jalankan (Emulator default):
 *   node scenario1_qr_attendance_stress.js
 * Opsi CLI:
 *   --levels=50,100,200   (default: 50,100,200)
 *   --window-ms=5000      (default: 5000)
 *   --dup-sample=50       (jumlah uji duplikasi per tier, default: 50)
 *   --cleanup-users       (hapus user uji dari Auth & Firestore setelah selesai)
 */

const admin = require('firebase-admin');
const { doc, getDoc, setDoc, Timestamp } = require('firebase/firestore');
const {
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
} = require('./lib/bench_utils');

const BENCH_USER_PREFIX = 'bench_qr_member_';
const BENCH_USER_PASSWORD = 'BenchUser2026!';
const BENCH_SECRET_SALT = 'ormaconnect_sec_2026';

async function ensureBenchmarkUsers(adminApp, count) {
  const auth = adminApp.auth();
  const db = adminApp.firestore();
  const users = [];

  console.log(`[Setup] Memastikan ${count} akun anggota uji tersedia...`);

  // Proses dalam batch paralel terbatas (20) agar cepat namun aman untuk Auth API
  const batchSize = 20;
  for (let start = 0; start < count; start += batchSize) {
    const end = Math.min(start + batchSize, count);
    const promises = [];

    for (let i = start; i < end; i++) {
      const idx = String(i + 1).padStart(3, '0');
      const email = `${BENCH_USER_PREFIX}${idx}@bench.ormaconnect.test`;
      const name = `Anggota Uji ${idx}`;

      promises.push(
        (async () => {
          let userRecord;
          try {
            userRecord = await auth.getUserByEmail(email);
          } catch (_) {
            userRecord = await auth.createUser({
              email,
              password: BENCH_USER_PASSWORD,
              displayName: name,
            });
          }

          await db.collection('users').doc(userRecord.uid).set(
            {
              uid: userRecord.uid,
              name,
              email,
              phone: `08120000${idx}`,
              role: 'anggota',
              position: 'Anggota Uji Benchmark',
              photoUrl: null,
              isActive: true,
              createdAt: admin.firestore.FieldValue.serverTimestamp(),
              updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            },
            { merge: true }
          );

          return {
            index: i + 1,
            uid: userRecord.uid,
            email,
            name,
            password: BENCH_USER_PASSWORD,
          };
        })()
      );
    }

    const batchResults = await Promise.all(promises);
    users.push(...batchResults);
  }

  return users;
}

async function createBenchmarkEvent(adminApp, creatorUid, tier) {
  const db = adminApp.firestore();
  const now = Date.now();
  const startTime = new Date(now - 5 * 60 * 1000); // Dibuka 5 menit lalu
  const endTime = new Date(now + 2 * 60 * 60 * 1000); // Berlaku 2 jam ke depan
  const activityId = `bench_activity_tier_${tier}`;

  // Buat activity referensi agar struktur data konsisten
  await db.collection('activities').doc(activityId).set({
    title: `Rapat Uji Konkurensi (${tier} Anggota)`,
    description: 'Kegiatan simulasi stress testing QR absensi OrmaConnect',
    location: 'Ruang Benchmark',
    startDate: admin.firestore.Timestamp.fromDate(startTime),
    endDate: admin.firestore.Timestamp.fromDate(endTime),
    status: 'ongoing',
    progress: 50,
    createdBy: creatorUid,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  const eventRef = db.collection('attendance_events').doc();
  const eventId = eventRef.id;
  const tokenHash = generateEventToken({
    eventId,
    activityId,
    timestamp: startTime.getTime(),
    secretSalt: BENCH_SECRET_SALT,
  });

  await eventRef.set({
    activityId,
    title: `Presensi Stress Test Tier ${tier}`,
    tokenHash,
    startTime: admin.firestore.Timestamp.fromDate(startTime),
    endTime: admin.firestore.Timestamp.fromDate(endTime),
    isActive: true,
    createdBy: creatorUid,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  const qrPayload = createQrPayload({
    eventId,
    activityId,
    tokenHash,
  });

  return { eventId, activityId, tokenHash, qrPayload };
}

async function authenticateVirtualUsers(target, users) {
  console.log(`[Auth] Mengautentikasi ${users.length} virtual client via Firebase Client SDK...`);
  const clients = [];
  const batchSize = 20;

  for (let start = 0; start < users.length; start += batchSize) {
    const slice = users.slice(start, start + batchSize);
    const batchClients = await Promise.all(
      slice.map((u) =>
        createAuthenticatedClient(
          target,
          `vu_s1_${u.index}_${Date.now()}`,
          u.email,
          u.password
        ).then((client) => ({ ...client, userMeta: u }))
      )
    );
    clients.push(...batchClients);
  }

  return clients;
}

/**
 * Eksekusi satu transaksi scan QR oleh anggota (identik dengan ScanQrScreen._handleBarcode)
 */
async function executeQrAttendanceTx(client, qrPayload) {
  const tTotalStart = performance.now();
  let readMs = 0;
  let writeMs = 0;

  try {
    const parsed = parseQrPayload(qrPayload);
    if (!parsed) {
      throw Object.assign(new Error('Invalid QR payload'), { code: 'invalid-qr' });
    }

    const { eventId, tokenHash } = parsed;

    // 1. Verifikasi Event dari Firestore (Read)
    const tReadStart = performance.now();
    const eventSnap = await getDoc(doc(client.db, 'attendance_events', eventId));
    readMs = performance.now() - tReadStart;

    if (!eventSnap.exists()) {
      throw Object.assign(new Error('Event not found'), { code: 'event-not-found' });
    }
    const eventData = eventSnap.data();
    const nowMs = Date.now();
    const startMs = eventData.startTime.toMillis();
    const endMs = eventData.endTime.toMillis();

    if (!eventData.isActive || eventData.tokenHash !== tokenHash || nowMs < startMs || nowMs > endMs) {
      throw Object.assign(new Error('Invalid token or time window'), { code: 'validation-failed' });
    }

    // 2. Penulisan record dengan composite ID: {eventId}_{userId} (Write)
    const compositeId = `${eventId}_${client.uid}`;
    const tWriteStart = performance.now();
    await setDoc(doc(client.db, 'attendance_records', compositeId), {
      eventId,
      userId: client.uid,
      userName: client.userMeta.name,
      attendanceTime: Timestamp.now(),
      status: 'present',
    });
    writeMs = performance.now() - tWriteStart;

    const totalMs = performance.now() - tTotalStart;
    return {
      status: 'success',
      errorCode: '',
      readMs: Number(readMs.toFixed(2)),
      writeMs: Number(writeMs.toFixed(2)),
      totalMs: Number(totalMs.toFixed(2)),
      timestampIso: new Date().toISOString(),
    };
  } catch (err) {
    const totalMs = performance.now() - tTotalStart;
    return {
      status: err.code === 'permission-denied' ? 'rejected' : 'error',
      errorCode: err.code || err.message || 'unknown-error',
      readMs: Number(readMs.toFixed(2)),
      writeMs: Number(writeMs.toFixed(2)),
      totalMs: Number(totalMs.toFixed(2)),
      timestampIso: new Date().toISOString(),
    };
  }
}

/**
 * Uji penolakan duplikasi composite ID oleh Firestore Security Rules
 * (Mensimulasikan anggota melakukan scan ulang untuk event yang sama)
 */
async function executeDuplicateAttempt(client, eventId) {
  const tStart = performance.now();
  const compositeId = `${eventId}_${client.uid}`;
  try {
    await setDoc(doc(client.db, 'attendance_records', compositeId), {
      eventId,
      userId: client.uid,
      userName: client.userMeta.name,
      attendanceTime: Timestamp.now(),
      status: 'present',
    });
    // Jika berhasil menimpa, artinya proteksi duplikasi gagal
    return {
      status: 'unexpected_overwrite',
      errorCode: '',
      totalMs: Number((performance.now() - tStart).toFixed(2)),
    };
  } catch (err) {
    return {
      status: err.code === 'permission-denied' ? 'rejected_duplicate' : 'error',
      errorCode: err.code || err.message,
      totalMs: Number((performance.now() - tStart).toFixed(2)),
    };
  }
}

async function cleanupTierData(adminApp, eventId, activityId) {
  const db = adminApp.firestore();
  const snap = await db.collection('attendance_records').where('eventId', '==', eventId).get();

  const docs = snap.docs;
  for (let i = 0; i < docs.length; i += 400) {
    const batch = db.batch();
    docs.slice(i, i + 400).forEach((d) => batch.delete(d.ref));
    await batch.commit();
  }

  await db.collection('attendance_events').doc(eventId).delete();
  await db.collection('activities').doc(activityId).delete();
}

async function cleanupBenchmarkUsers(adminApp, users) {
  console.log(`[Cleanup] Menghapus ${users.length} akun uji dari Auth & Firestore...`);
  const auth = adminApp.auth();
  const db = adminApp.firestore();

  for (let i = 0; i < users.length; i += 100) {
    const slice = users.slice(i, i + 100);
    const uids = slice.map((u) => u.uid);
    try {
      await auth.deleteUsers(uids);
    } catch (_) {}

    const batch = db.batch();
    uids.forEach((uid) => batch.delete(db.collection('users').doc(uid)));
    await batch.commit();
  }
}

async function runTier({ target, adminApp, users, tier, windowMs, dupSample, rawSamples }) {
  console.log(`\n============================================================`);
  console.log(`TIER ${tier} PENGGUNA | Jendela Konkurensi: ${windowMs} ms`);
  console.log(`============================================================`);

  const tierUsers = users.slice(0, tier);
  const { eventId, activityId, qrPayload } = await createBenchmarkEvent(
    adminApp,
    tierUsers[0].uid,
    tier
  );

  const clients = await authenticateVirtualUsers(target, tierUsers);

  // Fase A: Concurrent QR Write Load dalam jendela waktu windowMs (default 5.000 ms)
  console.log(`[Phase A] Menjalankan ${tier} transaksi absensi dalam rentang ${windowMs} ms...`);
  const wallStart = performance.now();

  const phaseAResults = await Promise.all(
    clients.map(async (client, i) => {
      // Sebar kedatangan scan secara merata + jitter dalam rentang 0..windowMs
      const baseSlot = (i / Math.max(1, tier - 1)) * (windowMs * 0.9);
      const jitter = Math.random() * (windowMs * 0.1);
      const scheduledDelay = Math.min(windowMs, Math.round(baseSlot + jitter));
      if (scheduledDelay > 0) await sleep(scheduledDelay);

      const res = await executeQrAttendanceTx(client, qrPayload);
      rawSamples.push({
        tier,
        phase: 'write_load',
        userIndex: client.userMeta.index,
        uid: client.uid,
        status: res.status,
        errorCode: res.errorCode,
        readMs: res.readMs,
        writeMs: res.writeMs,
        totalMs: res.totalMs,
        timestampIso: res.timestampIso,
      });
      return res;
    })
  );

  const wallDurationMs = performance.now() - wallStart;
  const successList = phaseAResults.filter((r) => r.status === 'success');
  const rejectedCount = phaseAResults.filter((r) => r.status === 'rejected').length;
  const errorCount = phaseAResults.filter((r) => r.status === 'error').length;

  const totalStats = summarizeLatencies(successList.map((r) => r.totalMs));
  const writeStats = summarizeLatencies(successList.map((r) => r.writeMs));
  const throughput = Number((successList.length / (wallDurationMs / 1000)).toFixed(2));
  const successRate = Number(((successList.length / tier) * 100).toFixed(2));
  const errorRejectionRate = Number((((rejectedCount + errorCount) / tier) * 100).toFixed(2));

  // Fase B: Uji Penolakan Duplikasi ID Komposit ({eventId}_{userId})
  const dupClients = clients.slice(0, Math.min(dupSample, clients.length));
  console.log(`[Phase B] Menguji pencegahan duplikasi ID komposit (${dupClients.length} percobaan ulang)...`);

  const dupResults = await Promise.all(
    dupClients.map(async (client) => {
      const res = await executeDuplicateAttempt(client, eventId);
      rawSamples.push({
        tier,
        phase: 'duplicate_prevention',
        userIndex: client.userMeta.index,
        uid: client.uid,
        status: res.status,
        errorCode: res.errorCode,
        readMs: 0,
        writeMs: res.totalMs,
        totalMs: res.totalMs,
        timestampIso: new Date().toISOString(),
      });
      return res;
    })
  );

  const dupRejectedCount = dupResults.filter((r) => r.status === 'rejected_duplicate').length;
  const dupRejectionRate = Number(((dupRejectedCount / dupClients.length) * 100).toFixed(2));
  const dupLatencyStats = summarizeLatencies(dupResults.map((r) => r.totalMs));

  // Tutup koneksi client SDK & bersihkan data event tier
  await Promise.all(clients.map((c) => c.dispose()));
  await cleanupTierData(adminApp, eventId, activityId);

  return {
    Concurrency: tier,
    WindowMs: windowMs,
    WallDurationMs: Number(wallDurationMs.toFixed(2)),
    TotalTx: tier,
    SuccessCount: successList.length,
    RejectedCount: rejectedCount,
    ErrorCount: errorCount,
    SuccessRatePct: successRate,
    ErrorRejectionRatePct: errorRejectionRate,
    ThroughputTxPerSec: throughput,
    E2E_MinMs: totalStats.min,
    E2E_AvgMs: totalStats.avg,
    E2E_P50Ms: totalStats.p50,
    E2E_P95Ms: totalStats.p95,
    E2E_P99Ms: totalStats.p99,
    E2E_MaxMs: totalStats.max,
    Write_AvgMs: writeStats.avg,
    Write_P95Ms: writeStats.p95,
    Write_P99Ms: writeStats.p99,
    DupTestedCount: dupClients.length,
    DupRejectedCount: dupRejectedCount,
    DupRejectionRatePct: dupRejectionRate,
    DupReject_AvgMs: dupLatencyStats.avg,
  };
}

async function main() {
  const args = parseCliArgs(process.argv);
  const levels = (args.levels ? String(args.levels) : '50,100,200')
    .split(',')
    .map((n) => Number(n.trim()))
    .filter((n) => n > 0);
  const windowMs = Number(args['window-ms'] || 5000);
  const dupSample = Number(args['dup-sample'] || 50);
  const cleanupUsers = Boolean(args['cleanup-users']);

  const target = resolveTargetConfig();
  console.log(`\n[OrmaConnect Benchmark - Skenario 1: Stress Test Absensi QR]`);
  console.log(`Mode Target   : ${target.mode.toUpperCase()}`);
  console.log(`Project ID    : ${target.projectId}`);
  console.log(`Tier Pengujian: ${levels.join(', ')} pengguna dalam ${windowMs} ms\n`);

  const adminApp = initAdminSdk(target);
  const maxUsers = Math.max(...levels);
  const seededUsers = await ensureBenchmarkUsers(adminApp, maxUsers);

  const rawSamples = [];
  const summaryRows = [];

  try {
    for (const tier of levels) {
      const summary = await runTier({
        target,
        adminApp,
        users: seededUsers,
        tier,
        windowMs,
        dupSample,
        rawSamples,
      });
      summaryRows.push(summary);
    }
  } finally {
    if (cleanupUsers) {
      await cleanupBenchmarkUsers(adminApp, seededUsers);
    }
    await adminApp.delete();
  }

  const slug = getTimestampSlug();
  const rawFile = writeCsvFile(
    `scenario1_raw_samples_${slug}.csv`,
    ['tier', 'phase', 'userIndex', 'uid', 'status', 'errorCode', 'readMs', 'writeMs', 'totalMs', 'timestampIso'],
    rawSamples
  );
  const summaryFile = writeCsvFile(
    `scenario1_summary_${slug}.csv`,
    Object.keys(summaryRows[0] || {}),
    summaryRows
  );

  console.log('\n=== RINGKASAN HASIL SKENARIO 1 (SIAP JURNAL) ===');
  console.table(
    summaryRows.map((r) => ({
      Users: r.Concurrency,
      'Success(%)': r.SuccessRatePct,
      'Err/Rej(%)': r.ErrorRejectionRatePct,
      'Throughput(tx/s)': r.ThroughputTxPerSec,
      'Min(ms)': r.E2E_MinMs,
      'Avg(ms)': r.E2E_AvgMs,
      'P95(ms)': r.E2E_P95Ms,
      'P99(ms)': r.E2E_P99Ms,
      'Max(ms)': r.E2E_MaxMs,
      'DupReject(%)': r.DupRejectionRatePct,
    }))
  );

  console.log(`\n[CSV] Raw samples : ${rawFile}`);
  console.log(`[CSV] Ringkasan   : ${summaryFile}\n`);
}

main().catch((err) => {
  console.error('\n[FATAL ERROR]', err);
  process.exit(1);
});
