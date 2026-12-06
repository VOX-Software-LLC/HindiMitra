// Firestore security rules, run against the local emulator:
//   firebase emulators:exec --only firestore --project demo-hindimitra "node --test tests/firestore_rules/rules.test.mjs"
import { test, before, after, beforeEach } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, setDoc, deleteDoc, updateDoc, writeBatch, serverTimestamp } from 'firebase/firestore';

const rules = readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8');
let env;

before(async () => {
  env = await initializeTestEnvironment({ projectId: 'demo-hindimitra', firestore: { rules } });
});
after(async () => {
  await env.cleanup();
});
beforeEach(async () => {
  await env.clearFirestore();
});

// A parent who signed in with an email and password (no phone number).
const emailParent = (uid) =>
  env.authenticatedContext(uid, { email: `${uid}@example.com`, firebase: { sign_in_provider: 'password' } }).firestore();

test('a parent with only an email can write their own backup', async () => {
  await assertSucceeds(setDoc(doc(emailParent('p1'), 'parents/p1/backup/meta'), { version: 1 }));
});

test('an account with neither email nor phone cannot write a backup', async () => {
  const nothing = env.authenticatedContext('p2', { firebase: { sign_in_provider: 'custom' } }).firestore();
  await assertFails(setDoc(doc(nothing, 'parents/p2/backup/meta'), { version: 1 }));
});

test('one parent cannot write another parent\'s backup', async () => {
  await assertFails(setDoc(doc(emailParent('p1'), 'parents/p9/backup/meta'), { version: 1 }));
});

test('an anonymous child device cannot create a child record', async () => {
  const kid = env.authenticatedContext('kid1', { firebase: { sign_in_provider: 'anonymous' } }).firestore();
  await assertFails(setDoc(doc(kid, 'students/HMS-AAAA'), {
    ownerUid: 'kid1', parentUids: ['kid1'], parentIds: [], deviceUids: [], devices: {}, updatedAt: new Date(),
  }));
});

test('a parent account can create their child\'s record', async () => {
  await assertSucceeds(setDoc(doc(emailParent('p1'), 'students/HMS-BBBB'), {
    ownerUid: 'p1', parentUids: ['p1'], parentIds: ['HMP-X'], deviceUids: [], devices: {}, updatedAt: new Date(),
  }));
});

test('only the account that holds a Parent ID can free it', async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'parentIds/HMP-1'), { uid: 'p1' });
  });
  await assertFails(deleteDoc(doc(emailParent('p2'), 'parentIds/HMP-1')));
  await assertSucceeds(deleteDoc(doc(emailParent('p1'), 'parentIds/HMP-1')));
});

// A child's record with one paired device (signed in anonymously).
const withPairedDevice = async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'students/HMS-PPPP'), {
      ownerUid: 'p1', parentUids: ['p1'], parentIds: ['HMP-X'], deviceUids: ['kid1'], devices: {},
    });
  });
  return env.authenticatedContext('kid1', { firebase: { sign_in_provider: 'anonymous' } }).firestore();
};

test('a paired child device saves progress and its summary in one batch', async () => {
  const kid = await withPairedDevice();
  const batch = writeBatch(kid);
  batch.set(doc(kid, 'students/HMS-PPPP/progress/current'), { data: '{}', updatedAt: serverTimestamp() });
  batch.set(doc(kid, 'students/HMS-PPPP'), { summary: { totalStars: 1 }, updatedAt: serverTimestamp() }, { merge: true });
  await assertSucceeds(batch.commit());
});

test('a paired child device cannot change who a child belongs to', async () => {
  const kid = await withPairedDevice();
  await assertFails(updateDoc(doc(kid, 'students/HMS-PPPP'), { parentUids: ['kid1'] }));
  await assertFails(updateDoc(doc(kid, 'students/HMS-PPPP'), { deviceUids: [] }));
});

test('the owner can delete their own backup when deleting the account', async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'parents/p1/backup/part0'), { data: 'x' });
  });
  await assertSucceeds(deleteDoc(doc(emailParent('p1'), 'parents/p1/backup/part0')));
});
