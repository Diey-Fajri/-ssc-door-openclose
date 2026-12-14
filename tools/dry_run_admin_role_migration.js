const { initializeApp, applicationDefault, getApps } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');

if (getApps().length === 0) initializeApp({ credential: applicationDefault() });

async function main() {
  console.log('Dry-run only: no Firestore writes will be performed.');
  const db = getFirestore();
  const snapshot = await db.collection('users').get();
  const affected = [];
  snapshot.forEach((doc) => {
    const data = doc.data();
    const rawRole = typeof data.role === 'string' ? data.role.trim().toLowerCase() : '';
    if (rawRole !== 'admin' && rawRole !== 'pc_admin') {
      affected.push({
        uid: doc.id,
        currentRole: typeof data.role === 'string' ? data.role : null,
        active: data.active === true,
        migratedRole: rawRole === 'staff' || rawRole === 'leader' ? 'admin' : 'REVIEW_REQUIRED',
      });
    }
  });
  console.log(JSON.stringify({generatedAt: new Date().toISOString(), totalProfiles: snapshot.size, affectedCount: affected.length, affected}, null, 2));
}

main().catch((error) => { console.error(error); process.exitCode = 1; });
