const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  orderBy,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
} = require('firebase/firestore');

const projectId = 'demo-prepahead';
const publicId = 'fdd18ac0-6814-4df2-8213-bf04a4b2cd63';
const weekStart = '2026-10-26';

async function main() {
  const rulesPath = path.resolve(__dirname, 'firestore.rules');
  const env = await initializeTestEnvironment({
    projectId,
    firestore: { rules: fs.readFileSync(rulesPath, 'utf8') },
  });
  try {
    const alice = env.authenticatedContext('anonymous-alice').firestore();
    const bob = env.authenticatedContext('anonymous-bob').firestore();
    const unauthenticated = env.unauthenticatedContext().firestore();
    const entry = {
      displayName: 'Learner 12',
      weekStart,
      weeklyXp: 120,
      currentStreak: 4,
      updatedAt: serverTimestamp(),
    };

    await assertFails(getDocs(collection(unauthenticated, 'leaderboardEntries')));
    await assertSucceeds(
      setDoc(doc(alice, 'leaderboardOwners/anonymous-alice'), {
        publicEntryId: publicId,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(setDoc(doc(alice, `leaderboardEntries/${publicId}`), entry));

    const rankings = await assertSucceeds(
      getDocs(
        query(
          collection(bob, 'leaderboardEntries'),
          where('weekStart', '==', weekStart),
          orderBy('weeklyXp', 'desc'),
        ),
      ),
    );
    assert.equal(rankings.size, 1);
    await assertFails(getDoc(doc(bob, 'leaderboardOwners/anonymous-alice')));
    await assertFails(getDocs(collection(bob, 'leaderboardOwners')));

    // Existing public IDs cannot be claimed by another anonymous account.
    await assertFails(
      setDoc(doc(bob, 'leaderboardOwners/anonymous-bob'), {
        publicEntryId: publicId,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(bob, `leaderboardEntries/${publicId}`), {
        displayName: 'Other Learner',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(deleteDoc(doc(bob, `leaderboardEntries/${publicId}`)));

    // Ownership alone is insufficient: public payloads stay allowlisted and bounded.
    await assertFails(
      updateDoc(doc(alice, `leaderboardEntries/${publicId}`), {
        displayName: 'x',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(alice, `leaderboardEntries/${publicId}`), {
        weeklyXp: 100001,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(alice, `leaderboardEntries/${publicId}`), {
        currentStreak: 10001,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(alice, `leaderboardEntries/${publicId}`), {
        privateEmail: 'learner@example.com',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(alice, `leaderboardEntries/${publicId}`), {
        updatedAt: Timestamp.fromDate(new Date(0)),
      }),
    );

    const malformedOwner = env
      .authenticatedContext('anonymous-bad-owner')
      .firestore();
    await assertFails(
      setDoc(doc(malformedOwner, 'leaderboardOwners/anonymous-bad-owner'), {
        publicEntryId: 'not-a-uuid',
        updatedAt: serverTimestamp(),
      }),
    );

    const validSyncSnapshot = {
      schemaVersion: 1,
      settings: {profile_name: 'Learner 12'},
      sessions: [],
    };
    await assertSucceeds(
      setDoc(doc(alice, 'users/anonymous-alice/sync/state'), {
        schemaVersion: 1,
        updatedAtMs: 100,
        snapshot: validSyncSnapshot,
      }),
    );
    await assertFails(
      setDoc(doc(alice, 'users/anonymous-alice/sync/bad'), {
        schemaVersion: 1,
        updatedAtMs: 101,
        snapshot: validSyncSnapshot,
      }),
    );
    await assertFails(
      setDoc(doc(alice, 'users/anonymous-alice/sync/state'), {
        schemaVersion: 1,
        updatedAtMs: 102,
        snapshot: {
          ...validSyncSnapshot,
          unexpected: true,
        },
      }),
    );
    await assertFails(
      setDoc(doc(alice, 'users/anonymous-alice/sync/state'), {
        schemaVersion: 1,
        updatedAtMs: 103,
        snapshot: {
          ...validSyncSnapshot,
          sessions: Array.from({length: 101}, (_, index) => ({id: `${index}`})),
        },
      }),
    );

    await assertSucceeds(
      updateDoc(doc(alice, `leaderboardEntries/${publicId}`), {
        weeklyXp: 160,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(doc(alice, `leaderboardEntries/${publicId}`)));
    await assertSucceeds(deleteDoc(doc(alice, 'leaderboardOwners/anonymous-alice')));
    console.log('Firestore rules emulator tests passed.');
  } finally {
    await env.cleanup();
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
