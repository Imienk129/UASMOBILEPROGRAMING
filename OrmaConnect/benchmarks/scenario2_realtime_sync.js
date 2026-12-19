/**
 * SKENARIO 2: Benchmarking Latensi Sinkronisasi Real-Time (Read Stream)
 *
 * Mengukur waktu propagasi end-to-end (ms) dari saat Pengurus memperbarui
 * status/progres dokumen `activities` atau `tasks` di Firestore hingga
 * listener real-time (`onSnapshot`, lapisan dasar Riverpod StreamProvider)
 * pada klien Anggota terpisah menerima pembaruan tersebut.
 *
 * Jalankan (Emulator default):
 *   node scenario2_realtime_sync.js
 * Opsi CLI:
 *   --iterations=50       (jumlah siklus update per koleksi, default: 50)
 *   --delay-ms=150        (jeda antar iterasi dalam ms, default: 150)
 *   --cleanup             (hapus dokumen & akun uji setelah selesai)
 */

const admin = require('firebase-admin');
const {
  collection,
  doc,
  orderBy,
  query,
  where,
  onSnapshot,
  updateDoc,
  serverTimestamp,
} = require('firebase/firestore');
const {
  getTimestampSlug,
  resolveTargetConfig,
  initAdminSdk,
  createAuthenticatedClient,
  summarizeLatencies,
  writeCsvFile,
  sleep,
  parseCliArgs,
} = require('./lib/bench_utils');

const PENGURUS_EMAIL = 'bench_sync_pengurus@bench.ormaconnect.test';
const ANGGOTA_EMAIL = 'bench_sync_anggota@bench.ormaconnect.test';
const BENCH_PASSWORD = 'BenchUser2026!';

async function ensureSyncActorsAndDocs(adminApp) {
  const auth = adminApp.auth();
  const db = adminApp.firestore();

  async function upsertUser(email, name, role, position) {
    let userRecord;
    try {
      userRecord = await auth.getUserByEmail(email);
    } catch (_) {
      userRecord = await auth.createUser({
        email,
        password: BENCH_PASSWORD,
        displayName: name,
      });
    }

    await db.collection('users').doc(userRecord.uid).set(
      {
        uid: userRecord.uid,
        name,
        email,
        phone: '081299998888',
        role,
        position,
        photoUrl: null,
        isActive: true,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    return userRecord.uid;
  }

  const pengurusUid = await upsertUser(
    PENGURUS_EMAIL,
    'Pengurus Benchmark',
    'pengurus',
    'Koordinator Acara'
  );
  const anggotaUid = await upsertUser(
    ANGGOTA_EMAIL,
    'Anggota Listener Benchmark',
    'anggota',
    'Anggota Aktif'
  );

  const activityId = `bench_sync_activity_${Date.now()}`;
  const taskId = `bench_sync_task_${Date.now()}`;

  await db.collection('activities').doc(activityId).set({
    title: 'Benchmark Real-Time Sync Activity',
    description: 'init',
    location: 'Auditorium Kampus',
    startDate: admin.firestore.Timestamp.now(),
    endDate: admin.firestore.Timestamp.fromDate(new Date(Date.now() + 3600 * 1000)),
    status: 'planned',
    progress: 0,
    createdBy: pengurusUid,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  await db.collection('tasks').doc(taskId).set({
    title: 'Benchmark Real-Time Sync Task',
    description: 'init',
    assignedTo: anggotaUid,
    assignedBy: pengurusUid,
    deadline: admin.firestore.Timestamp.fromDate(new Date(Date.now() + 86400 * 1000)),
    priority: 'high',
    status: 'pending',
    activityId,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  return { pengurusUid, anggotaUid, activityId, taskId };
}

/**
 * Mengukur latensi propagasi stream untuk satu koleksi (activities atau tasks).
 */
async function benchmarkStreamCollection({
  label,
  writerDb,
  listenerQuery,
  docRef,
  targetDocId,
  iterations,
  delayMs,
  buildPayload,
  rawSamples,
}) {
  console.log(`\n[${label}] Memulai listener stream & pemanasan (${iterations} iterasi)...`);

  let pendingResolver = null;
  let expectedMarker = null;
  let initialReceived = false;
  let resolveInitial = null;
  const initialPromise = new Promise((r) => (resolveInitial = r));

  const unsubscribe = onSnapshot(listenerQuery, (snapshot) => {
    if (!initialReceived) {
      initialReceived = true;
      resolveInitial();
    }

    if (!pendingResolver || !expectedMarker) return;
    // Pastikan bukan pending write lokal (karena writer & listener terpisah, ini selalu false dari server/emulator)
    if (snapshot.metadata.hasPendingWrites) return;

    const targetDoc = snapshot.docs.find((d) => d.id === targetDocId);
    if (targetDoc && targetDoc.data().description === expectedMarker) {
      const tReceive = performance.now();
      const resolve = pendingResolver;
      pendingResolver = null;
      expectedMarker = null;
      resolve(tReceive);
    }
  });

  await initialPromise;

  const e2eLatencies = [];
  const ackLatencies = [];
  const serverPushLatencies = [];
  let successCount = 0;
  let timeoutOrErrorCount = 0;

  for (let i = 1; i <= iterations; i++) {
    const marker = `bench_seq_${label}_${i}_${Date.now()}`;
    expectedMarker = marker;

    const waitSnapshotPromise = new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        pendingResolver = null;
        expectedMarker = null;
        reject(new Error('Stream propagation timeout (>10000ms)'));
      }, 10000);

      pendingResolver = (tReceive) => {
        clearTimeout(timer);
        resolve(tReceive);
      };
    });

    const payload = buildPayload(i, marker);
    const tWriteStart = performance.now();

    try {
      const [tAck, tReceive] = await Promise.all([
        updateDoc(docRef, payload).then(() => performance.now()),
        waitSnapshotPromise,
      ]);

      const endToEndMs = Number((tReceive - tWriteStart).toFixed(2));
      const writeAckMs = Number((tAck - tWriteStart).toFixed(2));
      const serverPushMs = Number((tReceive - tAck).toFixed(2));

      e2eLatencies.push(endToEndMs);
      ackLatencies.push(writeAckMs);
      serverPushLatencies.push(serverPushMs);
      successCount++;

      rawSamples.push({
        collection: label,
        iteration: i,
        status: 'success',
        writeAckMs,
        serverPushMs,
        endToEndMs,
        timestampIso: new Date().toISOString(),
      });
    } catch (err) {
      timeoutOrErrorCount++;
      rawSamples.push({
        collection: label,
        iteration: i,
        status: 'error',
        writeAckMs: '',
        serverPushMs: '',
        endToEndMs: '',
        timestampIso: new Date().toISOString(),
      });
      console.error(`  [${label}] Iterasi ${i} gagal: ${err.message}`);
    }

    if (delayMs > 0) await sleep(delayMs);
  }

  unsubscribe();

  const stats = summarizeLatencies(e2eLatencies);
  const ackStats = summarizeLatencies(ackLatencies);
  const successRate = Number(((successCount / iterations) * 100).toFixed(2));

  return {
    Collection: label,
    Iterations: iterations,
    SuccessCount: successCount,
    ErrorCount: timeoutOrErrorCount,
    SuccessRatePct: successRate,
    MinMs: stats.min,
    AvgMs: stats.avg,
    P50Ms: stats.p50,
    P95Ms: stats.p95,
    P99Ms: stats.p99,
    MaxMs: stats.max,
    StdDevMs: stats.stdDev,
    WriteAckAvgMs: ackStats.avg,
  };
}

async function main() {
  const args = parseCliArgs(process.argv);
  const iterations = Number(args.iterations || 50);
  const delayMs = Number(args['delay-ms'] || 150);
  const cleanup = Boolean(args.cleanup);

  const target = resolveTargetConfig();
  console.log(`\n[OrmaConnect Benchmark - Skenario 2: Latensi Sinkronisasi Real-Time]`);
  console.log(`Mode Target : ${target.mode.toUpperCase()}`);
  console.log(`Project ID  : ${target.projectId}`);
  console.log(`Iterasi     : ${iterations} per koleksi (jeda ${delayMs} ms)\n`);

  const adminApp = initAdminSdk(target);
  const { anggotaUid, activityId, taskId } = await ensureSyncActorsAndDocs(adminApp);

  // Dua klien terisolasi: Pengurus (Writer) & Anggota (Listener)
  const writerClient = await createAuthenticatedClient(
    target,
    `sync_writer_${Date.now()}`,
    PENGURUS_EMAIL,
    BENCH_PASSWORD
  );
  const listenerClient = await createAuthenticatedClient(
    target,
    `sync_listener_${Date.now()}`,
    ANGGOTA_EMAIL,
    BENCH_PASSWORD
  );

  const rawSamples = [];
  const summaryRows = [];

  try {
    // 1. Stream Activities (memiripkan ActivityRepository.streamActivities())
    const activitiesQuery = query(
      collection(listenerClient.db, 'activities'),
      orderBy('startDate', 'asc')
    );
    const actSummary = await benchmarkStreamCollection({
      label: 'activities',
      writerDb: writerClient.db,
      listenerQuery: activitiesQuery,
      docRef: doc(writerClient.db, 'activities', activityId),
      targetDocId: activityId,
      iterations,
      delayMs,
      buildPayload: (i, marker) => ({
        progress: (i * 2) % 101,
        status: i % 2 === 0 ? 'ongoing' : 'planned',
        description: marker,
        updatedAt: serverTimestamp(),
      }),
      rawSamples,
    });
    summaryRows.push(actSummary);

    // 2. Stream Tasks (memiripkan TaskRepository.streamTasksForUser(uid))
    const tasksQuery = query(
      collection(listenerClient.db, 'tasks'),
      where('assignedTo', '==', anggotaUid)
    );
    const taskStatuses = ['pending', 'in_progress', 'completed'];
    const taskSummary = await benchmarkStreamCollection({
      label: 'tasks',
      writerDb: writerClient.db,
      listenerQuery: tasksQuery,
      docRef: doc(writerClient.db, 'tasks', taskId),
      targetDocId: taskId,
      iterations,
      delayMs,
      buildPayload: (i, marker) => ({
        status: taskStatuses[i % taskStatuses.length],
        description: marker,
        updatedAt: serverTimestamp(),
      }),
      rawSamples,
    });
    summaryRows.push(taskSummary);
  } finally {
    await writerClient.dispose();
    await listenerClient.dispose();

    const db = adminApp.firestore();
    await db.collection('activities').doc(activityId).delete();
    await db.collection('tasks').doc(taskId).delete();

    if (cleanup) {
      const auth = adminApp.auth();
      for (const email of [PENGURUS_EMAIL, ANGGOTA_EMAIL]) {
        try {
          const u = await auth.getUserByEmail(email);
          await auth.deleteUser(u.uid);
          await db.collection('users').doc(u.uid).delete();
        } catch (_) {}
      }
    }
    await adminApp.delete();
  }

  const slug = getTimestampSlug();
  const rawFile = writeCsvFile(
    `scenario2_raw_samples_${slug}.csv`,
    ['collection', 'iteration', 'status', 'writeAckMs', 'serverPushMs', 'endToEndMs', 'timestampIso'],
    rawSamples
  );
  const summaryFile = writeCsvFile(
    `scenario2_summary_${slug}.csv`,
    Object.keys(summaryRows[0] || {}),
    summaryRows
  );

  console.log('\n=== RINGKASAN HASIL SKENARIO 2 (SIAP JURNAL) ===');
  console.table(
    summaryRows.map((r) => ({
      Collection: r.Collection,
      'Success(%)': r.SuccessRatePct,
      'Min(ms)': r.MinMs,
      'Avg(ms)': r.AvgMs,
      'P50(ms)': r.P50Ms,
      'P95(ms)': r.P95Ms,
      'P99(ms)': r.P99Ms,
      'Max(ms)': r.MaxMs,
      'WriteAckAvg(ms)': r.WriteAckAvgMs,
    }))
  );

  console.log(`\n[CSV] Raw samples : ${rawFile}`);
  console.log(`[CSV] Ringkasan   : ${summaryFile}\n`);
}

main().catch((err) => {
  console.error('\n[FATAL ERROR]', err);
  process.exit(1);
});
