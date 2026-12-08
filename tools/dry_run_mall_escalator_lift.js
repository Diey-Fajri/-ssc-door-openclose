const fs = require('node:fs');
const admin = require('firebase-admin');
const { getFirestore } = require('firebase-admin/firestore');

const PROJECT_ID = 'ssc-door-openclose';
const hyperQrIds = new Set([
  'SSC-D0022','SSC-D0023','SSC-D0024','SSC-D0025','SSC-D0026','SSC-D0027','SSC-D0028','SSC-D0029','SSC-D0030','SSC-D0031','SSC-D0032',
  'SSC-D0042','SSC-D0043','SSC-D0044','SSC-D0045','SSC-D0046','SSC-D0047','SSC-D0048','SSC-D0075','SSC-D0076','SSC-D0077','SSC-D0078','SSC-D0079','SSC-D0080','SSC-D0081','SSC-D0082','SSC-D0083','SSC-D0084'
]);
const exactLiftLocations = ['L1 PL1,2','L1 PL3,4','L1 PL5,6','L1 PL7,8','L1 PL9,10,11','L1 SL1','L1 SL2,3','L1 SL4,5','L1 SL6,7'];

if (process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Refusing emulator dry run');
admin.initializeApp({ projectId: PROJECT_ID });
const db = getFirestore();

(async () => {
  const snapshot = await db.collection('doors').get();
  const escalator = [];
  const exactLift = [];
  const liftVariants = [];
  const hyperLift = [];

  for (const doc of snapshot.docs) {
    const data = doc.data();
    const qrId = typeof data.qr_id === 'string' ? data.qr_id : doc.id;
    const location = typeof data.location === 'string' ? data.location.trim() : '';
    const record = {
      documentId: doc.id,
      qrId,
      doorId: data.door_id ?? '',
      location,
      zone: data.zone ?? '',
      level: data.level ?? '',
      doorGroup: data.door_group ?? '',
      locationType: data.location_type ?? null,
      status: data.status ?? '',
      active: data.active ?? null,
    };

    if (/ESCALATOR/i.test(location) && !hyperQrIds.has(qrId)) escalator.push(record);
    if (exactLiftLocations.includes(location) && !hyperQrIds.has(qrId)) exactLift.push(record);

    const liftText = `${location} ${data.level ?? ''} ${data.door_group ?? ''}`;
    const isLift = /(?:^|\W)(?:LIFT|PL\d|SL\d)/i.test(liftText);
    if (isLift && !hyperQrIds.has(qrId)) liftVariants.push(record);
    if (isLift && hyperQrIds.has(qrId)) hyperLift.push(record);
  }

  const l1Variants = liftVariants.filter(r => /^L1\b/i.test(r.location));
  const report = {
    projectId: PROJECT_ID,
    mode: 'read-only-dry-run',
    generatedAt: new Date().toISOString(),
    liveDoorCount: snapshot.size,
    totals: {
      escalator: escalator.length,
      exactLift: exactLift.length,
      mallLiftVariants: liftVariants.length,
      l1LiftVariants: l1Variants.length,
      excludedHyperLift: hyperLift.length,
    },
    exactLiftLocations: exactLiftLocations.map(location => ({
      location,
      matched: exactLift.some(r => r.location === location),
      recordCount: exactLift.filter(r => r.location === location).length,
    })),
    escalator,
    exactLift,
    l1LiftVariants: l1Variants,
    excludedHyperLift: hyperLift,
    safeguards: {
      qrMatchesDocumentId: escalator.concat(exactLift, liftVariants).every(r => r.documentId === r.qrId),
      noEscalatorHyper: escalator.every(r => !hyperQrIds.has(r.qrId)),
      noLiftHyper: exactLift.concat(liftVariants).every(r => !hyperQrIds.has(r.qrId)),
      noLiveChangesMade: true,
    },
  };

  fs.writeFileSync('mall_escalator_lift_dry_run_report.json', JSON.stringify(report, null, 2));
  console.log(JSON.stringify({
    summary: report.totals,
    exactLiftLocations: report.exactLiftLocations,
    escalator,
    l1LiftVariants: l1Variants,
    excludedHyperLift: hyperLift,
    safeguards: report.safeguards,
    reportFile: 'mall_escalator_lift_dry_run_report.json',
  }, null, 2));
})().catch(error => {
  console.error(error);
  process.exit(1);
});
