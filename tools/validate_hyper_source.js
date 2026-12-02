const fs = require('node:fs');

const source = JSON.parse(fs.readFileSync('tools/hyper_doors.json', 'utf8'));
const counts = {};
for (const row of source) counts[row.level] = (counts[row.level] || 0) + 1;

const qrCounts = new Map();
const doorCounts = new Map();
for (const row of source) {
  qrCounts.set(row.qr_id, (qrCounts.get(row.qr_id) || 0) + 1);
  doorCounts.set(row.door_id, (doorCounts.get(row.door_id) || 0) + 1);
}

const duplicateQrIds = [...qrCounts].filter(([, count]) => count > 1);
const duplicateDoorIds = [...doorCounts].filter(([, count]) => count > 1);
const invalidTypes = source.filter(row =>
  typeof row.door_id !== 'string' ||
  typeof row.location !== 'string' ||
  typeof row.zone !== 'string' ||
  typeof row.qr_id !== 'string' ||
  row.location_type !== 'hyper'
);

console.log(JSON.stringify({
  sourceRows: source.length,
  uniqueQrIds: [...qrCounts.keys()].length,
  levelCounts: counts,
  duplicateQrIds,
  duplicateDoorIds,
  invalidTypes: invalidTypes.length,
  valid: source.length === 28
      && [...qrCounts.keys()].length === 28
      && counts['BASEMENT 2'] === 11
      && counts['BASEMENT 1'] === 7
      && counts['SPACE LV3'] === 10
      && duplicateQrIds.length === 0
      && invalidTypes.length === 0,
}, null, 2));
