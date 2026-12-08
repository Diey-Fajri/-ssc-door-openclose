const fs = require('node:fs');
const admin = require('firebase-admin');
const { getFirestore } = require('firebase-admin/firestore');

const PROJECT_ID = 'ssc-door-openclose';
const OUTPUT = 'historical_events_20261206_07_assignment.json';
const hyperQrIds = new Set([
  'SSC-D0022','SSC-D0023','SSC-D0024','SSC-D0025','SSC-D0026','SSC-D0027','SSC-D0028','SSC-D0029','SSC-D0030','SSC-D0031','SSC-D0032',
  'SSC-D0042','SSC-D0043','SSC-D0044','SSC-D0045','SSC-D0046','SSC-D0047','SSC-D0048','SSC-D0075','SSC-D0076','SSC-D0077','SSC-D0078','SSC-D0079','SSC-D0080','SSC-D0081','SSC-D0082','SSC-D0083','SSC-D0084'
]);

if (process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Refusing emulator export');
admin.initializeApp({ projectId: PROJECT_ID });
const db = getFirestore();

function inferredLevel(location, level) {
  if (typeof level === 'string' && level.trim()) return level.trim();
  const match = location.match(/^(B[12]|L[1-7])\b/i);
  return match ? match[1].toUpperCase() : '';
}

function liftKind(location) {
  const loc = location.toUpperCase().replace(/&/g, ',');
  if (/PL1.*PL2|PL1,2|PL1,PL2/.test(loc)) return 'PL1,2';
  if (/PL3.*PL4|PL3,4/.test(loc)) return 'PL3,4';
  if (/PL5.*PL6|PL5,6/.test(loc)) return 'PL5,6';
  if (/PL7.*PL8|PL7,8/.test(loc)) return 'PL7,8';
  if (/PL9.*PL1.*PL11|PL9,10,11/.test(loc)) return 'PL9,10,11';
  if (/\bSL1\b|SL1\b/.test(loc)) return 'SL1';
  if (/SL2.*SL3|SL2,3/.test(loc)) return 'SL2,3';
  if (/SL4.*SL5|SL4,5/.test(loc)) return 'SL4,5';
  if (/SL6.*SL7|SL6,7/.test(loc)) return 'SL6,7';
  return null;
}

(async () => {
  const snapshot = await db.collection('doors').get();
  const rows = [];

  for (const doc of snapshot.docs) {
    const data = doc.data();
    const qrId = typeof data.qr_id === 'string' ? data.qr_id : doc.id;
    const location = typeof data.location === 'string' ? data.location.trim() : '';
    const level = inferredLevel(location, data.level);
    const mall = !hyperQrIds.has(qrId);
    const escalator = /ESCALATOR/i.test(location);
    const lift = /(?:^|\W)(?:LIFT|PL\d|SL\d)/i.test(location);

    for (const date of ['06/12/2026', '07/12/2026']) {
      if (hyperQrIds.has(qrId)) {
        rows.push({date, group:'HYPER', level, location, doorId:data.door_id ?? '', qrId, eventType:'OPENING', staffName:'Phugeli Sherpa', badge:'SM0123', time:''});
        rows.push({date, group:'HYPER', level, location, doorId:data.door_id ?? '', qrId, eventType:'CLOSING', staffName:'Yogi', badge:'MF3868', time:''});
        continue;
      }

      if (escalator) {
        rows.push({date, group:'MALL', level, location, doorId:data.door_id ?? '', qrId, eventType:'OPENING', staffName:'Krishna', badge:'SAC0212', time:''});
        continue;
      }

      if (lift) {
        const kind = liftKind(location);
        if (/SL6.*SL7|SL6,7/.test(location.toUpperCase())) {
          rows.push({date, group:'MALL', level, location, doorId:data.door_id ?? '', qrId, eventType:'OPENING', staffName:'Haikal', badge:'H17832', time:'07:00'});
          rows.push({date, group:'MALL', level, location, doorId:data.door_id ?? '', qrId, eventType:'CLOSING', staffName:'Haikal', badge:'H17832', time:'00:01'});
        } else {
          rows.push({date, group:'MALL', level, location, doorId:data.door_id ?? '', qrId, eventType:'OPENING', staffName:'Krishna', badge:'SAC0212', time:''});
          if (kind === 'PL1,2') {
            rows.push({date, group:'MALL', level, location, doorId:data.door_id ?? '', qrId, eventType:'CLOSING', staffName:'Haikal', badge:'H17832', time:'02:00'});
          } else if (kind) {
            rows.push({date, group:'MALL', level, location, doorId:data.door_id ?? '', qrId, eventType:'CLOSING', staffName:'Krishna', badge:'SAC0212', time:''});
          }
        }
        continue;
      }

      if (/^L[12]\b/i.test(location)) {
        rows.push({date, group:'MALL', level, location, doorId:data.door_id ?? '', qrId, eventType:'OPENING', staffName:'Shrestha Utsab', badge:'SPI0011', time:''});
        rows.push({date, group:'MALL', level, location, doorId:data.door_id ?? '', qrId, eventType:'CLOSING', staffName:'Shrestha Utsab', badge:'SPI0011', time:''});
      }
    }
  }

  const levelOrder = (level) => {
    const match = level.match(/^(B[12]|L([1-7]))$/i);
    if (!match) return 999;
    if (match[1].toUpperCase().startsWith('B')) return match[1].toUpperCase() === 'B1' ? 1 : 2;
    return 100 + Number(match[2]);
  };
  const groupOrder = {MALL:0,HYPER:1};
  const dateOrder = {'06/12/2026':0,'07/12/2026':1};
  const timeOrder = (time) => time ? Number(time.split(':')[0]) * 60 + Number(time.split(':')[1]) : 1440;
  rows.sort((a,b) => dateOrder[a.date]-dateOrder[b.date] || groupOrder[a.group]-groupOrder[b.group] || levelOrder(a.level)-levelOrder(b.level) || timeOrder(a.time)-timeOrder(b.time) || a.location.localeCompare(b.location));

  fs.writeFileSync(OUTPUT, JSON.stringify({generatedAt:new Date().toISOString(), projectId:PROJECT_ID, totals:{opening:rows.filter(r=>r.eventType==='OPENING').length, closing:rows.filter(r=>r.eventType==='CLOSING').length, mall:rows.filter(r=>r.group==='MALL').length, hyper:rows.filter(r=>r.group==='HYPER').length, date06:rows.filter(r=>r.date==='06/12/2026').length, date07:rows.filter(r=>r.date==='07/12/2026').length}, rows}, null, 2));
  console.log(JSON.stringify({totals:rows.length, ...JSON.parse(fs.readFileSync(OUTPUT,'utf8')).totals, output:OUTPUT}, null, 2));
})().catch(error => { console.error(error); process.exit(1); });
