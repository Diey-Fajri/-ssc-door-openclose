const { readFileSync } = require('node:fs');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');

const {
  doc,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
  deleteDoc,
  collection,
  runTransaction,
  serverTimestamp,
} = require('firebase/firestore');

let testEnv;
const rules = readFileSync('firestore.rules.proposed', 'utf8');

before(async function () {
  testEnv = await initializeTestEnvironment({
    projectId: 'ssc-door-openclose-admin-test',
    firestore: { rules },
  });
});

after(async function () {
  if (testEnv) await testEnv.cleanup();
});

beforeEach(async function () {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'users/1g9B2LlXKuWwrvQggXg8IBW6qCD3'), {
      name: 'Admin One', badge: 'A001', role: 'admin', active: true,
    });
    await setDoc(doc(db, 'users/user1'), {
      name: 'User One', badge: 'U001', role: 'staff', active: true,
    });
    await setDoc(doc(db, 'users/inactive1'), {
      name: 'Inactive User', badge: 'I001', role: 'staff', active: false,
    });
    await setDoc(doc(db, 'doors/SSC-D0001'), {
      qr_id: 'SSC-D0001', door_id: 'D0001', location: 'Lobby',
      zone: 'ZONE A', location_type: 'mall', level: 'GROUND',
      door_group: 'MALL GROUP', status: 'closed', active: true,
      imported_at: new Date(), last_history_id: 'legacy',
    });
  });
});

describe('Admin UID authorization', function () {
  it('Ordinary user cannot create a door', async function () {
    const db = testEnv.authenticatedContext('user1').firestore();
    await assertFails(setDoc(doc(db, 'doors/SSC-D9999'), {
      qr_id: 'SSC-D9999', door_id: '9999', location: 'Test', zone: 'ZONE A',
      location_type: 'hyper', level: 'BASEMENT 2', door_group: 'TEST',
      status: 'closed', active: true, imported_at: serverTimestamp(),
      last_admin_audit_id: 'audit1',
    }));
  });

  it('Ordinary user cannot edit door metadata', async function () {
    const db = testEnv.authenticatedContext('user1').firestore();
    await assertFails(updateDoc(doc(db, 'doors/SSC-D0001'), {
      location: 'Changed', last_admin_audit_id: 'audit1',
    }));
  });

  it('Inactive admin UID is denied', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'users/1g9B2LlXKuWwrvQggXg8IBW6qCD3'), {
        name: 'Admin One', badge: 'A001', role: 'admin', active: false,
      });
    });
    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertFails(setDoc(doc(db, 'doors/SSC-D9999'), {
      qr_id: 'SSC-D9999', door_id: '9999', location: 'Test', zone: 'ZONE A',
      location_type: 'hyper', level: 'BASEMENT 2', door_group: 'TEST',
      status: 'closed', active: true, imported_at: serverTimestamp(),
      last_admin_audit_id: 'audit1',
    }));
  });

  it('Ordinary user cannot create or modify admin audit', async function () {
    const db = testEnv.authenticatedContext('user1').firestore();
    await assertFails(setDoc(doc(db, 'door_admin_audit/a1'), {
      admin_uid: 'user1', timestamp: serverTimestamp(), action: 'update_door',
      door_id: 'SSC-D0001', qr_id: 'SSC-D0001', changed_fields: {},
    }));
    await assertFails(updateDoc(doc(db, 'door_admin_audit/a1'), { action: 'fake' }));
  });
});

describe('Admin door mutations', function () {
  it('Ordinary user cannot change active status through metadata edit', async function () {
    const db = testEnv.authenticatedContext('user1').firestore();
    await assertFails(updateDoc(doc(db, 'doors/SSC-D0001'), {
      active: false,
      last_admin_audit_id: 'ordinary',
    }));
  });

  it('Admin cannot change status outside atomic status transaction', async function () {
    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertFails(updateDoc(doc(db, 'doors/SSC-D0001'), {
      status: 'opened', last_admin_audit_id: 'admin1',
    }));
  });

  it('Admin door edit preserves status and history link', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'door_qr_index/SSC-D0001'), {
        door_id: 'SSC-D0001', qr_id: 'SSC-D0001', active: true,
      });
    });

    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertSucceeds(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-D0001');
      const auditRef = doc(collection(db, 'door_admin_audit'));
      tx.update(doorRef, {
        door_id: 'D0001', location: 'Lobby Updated', zone: 'ZONE A',
        location_type: 'mall', level: 'GROUND', door_group: 'MALL GROUP',
        qr_id: 'SSC-D0001', active: true,
        last_admin_audit_id: auditRef.id,
      });
      tx.set(auditRef, {
        admin_uid: '1g9B2LlXKuWwrvQggXg8IBW6qCD3', timestamp: serverTimestamp(),
        action: 'update_door', door_id: 'SSC-D0001', qr_id: 'SSC-D0001',
        changed_fields: { location: { before: 'Lobby', after: 'Lobby Updated' } },
      });
    }));
  });

  it('Ordinary users can still perform valid open and close transactions', async function () {
    const db = testEnv.authenticatedContext('user1').firestore();
    await assertSucceeds(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-D0001');
      const historyRef = doc(collection(db, 'door_history'));
      tx.update(doorRef, {
        status: 'opened', last_history_id: historyRef.id,
      });
      tx.set(historyRef, {
        door_id: 'D0001', qr_id: 'SSC-D0001', user_uid: 'user1',
        user_name: 'User One', user_badge: 'U001',
        previous_status: 'closed', new_status: 'opened',
        timestamp: serverTimestamp(),
      });
    }));
  });

  it('Door history remains immutable', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'door_history/h1'), {
        door_id: 'D0001', qr_id: 'SSC-D0001', user_uid: 'user1',
        user_name: 'User One', user_badge: 'U001',
        previous_status: 'closed', new_status: 'opened', timestamp: new Date(),
      });
    });
    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertFails(updateDoc(doc(db, 'door_history/h1'), { new_status: 'closed' }));
    await assertFails(deleteDoc(doc(db, 'door_history/h1')));
  });

  it('Admin audit is read-only after creation', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'door_admin_audit/a1'), {
        admin_uid: '1g9B2LlXKuWwrvQggXg8IBW6qCD3', timestamp: new Date(),
        action: 'update_door', door_id: 'SSC-D0001', qr_id: 'SSC-D0001',
        changed_fields: {},
      });
    });
    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertSucceeds(getDoc(doc(db, 'door_admin_audit/a1')));
    await assertFails(updateDoc(doc(db, 'door_admin_audit/a1'), { action: 'fake' }));
    await assertFails(deleteDoc(doc(db, 'door_admin_audit/a1')));
  });
});
