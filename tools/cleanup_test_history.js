const fs = require('node:fs');
const admin = require('firebase-admin');
const { getFirestore } = require('firebase-admin/firestore');

const PROJECT_ID = 'ssc-door-openclose';
const TARGET_QR_ID_ARG = process.argv.find(argument => argument.startsWith('--target-qr-id='));
const TARGET_QR_ID = TARGET_QR_ID_ARG
  ? TARGET_QR_ID_ARG.slice('--target-qr-id='.length).trim()
  : 'SSC-0127';
const CONFIRM_TEXT = `RESET_${TARGET_QR_ID.replace(/[^A-Za-z0-9]/g, '')}_AND_CLEAR_TEST_HISTORY`;
const REPORT_PATH = 'test_history_cleanup_report.json';

if (process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error('ABORTED: Emulator host is set. Production cleanup is prohibited.');
}

admin.initializeApp({ projectId: PROJECT_ID });
const db = getFirestore();

function matchesHistoryReference(value, historyIds) {
  if (typeof value !== 'string') return false;
  return historyIds.has(value) || value.includes('door_history/');
}

async function scanReferences(historyIds) {
  const references = [];
  const collections = await db.listCollections();

  for (const collection of collections) {
    if (collection.id === 'door_history') continue;

    const snapshot = await collection.get();
    for (const doc of snapshot.docs) {
      const data = doc.data();
      const foundFields = [];

      function inspect(value, path) {
        if (typeof value === 'object' && value !== null) {
          for (const [key, nested] of Object.entries(value)) {
            inspect(nested, path ? `${path}.${key}` : key);
          }
        } else if (matchesHistoryReference(value, historyIds) ||
          (typeof path === 'string' && /history/i.test(path) && typeof value === 'string')) {
          foundFields.push({ path, value });
        }
      }

      inspect(data, '');
      if (foundFields.length) {
        references.push({ collection: collection.id, documentId: doc.id, fields: foundFields });
      }
    }
  }

  return references;
}

async function main() {
  const applyMode = process.argv.includes(`--confirm=${CONFIRM_TEXT}`);

  const doorByDocumentId = await db.collection('doors').doc(TARGET_QR_ID).get();
  const doorByQrQuery = await db.collection('doors').where('qr_id', '==', TARGET_QR_ID).get();

  const matches = new Map();
  if (doorByDocumentId.exists) matches.set(doorByDocumentId.id, doorByDocumentId);
  for (const doc of doorByQrQuery.docs) matches.set(doc.id, doc);

  if (matches.size !== 1) {
    throw new Error(`ABORTED: Expected exactly one live door with QR ID ${TARGET_QR_ID}; found ${matches.size}.`);
  }

  const [doorDocumentId, doorSnapshot] = [...matches.entries()][0];
  const doorBefore = doorSnapshot.data();

  const historySnapshot = await db.collection('door_history').get();
  const historyIds = new Set(historySnapshot.docs.map(doc => doc.id));
  const references = await scanReferences(historyIds);

  const report = {
    generatedAt: new Date().toISOString(),
    projectId: PROJECT_ID,
    emulator: false,
    mode: applyMode ? 'production-confirmed-cleanup' : 'read-only-dry-run',
    confirmationText: applyMode ? CONFIRM_TEXT : null,
    affected: {
      doorCollection: 'doors',
      doorDocumentId,
      qrId: doorBefore.qr_id ?? TARGET_QR_ID,
      doorId: doorBefore.door_id ?? null,
      location: doorBefore.location ?? null,
      locationType: doorBefore.location_type ?? null,
      statusBefore: doorBefore.status ?? null,
      statusAfter: 'closed',
      historyCollection: 'door_history',
      historyDocumentCount: historySnapshot.size,
    },
    references,
    noOtherCollectionsDeleted: true,
  };

  fs.writeFileSync(REPORT_PATH, JSON.stringify(report, null, 2));

  if (!applyMode) {
    console.log(JSON.stringify(report, null, 2));
    console.log('\nDRY-RUN ONLY. No Firestore documents were changed or deleted.');
    console.log(`To execute: node tools/cleanup_test_history.js --confirm=${CONFIRM_TEXT}`);
    return;
  }

  if (doorSnapshot.data().qr_id !== TARGET_QR_ID && doorDocumentId !== TARGET_QR_ID) {
    throw new Error('ABORTED: QR identity changed between report scan and apply. No changes made.');
  }

  const batch = db.batch();
  batch.update(db.collection('doors').doc(doorDocumentId), { status: 'closed' });

  await batch.commit();

  for (let start = 0; start < historySnapshot.docs.length; start += 400) {
    const deleteBatch = db.batch();
    const chunk = historySnapshot.docs.slice(start, start + 400);
    for (const historyDoc of chunk) {
      deleteBatch.delete(db.collection('door_history').doc(historyDoc.id));
    }
    await deleteBatch.commit();
  }

  const doorAfter = await db.collection('doors').doc(doorDocumentId).get();
  const historyAfter = await db.collection('door_history').get();
  if (!doorAfter.exists) throw new Error('ABORTED: Target door disappeared after cleanup.');

  const afterData = doorAfter.data();
  const preservedFields = ['qr_id', 'door_id', 'location', 'location_type', 'active', 'zone', 'door_group', 'last_history_id', 'imported_at'];
  const verification = {};
  for (const field of preservedFields) {
    verification[field] = {
      before: doorBefore[field] ?? null,
      after: afterData[field] ?? null,
      unchanged: JSON.stringify(doorBefore[field] ?? null) === JSON.stringify(afterData[field] ?? null),
    };
  }

  if (afterData.status !== 'closed') {
    throw new Error('ABORTED: Target door status verification failed.');
  }
  const changedPreservedField = Object.values(verification).find(field => !field.unchanged);
  if (changedPreservedField) {
    throw new Error('ABORTED: A preserved target-door field changed. Review report.');
  }
  if (historyAfter.size !== 0) {
    throw new Error(`ABORTED: History cleanup verification found ${historyAfter.size} documents remaining.`);
  }

  report.mode = 'production-confirmed-cleanup-complete';
  report.affected.statusAfter = afterData.status;
  report.affected.historyDocumentCountAfter = historyAfter.size;
  report.verification = verification;
  fs.writeFileSync(REPORT_PATH, JSON.stringify(report, null, 2));
  console.log(JSON.stringify(report, null, 2));
}

main().catch(error => {
  console.error(error.stack || error.message);
  process.exit(1);
});
