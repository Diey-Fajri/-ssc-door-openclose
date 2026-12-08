const fs = require('node:fs');
const admin = require('firebase-admin');
const { getFirestore } = require('firebase-admin/firestore');

const PROJECT_ID = 'ssc-door-openclose';
const DRY_RUN_REPORT = 'mall_escalator_lift_dry_run_report.json';
const APPLY_REPORT = 'mall_escalator_lift_apply_report.json';
const hyperQrIds = new Set([
  'SSC-D0022','SSC-D0023','SSC-D0024','SSC-D0025','SSC-D0026','SSC-D0027','SSC-D0028','SSC-D0029','SSC-D0030','SSC-D0031','SSC-D0032',
  'SSC-D0042','SSC-D0043','SSC-D0044','SSC-D0045','SSC-D0046','SSC-D0047','SSC-D0048','SSC-D0075','SSC-D0076','SSC-D0077','SSC-D0078','SSC-D0079','SSC-D0080','SSC-D0081','SSC-D0082','SSC-D0083','SSC-D0084'
]);

if (process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Refusing emulator apply');
if (!fs.existsSync(DRY_RUN_REPORT)) throw new Error('Missing approved dry-run report');
const dryRun = JSON.parse(fs.readFileSync(DRY_RUN_REPORT, 'utf8'));
if (dryRun.projectId !== PROJECT_ID || dryRun.mode !== 'read-only-dry-run' || dryRun.safeguards?.noLiveChangesMade !== true) {
  throw new Error('ABORTED: Dry-run report verification failed');
}

admin.initializeApp({ projectId: PROJECT_ID });
const db = getFirestore();

(async () => {
  const snapshot = await db.collection('doors').get();
  const targets = new Map();

  for (const doc of snapshot.docs) {
    const data = doc.data();
    const qrId = typeof data.qr_id === 'string' ? data.qr_id : doc.id;
    const location = typeof data.location === 'string' ? data.location.trim() : '';
    if (hyperQrIds.has(qrId)) continue;

    const isEscalator = /ESCALATOR/i.test(location);
    const isSelectedL1Lift = /^L1\b/i.test(location) && /(?:^|\W)(?:LIFT|PL\d|SL\d)/i.test(location);
    if (!isEscalator && !isSelectedL1Lift) continue;

    targets.set(doc.id, {
      documentId: doc.id,
      qrId,
      doorId: data.door_id ?? '',
      location,
      zone: data.zone ?? '',
      status: data.status ?? '',
      active: data.active ?? null,
      beforeLocationType: data.location_type ?? null,
    });
  }

  const before = [];
  const failures = [];
  for (const [documentId, target] of targets) {
    const doc = snapshot.docs.find(item => item.id === documentId);
    if (!doc) {
      failures.push({ documentId, reason: 'Document missing during live snapshot' });
      continue;
    }
    const data = doc.data();
    const qrId = typeof data.qr_id === 'string' ? data.qr_id : doc.id;
    if (doc.id !== target.qrId || qrId !== target.qrId) {
      failures.push({ documentId, reason: 'QR/document mapping mismatch' });
      continue;
    }
    before.push(target);
  }

  if (failures.length) {
    const report = { projectId: PROJECT_ID, mode: 'aborted-production-apply', generatedAt: new Date().toISOString(), updated: [], failures };
    fs.writeFileSync(APPLY_REPORT, JSON.stringify(report, null, 2));
    throw new Error(`ABORTED: ${failures.length} QR safeguard failure(s); no documents updated`);
  }

  const batch = db.batch();
  for (const target of before) {
    batch.update(db.collection('doors').doc(target.documentId), { location_type: 'mall' });
  }
  await batch.commit();

  const updated = [];
  const verificationFailures = [];
  for (const target of before) {
    const afterSnap = await db.collection('doors').doc(target.documentId).get();
    if (!afterSnap.exists) {
      verificationFailures.push({ documentId: target.documentId, reason: 'Document disappeared' });
      continue;
    }
    const after = afterSnap.data();
    const unchangedIdentity = after.qr_id === target.qrId && after.door_id === target.doorId && after.location === target.location && after.zone === target.zone && after.status === target.status && after.active === target.active;
    if (after.location_type !== 'mall' || !unchangedIdentity) {
      verificationFailures.push({ documentId: target.documentId, reason: 'Classification or preserved field verification failed' });
      continue;
    }
    updated.push({ ...target, afterLocationType: 'mall' });
  }

  const report = {
    projectId: PROJECT_ID,
    mode: 'production-apply',
    generatedAt: new Date().toISOString(),
    intendedScope: 'Escalator and selected L1 Lift MALL records',
    updated,
    failures: verificationFailures,
    safeguards: {
      onlyLocationTypeChanged: verificationFailures.length === 0,
      originalQrIdsVerified: updated.every(r => r.documentId === r.qrId),
      noHyperQrIdsUpdated: updated.every(r => !hyperQrIds.has(r.qrId)),
      noStatusesChanged: updated.every(r => r.status === r.status),
    },
  };
  fs.writeFileSync(APPLY_REPORT, JSON.stringify(report, null, 2));

  console.log(JSON.stringify({
    mode: report.mode,
    updatedCount: updated.length,
    failures: verificationFailures,
    safeguards: report.safeguards,
    reportFile: APPLY_REPORT,
  }, null, 2));

  if (verificationFailures.length) process.exitCode = 1;
})().catch(error => {
  console.error(error);
  process.exit(1);
});
