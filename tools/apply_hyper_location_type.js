const fs = require('node:fs');
const admin = require('firebase-admin');
const { getFirestore } = require('firebase-admin/firestore');

const PROJECT_ID = 'ssc-door-openclose';
const APPROVED_REPORT = 'production_hyper_dry_run_report.json';
const APPLY_REPORT = 'hyper_location_type_apply_report.json';

if (process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error('ABORTED: FIRESTORE_EMULATOR_HOST is set. Production emulator use is prohibited.');
}

admin.initializeApp({ projectId: PROJECT_ID });
const db = getFirestore();

const source = JSON.parse(fs.readFileSync('tools/hyper_doors.json', 'utf8'));
const approved = JSON.parse(fs.readFileSync(APPROVED_REPORT, 'utf8'));

if (approved.projectId !== PROJECT_ID || approved.mode !== 'read-only-production-dry-run' || approved.emulator !== false) {
  throw new Error('ABORTED: Approved report project/mode/emulator verification failed.');
}

async function main() {
  if (source.length !== 28) throw new Error(`ABORTED: Source must contain exactly 28 records; found ${source.length}.`);

  const approvedByQr = new Map(approved.records.map(record => [record.qrId, record]));
  const sourceByQr = new Map();
  for (const row of source) {
    if (row.location_type !== 'hyper') throw new Error(`ABORTED: Invalid source location_type for ${row.qr_id}.`);
    if (sourceByQr.has(row.qr_id)) throw new Error(`ABORTED: Duplicate source QR ID ${row.qr_id}.`);
    sourceByQr.set(row.qr_id, row);
  }

  if (sourceByQr.size !== 28) throw new Error('ABORTED: Source QR ID count is not 28.');

  const before = new Map();
  const abortReasons = [];

  for (const [qrId, row] of sourceByQr) {
    const approvedRecord = approvedByQr.get(qrId);
    if (!approvedRecord) {
      abortReasons.push({ qrId, reason: 'Missing from approved dry-run report' });
      continue;
    }

    const snapshot = await db.collection('doors').where('qr_id', '==', qrId).get();
    if (snapshot.size !== 1) {
      abortReasons.push({ qrId, reason: `Expected exactly 1 live document; found ${snapshot.size}` });
      continue;
    }

    const doc = snapshot.docs[0];
    const data = doc.data();

    if (Object.prototype.hasOwnProperty.call(data, 'location_type') && data.location_type !== null) {
      abortReasons.push({ qrId, reason: `Current location_type is ${JSON.stringify(data.location_type)}, expected null or absent` });
    }

    if (data.qr_id !== qrId) abortReasons.push({ qrId, reason: `QR ID mismatch: ${JSON.stringify(data.qr_id)} vs ${qrId}` });
    if (data.door_id !== row.door_id) abortReasons.push({ qrId, reason: `Door ID mismatch: ${JSON.stringify(data.door_id)} vs ${JSON.stringify(row.door_id)}` });
    if (data.location !== row.location) abortReasons.push({ qrId, reason: `Location mismatch: ${JSON.stringify(data.location)} vs ${JSON.stringify(row.location)}` });
    if (data.zone !== row.zone) abortReasons.push({ qrId, reason: `Zone mismatch: ${JSON.stringify(data.zone)} vs ${JSON.stringify(row.zone)}` });

    if (approvedRecord.doorId !== row.door_id) abortReasons.push({ qrId, reason: 'Approved report Door ID differs from source' });
    if (approvedRecord.currentLocation !== row.location) abortReasons.push({ qrId, reason: 'Approved report Location differs from source' });
    if (approvedRecord.currentZone !== row.zone) abortReasons.push({ qrId, reason: 'Approved report Zone differs from source' });
    if (approvedRecord.currentLocationType !== null) abortReasons.push({ qrId, reason: 'Approved report location_type is no longer approved as null' });

    before.set(qrId, { documentId: doc.id, data: { ...data } });
  }

  if (abortReasons.length) {
    const report = {
      mode: 'aborted-production-apply',
      projectId: PROJECT_ID,
      emulator: false,
      generatedAt: new Date().toISOString(),
      updated: [],
      failures: abortReasons,
    };
    fs.writeFileSync(APPLY_REPORT, JSON.stringify(report, null, 2));
    console.error(JSON.stringify(report, null, 2));
    throw new Error(`ABORTED: ${abortReasons.length} safeguard failure(s). No documents were updated.`);
  }

  const batch = db.batch();
  for (const [qrId, record] of before) {
    batch.update(db.collection('doors').doc(record.documentId), { location_type: 'hyper' });
  }

  await batch.commit();

  const verification = [];
  for (const [qrId, record] of before) {
    const snapshot = await db.collection('doors').doc(record.documentId).get();
    if (!snapshot.exists) {
      verification.push({ qrId, documentId: record.documentId, status: 'failure', reason: 'Document disappeared after update' });
      continue;
    }

    const after = snapshot.data() || {};
    if (after.location_type !== 'hyper') {
      verification.push({ qrId, documentId: record.documentId, status: 'failure', reason: `location_type is ${JSON.stringify(after.location_type)} after update` });
      continue;
    }

    const unexpectedDifferences = [];
    const beforeKeys = new Set([...Object.keys(record.data), ...Object.keys(after)]);
    for (const key of beforeKeys) {
      if (key === 'location_type') continue;
      if (JSON.stringify(record.data[key]) !== JSON.stringify(after[key])) {
        unexpectedDifferences.push({ field: key, before: record.data[key] ?? null, after: after[key] ?? null });
      }
    }

    if (unexpectedDifferences.length) {
      verification.push({ qrId, documentId: record.documentId, status: 'failure', unexpectedDifferences });
    } else {
      verification.push({ qrId, documentId: record.documentId, status: 'success' });
    }
  }

  const successes = verification.filter(row => row.status === 'success');
  const failures = verification.filter(row => row.status === 'failure');
  const report = {
    mode: 'production-apply-readback-verified',
    projectId: PROJECT_ID,
    emulator: false,
    generatedAt: new Date().toISOString(),
    intendedScope: '28 approved HYPER records; location_type only',
    summary: {
      intended: 28,
      successfulUpdates: successes.length,
      failures: failures.length,
    },
    successfulUpdates: successes,
    failures,
  };

  fs.writeFileSync(APPLY_REPORT, JSON.stringify(report, null, 2));
  console.log(JSON.stringify(report, null, 2));
  console.log(`Report written to ${APPLY_REPORT}`);
}

main().catch(error => {
  console.error(error.stack || error.message);
  process.exit(1);
});
