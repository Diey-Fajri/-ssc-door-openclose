const fs = require('node:fs');
const admin = require('firebase-admin');
const { getFirestore } = require('firebase-admin/firestore');

const PROJECT_ID = 'ssc-door-openclose';
const REPORT_PATH = 'historical_events_20261206_07_dry_run_report.json';
const hyperQrIds = new Set([
  'SSC-D0022','SSC-D0023','SSC-D0024','SSC-D0025','SSC-D0026','SSC-D0027','SSC-D0028','SSC-D0029','SSC-D0030','SSC-D0031','SSC-D0032',
  'SSC-D0042','SSC-D0043','SSC-D0044','SSC-D0045','SSC-D0046','SSC-D0047','SSC-D0048','SSC-D0075','SSC-D0076','SSC-D0077','SSC-D0078','SSC-D0079','SSC-D0080','SSC-D0081','SSC-D0082','SSC-D0083','SSC-D0084'
]);

if (process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Refusing emulator dry run');
admin.initializeApp({ projectId: PROJECT_ID });
const db = getFirestore();

function malaysiaTimestamp(date, time) {
  if (!time) return null;
  const [hour, minute] = time.split(':').map(Number);
  return new Date(Date.UTC(date.year, date.month - 1, date.day, hour - 8, minute, 0, 0));
}

(async () => {
  const snapshot = await db.collection('doors').get();
  const hyperDoors = [];
  const mallLevelDoors = [];
  const mallEscalatorLiftDoors = [];
  const plans = [];
  const unmatchedLocations = [];
  const missingUserInfo = [];

  for (const doc of snapshot.docs) {
    const data = doc.data();
    const qrId = typeof data.qr_id === 'string' ? data.qr_id : doc.id;
    const location = typeof data.location === 'string' ? data.location.trim() : '';
    const door = { documentId: doc.id, qrId, doorId: data.door_id ?? '', location, zone: data.zone ?? '', status: data.status ?? '', active: data.active ?? null, locationType: data.location_type ?? null };

    if (hyperQrIds.has(qrId)) hyperDoors.push(door);
    else mallLevelDoors.push(door);

    if (!hyperQrIds.has(qrId)) {
      if (/ESCALATOR/i.test(location) || /(?:^|\W)(?:LIFT|PL\d|SL\d)/i.test(location)) mallEscalatorLiftDoors.push(door);
    }
  }

  const level12Doors = mallLevelDoors.filter(r => /^L[12]\b/i.test(r.location));
  const escalatorLiftKey = new Set(mallEscalatorLiftDoors.map(r => r.documentId));

  for (const date of [{year: 2026, month: 12, day: 6}, {year: 2026, month: 12, day: 7}]) {
    for (const door of hyperDoors) {
      plans.push({ date, door, status: 'opened', userName: 'Phugeli Sherpa', badge: 'SM0123', time: null, timestamp: null, source: 'hyper_missing_time' });
      plans.push({ date, door, status: 'closed', userName: 'Yogi', badge: 'MF3868', time: null, timestamp: null, source: 'hyper_missing_time' });
    }

    for (const door of level12Doors) {
      if (escalatorLiftKey.has(door.documentId)) continue;
      plans.push({ date, door, status: 'opened', userName: 'Shrestha Utsab', badge: 'SPI0011', time: null, timestamp: null, source: 'mall_level12' });
      plans.push({ date, door, status: 'closed', userName: 'Shrestha Utsab', badge: 'SPI0011', time: null, timestamp: null, source: 'mall_level12' });
    }

    for (const door of mallEscalatorLiftDoors) {
      plans.push({ date, door, status: 'opened', userName: 'Krishna', badge: 'SAC0212', time: null, timestamp: null, source: 'mall_escalator_lift' });

      const loc = door.location.toUpperCase();
      let closing = null;
      if (/PL(?:1|1,2|1\&PL2|1&PL2)/i.test(loc)) closing = { userName: 'Haikal', badge: 'H17832', time: '02:00' };
      else if (/PL3|PL3&PL4|PL3,4/i.test(loc)) closing = { userName: 'Krishna', badge: 'SAC0212', time: null };
      else if (/PL5|PL5&PL6|PL5,6/i.test(loc)) closing = { userName: 'Krishna', badge: 'SAC0212', time: null };
      else if (/PL7|PL7&PL8|PL7,8/i.test(loc)) closing = { userName: 'Krishna', badge: 'SAC0212', time: null };
      else if (/PL9|PL9,10,11/i.test(loc)) closing = { userName: 'Krishna', badge: 'SAC0212', time: null };
      else if (/\bSL1\b/i.test(loc) || /LIFT SL1/i.test(loc)) closing = { userName: 'Krishna', badge: 'SAC0212', time: null };
      else if (/SL2|SL2,3/i.test(loc)) closing = { userName: 'Krishna', badge: 'SAC0212', time: null };
      else if (/SL4|SL4,5/i.test(loc)) closing = { userName: 'Krishna', badge: 'SAC0212', time: null };
      else if (/SL6|SL6,7/i.test(loc)) closing = { userName: 'Haikal', badge: 'H17832', time: '00:01' };

      if (closing) {
        plans.push({ date, door, status: 'closed', userName: closing.userName, badge: closing.badge, time: closing.time, timestamp: malaysiaTimestamp(date, closing.time), source: 'mall_escalator_lift_closing' });
      } else {
        unmatchedLocations.push({ documentId: door.documentId, qrId: door.qrId, location: door.location, reason: 'Escalator/Lift door has no closing assignment' });
      }

      if (/SL6|SL6,7/i.test(loc)) {
        plans[plans.length - (closing ? 2 : 1)].time = '07:00';
        plans[plans.length - (closing ? 2 : 1)].timestamp = malaysiaTimestamp(date, '07:00');
      }
    }
  }

  for (const plan of plans) {
    if (!plan.userName || !plan.badge) missingUserInfo.push(plan);
  }

  let existingHistoricalCount = 0;
  for (const plan of plans) {
    const dateText = `2026-12-${String(plan.date.day).padStart(2, '0')}`;
    const deterministicId = `historical_${dateText}_${plan.door.documentId}_${plan.status}_${plan.time ?? 'blank'}_${plan.userName.replace(/[^A-Za-z0-9]/g, '_')}`;
    const existing = await db.collection('door_history').doc(deterministicId).get();
    if (existing.exists) existingHistoricalCount++;
  }

  const openingCount = plans.filter(p => p.status === 'opened').length;
  const closingCount = plans.filter(p => p.status === 'closed').length;
  const report = {
    projectId: PROJECT_ID,
    mode: 'read-only-dry-run',
    generatedAt: new Date().toISOString(),
    dates: ['2026-12-06', '2026-12-07'],
    totals: {
      mallDoorsAffected: new Set(plans.filter(p => !hyperQrIds.has(p.door.qrId)).map(p => p.door.documentId)).size,
      hyperDoorsAffected: new Set(plans.filter(p => hyperQrIds.has(p.door.qrId)).map(p => p.door.documentId)).size,
      openingRecords: openingCount,
      closingRecords: closingCount,
      plans: plans.length,
      existingDeterministicRecords: existingHistoricalCount,
    },
    scopes: {
      hyperDoors: hyperDoors.length,
      mallLevel12Doors: level12Doors.length,
      mallEscalatorLiftDoors: mallEscalatorLiftDoors.length,
      exclusions: ['No duplicate generation', 'No door/status updates', 'No QR changes'],
    },
    unmatchedLocations,
    missingUserInfo,
    blankTimePolicy: 'timestamp is null for blank-time records; historical_date and historical_time are used for Excel and UI',
  };

  fs.writeFileSync(REPORT_PATH, JSON.stringify(report, null, 2));
  console.log(JSON.stringify(report, null, 2));
})().catch(error => {
  console.error(error);
  process.exit(1);
});
