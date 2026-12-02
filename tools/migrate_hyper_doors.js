const fs = require('node:fs');
const admin = require('firebase-admin');
const { getFirestore } = require('firebase-admin/firestore');

const args = process.argv.slice(2);
const APPLY = args.includes('--apply');
const ALLOW_PRODUCTION = args.includes('--allow-production');
const CONFIRM_PRODUCTION = args.includes('--confirm-production');

const PROJECT_ID = process.env.GCLOUD_PROJECT || process.env.FIREBASE_CONFIG_PROJECT_ID || '';
const EMULATOR_HOST = process.env.FIRESTORE_EMULATOR_HOST;

if (!PROJECT_ID) {
  throw new Error('Set GCLOUD_PROJECT explicitly. Production writes are disabled without explicit project selection.');
}

if (APPLY && !EMULATOR_HOST) {
  if (!ALLOW_PRODUCTION || !CONFIRM_PRODUCTION) {
    throw new Error('Production writes require --allow-production --confirm-production and FIRESTORE_EMULATOR_HOST must be unset.');
  }
  if (PROJECT_ID !== 'ssc-door-openclose') {
    throw new Error('Refusing to write to unexpected project. Expected ssc-door-openclose.');
  }
}

admin.initializeApp({ projectId: PROJECT_ID });
const db = getFirestore();

const source = JSON.parse(fs.readFileSync('tools/hyper_doors.json', 'utf8'));

const expectedLevelCounts = {
  'BASEMENT 2': 11,
  'BASEMENT 1': 7,
  'SPACE LV3': 10,
};

function validateSource() {
  const qrCounts = new Map();
  const doorCounts = new Map();
  const levelCounts = {};

  if (source.length !== 28) throw new Error(`Expected 28 source rows, found ${source.length}`);

  for (const row of source) {
    if (typeof row.door_id !== 'string') throw new Error(`door_id must be a string: ${JSON.stringify(row)}`);
    if (typeof row.location !== 'string') throw new Error(`location must be a string: ${JSON.stringify(row)}`);
    if (typeof row.zone !== 'string') throw new Error(`zone must be a string: ${JSON.stringify(row)}`);
    if (typeof row.qr_id !== 'string' || row.qr_id.length === 0) throw new Error('Every qr_id must be a non-empty string');
    if (row.location_type !== 'hyper') throw new Error(`Invalid location_type for ${row.qr_id}`);

    qrCounts.set(row.qr_id, (qrCounts.get(row.qr_id) || 0) + 1);
    doorCounts.set(row.door_id, (doorCounts.get(row.door_id) || 0) + 1);
    levelCounts[row.level] = (levelCounts[row.level] || 0) + 1;
  }

  const duplicateQrIds = [...qrCounts].filter(([, count]) => count > 1).map(([qrId]) => qrId);
  if (duplicateQrIds.length) throw new Error(`Duplicate source QR IDs: ${duplicateQrIds.join(', ')}`);
  if (qrCounts.size !== 28) throw new Error(`Expected 28 unique QR IDs, found ${qrCounts.size}`);

  for (const [level, count] of Object.entries(expectedLevelCounts)) {
    if (levelCounts[level] !== count) {
      throw new Error(`Expected ${count} rows at ${level}, found ${levelCounts[level] || 0}`);
    }
  }

  return {
    sourceRows: source.length,
    uniqueQrIds: qrCounts.size,
    levelCounts,
    duplicateDoorIds: [...doorCounts].filter(([, count]) => count > 1).map(([doorId, count]) => ({ doorId, count })),
  };
}

async function auditOne(row) {
  const snapshot = await db.collection('doors').where('qr_id', '==', row.qr_id).get();

  if (snapshot.empty) {
    return { status: 'missing', qr_id: row.qr_id, door_id: row.door_id };
  }

  if (snapshot.size > 1) {
    return {
      status: 'duplicate',
      qr_id: row.qr_id,
      matchedDocumentIds: snapshot.docs.map(doc => doc.id),
    };
  }

  const document = snapshot.docs[0];
  const existing = document.data();
  const mismatches = {};

  for (const field of ['door_id', 'location', 'zone']) {
    if (existing[field] !== row[field]) mismatches[field] = { source: row[field], existing: existing[field] ?? null };
  }

  if (existing.qr_id !== row.qr_id) {
    mismatches.qr_id = { source: row.qr_id, existing: existing.qr_id ?? null };
  }

  const classificationWillChange =
    existing.location_type !== row.location_type
    || existing.level !== row.level
    || existing.door_group !== row.door_group;

  const base = {
    status: Object.keys(mismatches).length ? 'mismatched' : 'matched',
    documentId: document.id,
    qr_id: row.qr_id,
    door_id: row.door_id,
    mismatches,
    classificationWillChange,
    statusPreserved: existing.status,
  };

  const isExactMatch = Object.keys(mismatches).length === 0;

  if (APPLY && isExactMatch && classificationWillChange) {
    await document.ref.update({
      location_type: row.location_type,
      level: row.level,
      door_group: row.door_group,
    });
    base.applied = true;
  } else if (classificationWillChange) {
    base.applied = false;
  } else {
    base.applied = false;
  }

  return base;
}

(async () => {
  const sourceValidation = validateSource();
  const report = {
    mode: APPLY ? 'apply' : 'dry-run',
    projectId: PROJECT_ID,
    emulator: Boolean(EMULATOR_HOST),
    sourceValidation,
    matched: [],
    missing: [],
    duplicate: [],
    mismatched: [],
  };

  for (const row of source) {
    const result = await auditOne(row);
    if (result.status === 'matched') report.matched.push(result);
    else if (result.status === 'missing') report.missing.push(result);
    else if (result.status === 'duplicate') report.duplicate.push(result);
    else report.mismatched.push(result);
  }

  const reportPath = APPLY
    ? 'hyper_migration_apply_report.json'
    : 'hyper_migration_dry_run_report.json';
  fs.writeFileSync(reportPath, JSON.stringify(report, null, 2));
  console.log(JSON.stringify(report, null, 2));
  console.log(`Report written to ${reportPath}`);
})().catch(error => {
  console.error(error.stack || error.message);
  process.exit(1);
});
