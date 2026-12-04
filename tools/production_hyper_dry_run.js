const fs = require('node:fs');
const admin = require('firebase-admin');
const { getFirestore } = require('firebase-admin/firestore');

const PROJECT_ID = 'ssc-door-openclose';
const REPORT_PATH = 'production_hyper_dry_run_report.json';

if (process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error('Refusing to run: FIRESTORE_EMULATOR_HOST is set. Production emulator use is prohibited.');
}

admin.initializeApp({ projectId: PROJECT_ID });
const db = getFirestore();

const source = JSON.parse(fs.readFileSync('tools/hyper_doors.json', 'utf8'));

async function main() {
  const snapshot = await db.collection('doors').get();

  const sourceQrCounts = new Map();
  for (const row of source) {
    sourceQrCounts.set(row.qr_id, (sourceQrCounts.get(row.qr_id) || 0) + 1);
  }
  if (source.length !== 28 || sourceQrCounts.size !== 28) {
    throw new Error(`Source validation failed: expected 28 rows and 28 unique QR IDs; found ${source.length} rows and ${sourceQrCounts.size} unique IDs.`);
  }

  const liveDocs = snapshot.docs.map(doc => ({ documentId: doc.id, ...doc.data() }));

  const liveQrGroups = new Map();
  for (const doc of liveDocs) {
    const qrId = typeof doc.qr_id === 'string' ? doc.qr_id : '';
    if (!qrId) continue;
    const group = liveQrGroups.get(qrId) || [];
    group.push(doc);
    liveQrGroups.set(qrId, group);
  }

  const records = [];
  const missing = [];
  const mismatched = [];
  const matched = [];

  for (const row of source) {
    const matches = liveQrGroups.get(row.qr_id) || [];

    if (matches.length === 0) {
      const record = {
        qrId: row.qr_id,
        doorId: row.door_id,
        currentLocationType: null,
        proposedLocationType: 'hyper',
        currentLocation: null,
        currentZone: null,
        status: 'missing',
        documentId: null,
        metadataMismatch: null,
      };
      missing.push(record);
      records.push(record);
      continue;
    }

    if (matches.length > 1) {
      for (const existing of matches) {
        records.push({
          qrId: row.qr_id,
          doorId: row.door_id,
          currentLocationType: existing.location_type ?? null,
          proposedLocationType: 'hyper',
          currentLocation: existing.location ?? null,
          currentZone: existing.zone ?? null,
          status: 'duplicate',
          documentId: existing.documentId,
          metadataMismatch: {
            doorId: existing.door_id !== row.door_id ? { source: row.door_id, current: existing.door_id ?? null } : null,
            location: existing.location !== row.location ? { source: row.location, current: existing.location ?? null } : null,
            zone: existing.zone !== row.zone ? { source: row.zone, current: existing.zone ?? null } : null,
            level: existing.level !== row.level ? { source: row.level, current: existing.level ?? null } : null,
            doorGroup: existing.door_group !== row.door_group ? { source: row.door_group, current: existing.door_group ?? null } : null,
          },
        });
      }
      continue;
    }

    const existing = matches[0];
    const metadataMismatch = {};
    for (const field of ['door_id', 'location', 'zone', 'level', 'door_group']) {
      const sourceField = field === 'door_id' ? row.door_id : field === 'door_group' ? row.door_group : row[field];
      if (existing[field] !== sourceField) {
        metadataMismatch[field] = { source: sourceField, current: existing[field] ?? null };
      }
    }

    const classificationMismatch = existing.location_type !== 'hyper';
    const record = {
      qrId: row.qr_id,
      doorId: row.door_id,
      currentLocationType: existing.location_type ?? null,
      proposedLocationType: 'hyper',
      currentLocation: existing.location ?? null,
      currentZone: existing.zone ?? null,
      status: classificationMismatch || Object.keys(metadataMismatch).length
        ? 'mismatch'
        : 'match',
      documentId: existing.documentId,
      metadataMismatch: Object.keys(metadataMismatch).length ? metadataMismatch : null,
    };
    records.push(record);

    if (record.status === 'match') matched.push(record);
    else mismatched.push(record);
  }

  const duplicateQrIds = [...liveQrGroups.entries()
    .filter(([, docs]) => docs.length > 1)
    .map(([qrId, docs]) => ({ qrId, documentIds: docs.map(doc => doc.documentId), count: docs.length }))];

  const report = {
    mode: 'read-only-production-dry-run',
    projectId: PROJECT_ID,
    emulator: false,
    generatedAt: new Date().toISOString(),
    liveDoorCount: liveDocs.length,
    sourceRows: source.length,
    uniqueSourceQrIds: sourceQrCounts.size,
    summary: {
      matched: matched.length,
      mismatched: mismatched.length,
      missing: missing.length,
      duplicateSourceQrRecords: records.filter(row => row.status === 'duplicate').length,
      duplicateQrIdsLive: duplicateQrIds.length,
    },
    records,
    missing,
    mismatched,
    duplicateQrIds,
  };

  fs.writeFileSync(REPORT_PATH, JSON.stringify(report, null, 2));
  console.log(JSON.stringify(report, null, 2));
  console.log(`Report written to ${REPORT_PATH}`);
}

main().catch(error => {
  console.error(error.stack || error.message);
  process.exit(1);
});
