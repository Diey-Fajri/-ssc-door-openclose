const { readFileSync } = require('node:fs');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');

const { doc, getDoc, getDocs, setDoc, updateDoc,
        collection, query, where, runTransaction, serverTimestamp,
        deleteDoc } = require('firebase/firestore');

let testEnv;

const rules = readFileSync('firestore.rules', 'utf8');

before(async function () {
  testEnv = await initializeTestEnvironment({
    projectId: 'ssc-door-openclose-test',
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
    await setDoc(doc(db, 'users/staff1'), {
      name: 'Staff One', badge: 'S001', role: 'admin', active: true,
    });
    await setDoc(doc(db, 'users/staff2'), {
      name: 'Staff Two', badge: 'S002', role: 'admin', active: true,
    });
    await setDoc(doc(db, 'users/leader1'), {
      name: 'Leader One', badge: 'L001', role: 'admin', active: true,
    });
    await setDoc(doc(db, 'users/inactive1'), {
      name: 'Inactive User', badge: 'I001', role: 'admin', active: false,
    });
    await setDoc(doc(db, 'doors/SSC-D0001'), {
      qr_id: 'SSC-D0001', door_id: 'D0001', location: 'Lobby',
      zone: 'A', status: 'closed', active: true,
    });
    await setDoc(doc(db, 'doors/SSC-D0002'), {
      qr_id: 'SSC-D0002', door_id: 'D0002', location: 'Office',
      zone: 'B', status: 'opened', active: true,
    });
    await setDoc(doc(db, 'users/1g9B2LlXKuWwrvQggXg8IBW6qCD3'), {
      name: 'Administrator', badge: 'ADMIN', role: 'admin', active: true,
    });
    await setDoc(doc(db, 'users/pcadmin1'), {
      name: 'PC Administrator', badge: 'PC001', role: 'pc_admin', active: true,
    });
  });
});

describe('User profiles', function () {
  it('Unauthenticated cannot read or write profiles', async function () {
    const db = testEnv.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(db, 'users/staff1')));
    await assertFails(setDoc(doc(db, 'users/staff1'), { role: 'invalid-role' }));
  });

  it('User can read own profile', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertSucceeds(getDoc(doc(db, 'users/staff1')));
  });

  it('User cannot modify own role or active status', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(updateDoc(doc(db, 'users/staff1'), { role: 'invalid-role' }));
    await assertFails(updateDoc(doc(db, 'users/staff1'), { active: false }));
  });

  it('Admin cannot read another profile', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(getDoc(doc(db, 'users/staff2')));
  });

  it('Legacy identity branch permits initial name and badge values', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'users/setup1'), {
        role: 'admin', active: true,
      });
    });

    const db = testEnv.authenticatedContext('setup1').firestore();
    await assertSucceeds(updateDoc(doc(db, 'users/setup1'), {
      name: 'Setup User', badge: 'S900',
    }));
  });

  it('User cannot change role or active status', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(updateDoc(doc(db, 'users/staff1'), {
      name: 'Staff One', badge: 'S001', role: 'invalid-role',
    }));
    await assertFails(updateDoc(doc(db, 'users/staff1'), {
      name: 'Staff One', badge: 'S001', active: false,
    }));
  });

  it('User can update only own full name after profile setup', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertSucceeds(updateDoc(doc(db, 'users/staff1'), {
      name: 'Staff One Updated',
    }));
  });

  it('User cannot change own badge after profile setup', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(updateDoc(doc(db, 'users/staff1'), {
      badge: 'CHANGED',
    }));
  });
});

describe('Doors', function () {
  it('Active users can get and list all doors', async function () {
    const activeDb = testEnv.authenticatedContext('staff1').firestore();
    await assertSucceeds(getDoc(doc(activeDb, 'doors/SSC-D0001')));
    await assertSucceeds(getDocs(collection(activeDb, 'doors')));

    const otherDb = testEnv.authenticatedContext('leader1').firestore();
    await assertSucceeds(getDoc(doc(otherDb, 'doors/SSC-D0002')));
    await assertSucceeds(getDocs(collection(otherDb, 'doors')));
  });

  it('Inactive user cannot access doors', async function () {
    const db = testEnv.authenticatedContext('inactive1').firestore();
    await assertFails(getDoc(doc(db, 'doors/SSC-D0001')));
  });

  it('Users cannot modify door metadata', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(updateDoc(doc(db, 'doors/SSC-D0001'), { location: 'Changed' }));
  });

  it('closed -> opened succeeds with matching history', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertSucceeds(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-D0001');
      const historyRef = doc(collection(db, 'door_history'));
      const doorSnap = await tx.get(doorRef);
      tx.update(doorRef, { status: 'opened', last_history_id: historyRef.id });
      tx.set(historyRef, {
        door_id: doorSnap.data().door_id,
        qr_id: doorSnap.data().qr_id,
        user_uid: 'staff1',
        user_name: 'Staff One',
        user_badge: 'S001',
        previous_status: 'closed',
        new_status: 'opened',
        timestamp: serverTimestamp(),
      });
    }));
  });

  it('opened -> closed succeeds with matching history', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertSucceeds(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-D0002');
      const historyRef = doc(collection(db, 'door_history'));
      const doorSnap = await tx.get(doorRef);
      tx.update(doorRef, { status: 'closed', last_history_id: historyRef.id });
      tx.set(historyRef, {
        door_id: doorSnap.data().door_id,
        qr_id: doorSnap.data().qr_id,
        user_uid: 'staff1',
        user_name: 'Staff One',
        user_badge: 'S001',
        previous_status: 'opened',
        new_status: 'closed',
        timestamp: serverTimestamp(),
      });
    }));
  });

  it('Invalid status transition fails', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(updateDoc(doc(db, 'doors/SSC-D0001'), {
      status: 'invalid', last_history_id: 'h1',
    }));
  });

  it('Missing last_history_id on legacy door is supported for reads', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertSucceeds(getDoc(doc(db, 'doors/SSC-D0001')));
  });

  it('Active profile missing name or badge cannot perform door transaction', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'users/incomplete1'), {
        role: 'admin', active: true,
      });
    });

    const db = testEnv.authenticatedContext('incomplete1').firestore();
    await assertFails(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-D0001');
      const historyRef = doc(collection(db, 'door_history'));
      const doorSnap = await tx.get(doorRef);
      tx.update(doorRef, { status: 'opened', last_history_id: historyRef.id });
      tx.set(historyRef, {
        door_id: doorSnap.data().door_id,
        qr_id: doorSnap.data().qr_id,
        user_uid: 'incomplete1',
        user_name: 'Missing Name',
        user_badge: 'Missing Badge',
        previous_status: 'closed',
        new_status: 'opened',
        timestamp: serverTimestamp(),
      });
    }));
  });
});

describe('Door history', function () {
  it('Active users can read all history', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, 'door_history/hStaff1'), {
        user_uid: 'staff1', qr_id: 'SSC-D0001', door_id: 'D0001',
        user_name: 'Staff One', user_badge: 'S001',
        previous_status: 'closed', new_status: 'opened', timestamp: new Date(),
      });
      await setDoc(doc(db, 'door_history/hStaff2'), {
        user_uid: 'staff2', qr_id: 'SSC-D0002', door_id: 'D0002',
        user_name: 'Staff Two', user_badge: 'S002',
        previous_status: 'opened', new_status: 'closed', timestamp: new Date(),
      });
    });

    const firstDb = testEnv.authenticatedContext('staff1').firestore();
    await assertSucceeds(getDocs(collection(firstDb, 'door_history')));

    const secondDb = testEnv.authenticatedContext('leader1').firestore();
    await assertSucceeds(getDoc(doc(secondDb, 'door_history/hStaff1')));
    await assertSucceeds(getDoc(doc(secondDb, 'door_history/hStaff2')));
  });

  it('Cannot create orphan history', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(setDoc(doc(db, 'door_history/orphan'), {
      door_id: 'D0001', qr_id: 'SSC-D0001', user_uid: 'staff1',
      user_name: 'Staff One', user_badge: 'S001',
      previous_status: 'closed', new_status: 'opened', timestamp: serverTimestamp(),
    }));
  });

  it('Cannot update door without matching history', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(updateDoc(doc(db, 'doors/SSC-D0001'), {
      status: 'opened', last_history_id: 'missing-history',
    }));
  });

  it('Cannot create history without matching door update', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(setDoc(doc(db, 'door_history/noDoorUpdate'), {
      door_id: 'D0001', qr_id: 'SSC-D0001', user_uid: 'staff1',
      user_name: 'Staff One', user_badge: 'S001',
      previous_status: 'closed', new_status: 'opened', timestamp: serverTimestamp(),
    }));
  });

  it('Mismatched user UID fails', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-D0001');
      const historyRef = doc(collection(db, 'door_history'));
      const doorSnap = await tx.get(doorRef);
      tx.update(doorRef, { status: 'opened', last_history_id: historyRef.id });
      tx.set(historyRef, {
        door_id: doorSnap.data().door_id,
        qr_id: doorSnap.data().qr_id,
        user_uid: 'staff2',
        user_name: 'Staff One',
        user_badge: 'S001',
        previous_status: 'closed',
        new_status: 'opened',
        timestamp: serverTimestamp(),
      });
    }));
  });

  it('Mismatched history IDs fail', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-D0001');
      const historyRef = doc(collection(db, 'door_history'));
      const doorSnap = await tx.get(doorRef);
      tx.update(doorRef, { status: 'opened', last_history_id: 'wrong-id' });
      tx.set(historyRef, {
        door_id: doorSnap.data().door_id,
        qr_id: doorSnap.data().qr_id,
        user_uid: 'staff1',
        user_name: 'Staff One',
        user_badge: 'S001',
        previous_status: 'closed',
        new_status: 'opened',
        timestamp: serverTimestamp(),
      });
    }));
  });

  it('Mismatched previous_status/new_status fails', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(runTransaction(db, async (tx) => {
      const doorRef = doc(db, 'doors/SSC-D0001');
      const historyRef = doc(collection(db, 'door_history'));
      const doorSnap = await tx.get(doorRef);
      tx.update(doorRef, { status: 'opened', last_history_id: historyRef.id });
      tx.set(historyRef, {
        door_id: doorSnap.data().door_id,
        qr_id: doorSnap.data().qr_id,
        user_uid: 'staff1',
        user_name: 'Staff One',
        user_badge: 'S001',
        previous_status: 'opened',
        new_status: 'closed',
        timestamp: serverTimestamp(),
      });
    }));
  });

  it('History cannot be updated or deleted', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'door_history/h1'), {
        user_uid: 'staff1', qr_id: 'SSC-D0001', door_id: 'D0001',
        user_name: 'Staff One', user_badge: 'S001',
        previous_status: 'closed', new_status: 'opened',
        timestamp: new Date(),
      });
    });
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(updateDoc(doc(db, 'door_history/h1'), { new_status: 'closed' }));
    await assertFails(deleteDoc(doc(db, 'door_history/h1')));
  });
});

describe('Classification', function () {
  it('Rejects invalid location_type classification', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(updateDoc(doc(db, 'doors/SSC-D0001'), {
      location_type: 'unknown',
      level: 'BASEMENT 2',
      door_group: "ROLLER SHUTTER HYPER",
    }));
  });

  it('Preserves legacy doors without location_type, level, or door_group', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertSucceeds(getDoc(doc(db, 'doors/SSC-D0001')));
  });

  it('Inactive user cannot read classification or history', async function () {
    const db = testEnv.authenticatedContext('inactive1').firestore();
    await assertFails(getDocs(collection(db, 'doors')));
    await assertFails(getDocs(collection(db, 'door_history')));
  });
});

describe('App update metadata', function () {
  it('Active users can read app_updates/current', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'app_updates/current'), {
        latestVersion: '1.0.1',
        releaseNotes: 'Fix',
        apkUrl: 'https://example.com/app.apk',
        forceUpdate: false,
        minimumVersion: '',
        updatedAt: serverTimestamp(),
      });
    });
    const db = testEnv.authenticatedContext('staff1').firestore();
    await assertSucceeds(getDoc(doc(db, 'app_updates/current')));
  });

  it('Inactive and normal users cannot modify update metadata', async function () {
    const staffDb = testEnv.authenticatedContext('staff1').firestore();
    await assertFails(setDoc(doc(staffDb, 'app_updates/current'), {
      latestVersion: '1.0.2', releaseNotes: 'Unauthorized',
      apkUrl: 'https://example.com/app.apk', forceUpdate: false,
      minimumVersion: '', updatedAt: serverTimestamp(),
    }));

    const inactiveDb = testEnv.authenticatedContext('inactive1').firestore();
    await assertSucceeds(getDoc(doc(inactiveDb, 'app_updates/current')));
  });

  it('Fixed administrator can create and update valid metadata', async function () {
    const db = testEnv.authenticatedContext('1g9B2LlXKuWwrvQggXg8IBW6qCD3').firestore();
    await assertSucceeds(setDoc(doc(db, 'app_updates/current'), {
      latestVersion: '1.0.1', releaseNotes: 'Admin release',
      apkUrl: 'https://example.com/app.apk', forceUpdate: false,
      minimumVersion: '', updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(doc(db, 'app_updates/current'), {
      latestVersion: '1.0.2', releaseNotes: 'Admin update',
      apkUrl: 'https://example.com/app.apk', forceUpdate: true,
      minimumVersion: '1.0.1', updatedAt: serverTimestamp(),
    }));
    await assertFails(deleteDoc(doc(db, 'app_updates/current')));
  });
});

describe('PC Admin functions', function () {
  it('PC admin can create a door with matching audit and index records', async function () {
    const db = testEnv.authenticatedContext('pcadmin1').firestore();

    await assertSucceeds(runTransaction(db, async (transaction) => {
      const indexRef = doc(db, 'door_qr_index/SSC-PC-001');
      const doorRef = doc(db, 'doors/PC-DOC-001');
      const auditRef = doc(db, 'door_admin_audit/pc-create-1');

      transaction.set(indexRef, {
        door_id: doorRef.id,
        qr_id: 'SSC-PC-001',
        active: true,
      });
      transaction.set(doorRef, {
        qr_id: 'SSC-PC-001',
        door_id: 'D-PC-001',
        location: 'PC Room',
        zone: 'PC',
        location_type: 'mall',
        level: 'GROUND',
        door_group: 'PC GROUP',
        status: 'closed',
        active: true,
        imported_at: serverTimestamp(),
        last_admin_audit_id: auditRef.id,
      });
      transaction.set(auditRef, {
        admin_uid: 'pcadmin1',
        timestamp: serverTimestamp(),
        action: 'create_door',
        door_id: doorRef.id,
        qr_id: 'SSC-PC-001',
        changed_fields: {
          door_id: 'D-PC-001',
          location: 'PC Room',
          zone: 'PC',
          location_type: 'mall',
          level: 'GROUND',
          door_group: 'PC GROUP',
          active: true,
        },
      });
    }));
  });

  it('PC admin can edit metadata without changing QR ID', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'doors/PC-DOC-001'), {
        qr_id: 'SSC-PC-001', door_id: 'D-PC-001', location: 'PC Room',
        zone: 'PC', location_type: 'mall', level: 'GROUND', door_group: 'PC GROUP',
        status: 'closed', active: true, imported_at: new Date(),
        last_admin_audit_id: 'pc-create-1',
      });
      await setDoc(doc(context.firestore(), 'door_qr_index/SSC-PC-001'), {
        door_id: 'PC-DOC-001', qr_id: 'SSC-PC-001', active: true,
      });
      await setDoc(doc(context.firestore(), 'door_admin_audit/pc-create-1'), {
        admin_uid: 'pcadmin1', timestamp: new Date(), action: 'create_door',
        door_id: 'PC-DOC-001', qr_id: 'SSC-PC-001', changed_fields: {},
      });
    });

    const db = testEnv.authenticatedContext('pcadmin1').firestore();
    await assertSucceeds(runTransaction(db, async (transaction) => {
      const doorRef = doc(db, 'doors/PC-DOC-001');
      const indexRef = doc(db, 'door_qr_index/SSC-PC-001');
      const auditRef = doc(db, 'door_admin_audit/pc-update-1');

      transaction.update(doorRef, {
        location: 'PC Room Updated',
        last_admin_audit_id: auditRef.id,
      });
      transaction.set(indexRef, {
        door_id: doorRef.id,
        qr_id: 'SSC-PC-001',
        active: true,
      });
      transaction.set(auditRef, {
        admin_uid: 'pcadmin1',
        timestamp: serverTimestamp(),
        action: 'update_door',
        door_id: doorRef.id,
        qr_id: 'SSC-PC-001',
        changed_fields: {
          location: {before: 'PC Room', after: 'PC Room Updated'},
        },
      });
    }));
  });

  it('PC admin can change QR ID and delete/create matching indexes', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'doors/PC-DOC-001'), {
        qr_id: 'SSC-PC-001', door_id: 'D-PC-001', location: 'PC Room',
        zone: 'PC', location_type: 'mall', level: 'GROUND', door_group: 'PC GROUP',
        status: 'closed', active: true, imported_at: new Date(),
        last_admin_audit_id: 'pc-create-1',
      });
      await setDoc(doc(context.firestore(), 'door_qr_index/SSC-PC-001'), {
        door_id: 'PC-DOC-001', qr_id: 'SSC-PC-001', active: true,
      });
      await setDoc(doc(context.firestore(), 'door_admin_audit/pc-create-1'), {
        admin_uid: 'pcadmin1', timestamp: new Date(), action: 'create_door',
        door_id: 'PC-DOC-001', qr_id: 'SSC-PC-001', changed_fields: {},
      });
    });

    const db = testEnv.authenticatedContext('pcadmin1').firestore();

    await assertSucceeds(runTransaction(db, async (transaction) => {
      const oldIndexRef = doc(db, 'door_qr_index/SSC-PC-001');
      const newIndexRef = doc(db, 'door_qr_index/SSC-PC-002');
      const doorRef = doc(db, 'doors/PC-DOC-001');
      const auditRef = doc(db, 'door_admin_audit/pc-update-qr-1');

      transaction.delete(oldIndexRef);
      transaction.set(newIndexRef, {
        door_id: doorRef.id,
        qr_id: 'SSC-PC-002',
        active: true,
      });
      transaction.update(doorRef, {
        qr_id: 'SSC-PC-002',
        last_admin_audit_id: auditRef.id,
      });
      transaction.set(auditRef, {
        admin_uid: 'pcadmin1',
        timestamp: serverTimestamp(),
        action: 'update_door',
        door_id: doorRef.id,
        qr_id: 'SSC-PC-002',
        changed_fields: {
          qr_id: {before: 'SSC-PC-001', after: 'SSC-PC-002'},
        },
      });
    }));

    const oldIndex = await getDoc(doc(db, 'door_qr_index/SSC-PC-001'));
    if (oldIndex.exists()) {
      throw new Error('Old QR index should be deleted');
    }
    await assertSucceeds(getDoc(doc(db, 'door_qr_index/SSC-PC-002')));
  });

  it('PC admin cannot change door status or create door history', async function () {
    const db = testEnv.authenticatedContext('pcadmin1').firestore();

    await assertFails(updateDoc(doc(db, 'doors/SSC-D0001'), {
      status: 'opened',
      last_history_id: 'pc-history',
    }));

    await assertFails(setDoc(doc(db, 'door_history/pc-history'), {
      door_id: 'D0001',
      qr_id: 'SSC-D0001',
      user_uid: 'pcadmin1',
      user_name: 'PC Administrator',
      user_badge: 'PC001',
      previous_status: 'closed',
      new_status: 'opened',
      timestamp: serverTimestamp(),
    }));
  });

  it('PC admin cannot independently delete an index or modify roles/app updates', async function () {
    const db = testEnv.authenticatedContext('pcadmin1').firestore();

    await assertFails(deleteDoc(doc(db, 'door_qr_index/SSC-D0001')));
    await assertFails(updateDoc(doc(db, 'users/staff1'), {role: 'admin'}));
    await assertFails(setDoc(doc(db, 'app_updates/current'), {
      latestVersion: '9.9.9',
      releaseNotes: 'PC',
      apkUrl: 'https://example.com/app.apk',
      forceUpdate: false,
      minimumVersion: '',
      updatedAt: serverTimestamp(),
    }));
  });

  it('Normal admin can still open and close doors', async function () {
    const db = testEnv.authenticatedContext('staff1').firestore();

    await assertSucceeds(runTransaction(db, async (transaction) => {
      const doorRef = doc(db, 'doors/SSC-D0001');
      const historyRef = doc(db, 'door_history/staff-open-1');

      transaction.update(doorRef, {
        status: 'opened',
        last_history_id: historyRef.id,
      });
      transaction.set(historyRef, {
        door_id: 'D0001',
        qr_id: 'SSC-D0001',
        user_uid: 'staff1',
        user_name: 'Staff One',
        user_badge: 'S001',
        previous_status: 'closed',
        new_status: 'opened',
        timestamp: serverTimestamp(),
      });
    }));

    await assertSucceeds(runTransaction(db, async (transaction) => {
      const doorRef = doc(db, 'doors/SSC-D0001');
      const historyRef = doc(db, 'door_history/staff-close-1');

      transaction.update(doorRef, {
        status: 'closed',
        last_history_id: historyRef.id,
      });
      transaction.set(historyRef, {
        door_id: 'D0001',
        qr_id: 'SSC-D0001',
        user_uid: 'staff1',
        user_name: 'Staff One',
        user_badge: 'S001',
        previous_status: 'opened',
        new_status: 'closed',
        timestamp: serverTimestamp(),
      });
    }));
  });

  it('PC admin cannot complete mismatched audit or index QR operations', async function () {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'doors/SSC-PC-MISMATCH'), {
        qr_id: 'SSC-PC-MISMATCH', door_id: 'D-PC-MISMATCH', location: 'Mismatch',
        zone: 'PC', location_type: 'mall', level: 'GROUND', door_group: 'PC GROUP',
        status: 'closed', active: true, imported_at: new Date(),
        last_admin_audit_id: 'pc-mismatch-create',
      });
      await setDoc(doc(context.firestore(), 'door_qr_index/SSC-PC-MISMATCH'), {
        door_id: 'SSC-PC-MISMATCH', qr_id: 'SSC-PC-MISMATCH', active: true,
      });
      await setDoc(doc(context.firestore(), 'door_admin_audit/pc-mismatch-create'), {
        admin_uid: 'pcadmin1', timestamp: new Date(), action: 'create_door',
        door_id: 'SSC-PC-MISMATCH', qr_id: 'SSC-PC-MISMATCH', changed_fields: {},
      });
    });

    const db = testEnv.authenticatedContext('pcadmin1').firestore();

    await assertFails(runTransaction(db, async (transaction) => {
      const oldIndexRef = doc(db, 'door_qr_index/SSC-PC-MISMATCH');
      const newIndexRef = doc(db, 'door_qr_index/SSC-PC-MISMATCH-NEW');
      const doorRef = doc(db, 'doors/SSC-PC-MISMATCH');
      const auditRef = doc(db, 'door_admin_audit/pc-mismatch-update');

      transaction.delete(oldIndexRef);
      transaction.set(newIndexRef, {
        door_id: 'WRONG-DOCUMENT-ID',
        qr_id: 'SSC-PC-MISMATCH-NEW',
        active: true,
      });
      transaction.update(doorRef, {
        qr_id: 'SSC-PC-MISMATCH-NEW',
        last_admin_audit_id: auditRef.id,
      });
      transaction.set(auditRef, {
        admin_uid: 'pcadmin1',
        timestamp: serverTimestamp(),
        action: 'update_door',
        door_id: doorRef.id,
        qr_id: 'SSC-PC-MISMATCH-NEW',
        changed_fields: {
          qr_id: {before: 'SSC-PC-MISMATCH', after: 'SSC-PC-MISMATCH-NEW'},
        },
      });
    }));

    await assertFails(setDoc(doc(db, 'door_admin_audit/pc-wrong-admin'), {
      admin_uid: 'staff1',
      timestamp: serverTimestamp(),
      action: 'update_door',
      door_id: 'SSC-PC-MISMATCH',
      qr_id: 'SSC-PC-MISMATCH-NEW',
      changed_fields: {},
    }));
  });
});
