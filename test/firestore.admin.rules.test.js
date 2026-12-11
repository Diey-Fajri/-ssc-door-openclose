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
  deleteField,
} = require('firebase/firestore');

let testEnv;
const rules = readFileSync('firestore.rules', 'utf8');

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
    await assertFails(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-D0001');
      const auditRef = doc(collection(db, 'door_admin_audit'));
      tx.update(doorRef, {
        status: 'opened', last_admin_audit_id: auditRef.id,
      });
      tx.set(auditRef, {
        admin_uid: '1g9B2LlXKuWwrvQggXg8IBW6qCD3', timestamp: serverTimestamp(),
        action: 'update_door', door_id: 'SSC-D0001', qr_id: 'SSC-D0001',
        changed_fields: { status: { before: 'closed', after: 'opened' } },
      });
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

  it('Admin unchanged QR ID edit updates index, door and audit together', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'door_qr_index/SSC-D0001'), {
        door_id: 'SSC-D0001', qr_id: 'SSC-D0001', active: true,
      });
    });

    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertSucceeds(runTransaction(db, async (tx) => {
      const indexRef = doc(db, 'door_qr_index/SSC-D0001');
      const doorRef = doc(db, 'doors/SSC-D0001');
      const auditRef = doc(collection(db, 'door_admin_audit'));

      tx.set(indexRef, {
        door_id: 'SSC-D0001', qr_id: 'SSC-D0001', active: true,
      });
      tx.update(doorRef, {
        qr_id: 'SSC-D0001', door_id: 'D0001', location: 'Lobby Updated',
        zone: 'ZONE A', location_type: 'mall', level: 'GROUND',
        door_group: 'MALL GROUP', active: true,
        last_admin_audit_id: auditRef.id,
      });
      tx.set(auditRef, {
        admin_uid: '1g9B2LlXKuWwrvQggXg8IBW6qCD3', timestamp: serverTimestamp(),
        action: 'update_door', door_id: 'SSC-D0001', qr_id: 'SSC-D0001',
        changed_fields: { location: { before: 'Lobby', after: 'Lobby Updated' } },
      });
    }));
  });

  it('Admin changed QR ID deletes old index, creates new index, and updates door and audit', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'door_qr_index/SSC-D0001'), {
        door_id: 'SSC-D0001', qr_id: 'SSC-D0001', active: true,
      });
    });

    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertSucceeds(runTransaction(db, async (tx) => {
      const oldIndexRef = doc(db, 'door_qr_index/SSC-D0001');
      const newIndexRef = doc(db, 'door_qr_index/SSC-D0099');
      const doorRef = doc(db, 'doors/SSC-D0001');
      const auditRef = doc(collection(db, 'door_admin_audit'));

      tx.delete(oldIndexRef);
      tx.set(newIndexRef, {
        door_id: 'SSC-D0001', qr_id: 'SSC-D0099', active: true,
      });
      tx.update(doorRef, {
        qr_id: 'SSC-D0099', door_id: 'D0001', location: 'Lobby Updated',
        zone: 'ZONE A', location_type: 'mall', level: 'GROUND',
        door_group: 'MALL GROUP', active: true,
        last_admin_audit_id: auditRef.id,
      });
      tx.set(auditRef, {
        admin_uid: '1g9B2LlXKuWwrvQggXg8IBW6qCD3', timestamp: serverTimestamp(),
        action: 'update_door', door_id: 'SSC-D0001', qr_id: 'SSC-D0099',
        changed_fields: { qr_id: { before: 'SSC-D0001', after: 'SSC-D0099' } },
      });
    }));
  });

  it('Admin location edit succeeds on legacy door missing both fields', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'doors/SSC-LEGACY-BOTH'), {
        qr_id: 'SSC-LEGACY-BOTH', door_id: 'LB1', location: 'Legacy Both',
        zone: 'ZONE A', location_type: 'mall', level: 'GROUND',
        door_group: 'MALL', status: 'closed', active: true,
      });
      await setDoc(doc(context.firestore(), 'door_qr_index/SSC-LEGACY-BOTH'), {
        door_id: 'SSC-LEGACY-BOTH', qr_id: 'SSC-LEGACY-BOTH', active: true,
      });
    });

    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertSucceeds(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-LEGACY-BOTH');
      const auditRef = doc(collection(db, 'door_admin_audit'));
      tx.update(doorRef, {
        qr_id: 'SSC-LEGACY-BOTH', door_id: 'LB1', location: 'Legacy Both Updated',
        zone: 'ZONE A', location_type: 'mall', level: 'GROUND', door_group: 'MALL',
        active: true, last_admin_audit_id: auditRef.id,
      });
      tx.set(auditRef, {
        admin_uid: '1g9B2LlXKuWwrvQggXg8IBW6qCD3', timestamp: serverTimestamp(),
        action: 'update_door', door_id: 'SSC-LEGACY-BOTH', qr_id: 'SSC-LEGACY-BOTH',
        changed_fields: { location: { before: 'Legacy Both', after: 'Legacy Both Updated' } },
      });
    }));
  });

  it('Admin location edit succeeds on legacy door missing only last_history_id', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'doors/SSC-LEGACY-HISTORY'), {
        qr_id: 'SSC-LEGACY-HISTORY', door_id: 'LH1', location: 'Legacy History',
        zone: 'ZONE A', location_type: 'mall', level: 'GROUND',
        door_group: 'MALL', status: 'closed', active: true,
        imported_at: new Date(),
      });
    });

    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertSucceeds(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-LEGACY-HISTORY');
      const auditRef = doc(collection(db, 'door_admin_audit'));
      tx.update(doorRef, {
        qr_id: 'SSC-LEGACY-HISTORY', door_id: 'LH1', location: 'Legacy History Updated',
        zone: 'ZONE A', location_type: 'mall', level: 'GROUND', door_group: 'MALL',
        active: true, last_admin_audit_id: auditRef.id,
      });
      tx.set(auditRef, {
        admin_uid: '1g9B2LlXKuWwrvQggXg8IBW6qCD3', timestamp: serverTimestamp(),
        action: 'update_door', door_id: 'SSC-LEGACY-HISTORY', qr_id: 'SSC-LEGACY-HISTORY',
        changed_fields: { location: { before: 'Legacy History', after: 'Legacy History Updated' } },
      });
    }));
  });

  it('Admin location edit succeeds on legacy door missing only imported_at', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'doors/SSC-LEGACY-IMPORT'), {
        qr_id: 'SSC-LEGACY-IMPORT', door_id: 'LI1', location: 'Legacy Import',
        zone: 'ZONE A', location_type: 'mall', level: 'GROUND',
        door_group: 'MALL', status: 'closed', active: true,
        last_history_id: 'legacy-history',
      });
    });

    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertSucceeds(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-LEGACY-IMPORT');
      const auditRef = doc(collection(db, 'door_admin_audit'));
      tx.update(doorRef, {
        qr_id: 'SSC-LEGACY-IMPORT', door_id: 'LI1', location: 'Legacy Import Updated',
        zone: 'ZONE A', location_type: 'mall', level: 'GROUND', door_group: 'MALL',
        active: true, last_admin_audit_id: auditRef.id,
      });
      tx.set(auditRef, {
        admin_uid: '1g9B2LlXKuWwrvQggXg8IBW6qCD3', timestamp: serverTimestamp(),
        action: 'update_door', door_id: 'SSC-LEGACY-IMPORT', qr_id: 'SSC-LEGACY-IMPORT',
        changed_fields: { location: { before: 'Legacy Import', after: 'Legacy Import Updated' } },
      });
    }));
  });

  it('Admin cannot add last_history_id during legacy metadata editing', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'doors/SSC-LEGACY-NO-HISTORY'), {
        qr_id: 'SSC-LEGACY-NO-HISTORY', door_id: 'LNH', location: 'No History',
        zone: 'ZONE A', location_type: 'mall', level: 'GROUND',
        door_group: 'MALL', status: 'closed', active: true, imported_at: new Date(),
      });
    });

    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertFails(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-LEGACY-NO-HISTORY');
      const auditRef = doc(collection(db, 'door_admin_audit'));
      tx.update(doorRef, {
        location: 'Changed', last_history_id: 'forbidden-history',
        last_admin_audit_id: auditRef.id,
      });
      tx.set(auditRef, {
        admin_uid: '1g9B2LlXKuWwrvQggXg8IBW6qCD3', timestamp: serverTimestamp(),
        action: 'update_door', door_id: 'SSC-LEGACY-NO-HISTORY', qr_id: 'SSC-LEGACY-NO-HISTORY',
        changed_fields: { last_history_id: 'forbidden-history' },
      });
    }));
  });

  it('Admin cannot modify imported_at during metadata editing', async function () {
    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertFails(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-D0001');
      const auditRef = doc(collection(db, 'door_admin_audit'));
      tx.update(doorRef, {
        imported_at: new Date('2030-01-01T00:00:00Z'),
        last_admin_audit_id: auditRef.id,
      });
      tx.set(auditRef, {
        admin_uid: '1g9B2LlXKuWwrvQggXg8IBW6qCD3', timestamp: serverTimestamp(),
        action: 'update_door', door_id: 'SSC-D0001', qr_id: 'SSC-D0001',
        changed_fields: { imported_at: 'forbidden-change' },
      });
    }));
  });

  it('Audit document remains mandatory for normal admin metadata edits', async function () {
    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertFails(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-D0001');
      tx.update(doorRef, {
        location: 'Changed without audit',
        last_admin_audit_id: 'missing-audit',
      });
    }));
  });

  it('Admin cannot remove last_history_id or imported_at', async function () {
    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertFails(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-D0001');
      const auditRef = doc(collection(db, 'door_admin_audit'));
      tx.update(doorRef, {
        last_history_id: deleteField(),
        imported_at: deleteField(),
        last_admin_audit_id: auditRef.id,
      });
      tx.set(auditRef, {
        admin_uid: '1g9B2LlXKuWwrvQggXg8IBW6qCD3', timestamp: serverTimestamp(),
        action: 'update_door', door_id: 'SSC-D0001', qr_id: 'SSC-D0001',
        changed_fields: { last_history_id: 'removed', imported_at: 'removed' },
      });
    }));
  });
});
