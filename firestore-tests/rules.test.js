// Checks firestore.rules against the Firestore emulator.
// Run: cd firestore-tests && npm install && npm test   (needs Java 17+)
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  arrayUnion,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  collection,
  serverTimestamp,
  setDoc,
  addDoc,
  writeBatch,
} from 'firebase/firestore';

let env;
const me = 'alice';
const other = 'bob';

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-wellnessmate',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(() => env.cleanup());
beforeEach(() => env.clearFirestore());

const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

const profile = { name: 'Alice', petName: 'Pip', axoMorph: 'mist', birthday: null, gender: null };
const goal = { title: 'Walk', repeatsDaily: true, startDay: '2026-11-29', completedOn: null, archived: false };
const entry = { text: 'A good day', mood: 'happy', date: Timestamp.now() };

describe('profile', () => {
  test('I can create, read, update and delete my own profile', async () => {
    const ref = doc(db(me), 'users', me);
    await assertSucceeds(setDoc(ref, { ...profile, createdAt: serverTimestamp() }));
    await assertSucceeds(getDoc(ref));
    await assertSucceeds(setDoc(ref, { petName: 'Bubbles' }, { merge: true }));
    await assertSucceeds(deleteDoc(ref));
  });

  test("I can't read or write someone else's profile", async () => {
    await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), 'users', other), profile));
    await assertFails(getDoc(doc(db(me), 'users', other)));
    await assertFails(setDoc(doc(db(me), 'users', other), profile));
  });

  test('signed-out visitors get nothing', async () => {
    await assertFails(getDoc(doc(db(null), 'users', me)));
    await assertFails(setDoc(doc(db(null), 'users', me), profile));
  });

  test('profiles from the first app version still update', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      setDoc(doc(ctx.firestore(), 'users', me), { name: 'Alice', axoColor: 'pink', email: 'a@x.co' }));
    await assertSucceeds(setDoc(doc(db(me), 'users', me), profile, { merge: true }));
  });

  test('silly values are refused', async () => {
    await assertFails(setDoc(doc(db(me), 'users', me), { ...profile, name: 'x'.repeat(200) }));
    await assertFails(setDoc(doc(db(me), 'users', me), { ...profile, birthday: 'yesterday' }));
  });

  test('shop purchases, the outfit and the room save, within limits', async () => {
    const mine = doc(db(me), 'users', me);
    await assertSucceeds(setDoc(mine, profile));
    await assertSucceeds(
      setDoc(
        mine,
        {
          owned: arrayUnion('wear:bow'),
          outfit: { head: 'bow', face: null, neck: null },
          room: { seat: 'eggChair', floor: 'rock', wall: null, rug: null },
        },
        { merge: true },
      ),
    );
    await assertFails(setDoc(mine, { owned: 'wear:bow' }, { merge: true }));
    await assertFails(setDoc(mine, { owned: Array.from({ length: 401 }, (_, i) => `wear:${i}`) }, { merge: true }));
    await assertFails(setDoc(mine, { outfit: 'bow' }, { merge: true }));
    // Painted parts and markings save; an outsized paint map doesn't.
    await assertSucceeds(
      setDoc(
        mine,
        { outfit: { head: null, face: null, neck: null, skin: 'spots', paint: { gills: 'sage', eyes: null } } },
        { merge: true },
      ),
    );
    const tooMuchPaint = Object.fromEntries(Array.from({ length: 9 }, (_, i) => [`p${i}`, 'ink']));
    await assertFails(setDoc(mine, { outfit: { paint: tooMuchPaint } }, { merge: true }));
    await assertFails(setDoc(mine, { outfit: { paint: 'pink' } }, { merge: true }));
    await assertFails(setDoc(mine, { room: { a: 1, b: 2, c: 3, d: 4, e: 5, f: 6, g: 7, h: 8, i: 9 } }, { merge: true }));
  });
});

describe('drops', () => {
  const today = () => Math.floor(Date.now() / 86400000);
  const grant = (uid, id) => doc(db(uid), 'users', me, 'drops', id);
  const video = { amount: 25, source: 'ad', at: serverTimestamp() };
  const pack = { amount: 1000, source: 'pack', product: 'drops_small', at: serverTimestamp() };

  test('three videos a day, each written once', async () => {
    for (const n of [1, 2, 3]) await assertSucceeds(setDoc(grant(me, `ad-${today()}-${n}`), video));
    await assertFails(setDoc(grant(me, `ad-${today()}-4`), video));
    await assertFails(setDoc(grant(me, `ad-${today()}-1`), video));
    await assertFails(setDoc(grant(me, `ad-${today() - 1}-1`), video));
    await assertSucceeds(getDocs(collection(db(me), 'users', me, 'drops')));
  });

  test('a video is worth 25 drops, stamped by the server', async () => {
    await assertFails(setDoc(grant(me, `ad-${today()}-1`), { ...video, amount: 2500 }));
    await assertFails(setDoc(grant(me, `ad-${today()}-1`), { ...video, at: Timestamp.now() }));
    await assertFails(setDoc(grant(me, `ad-${today()}-1`), { ...video, extra: true }));
  });

  test('packs match their product', async () => {
    await assertSucceeds(setDoc(grant(me, 'pack-GPA.1234-5678'), pack));
    await assertSucceeds(setDoc(grant(me, 'pack-2000000123'), { ...pack, product: 'drops_large', amount: 8000 }));
    await assertFails(setDoc(grant(me, 'pack-3'), { ...pack, amount: 8000 }));
    await assertFails(setDoc(grant(me, 'pack-4'), { ...pack, product: 'drops_huge' }));
    await assertFails(setDoc(grant(me, 'gift-5'), pack));
  });

  test("nobody else can read or give me drops", async () => {
    await assertFails(setDoc(grant(other, `ad-${today()}-1`), video));
    await assertFails(getDocs(collection(db(other), 'users', me, 'drops')));
  });
});

describe('goals', () => {
  const goalRef = (uid, owner = uid) => doc(db(uid), 'users', owner, 'tasks', 'g1');

  test('I can manage my own goals', async () => {
    await assertSucceeds(setDoc(goalRef(me), { ...goal, createdAt: serverTimestamp() }));
    await assertSucceeds(setDoc(goalRef(me), { ...goal, repeatsDaily: false, completedOn: '2026-11-29' }, { merge: true }));
    await assertSucceeds(getDocs(collection(db(me), 'users', me, 'tasks')));
    await assertSucceeds(deleteDoc(goalRef(me)));
  });

  test("I can't touch someone else's goals", async () => {
    await assertFails(setDoc(goalRef(me, other), goal));
    await assertFails(getDocs(collection(db(me), 'users', other, 'tasks')));
  });

  test('ticking a goal from the first app version upgrades it', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      setDoc(doc(ctx.firestore(), 'users', me, 'tasks', 'g1'), { task_name: 'Go outside', isCompleted: false }));
    await assertFails(setDoc(goalRef(me), { isCompleted: true }, { merge: true }));
    await assertSucceeds(setDoc(goalRef(me), { ...goal, title: 'Go outside', completedOn: '2026-11-29' }, { merge: true }));
  });

  test('bad goals are refused', async () => {
    await assertFails(setDoc(goalRef(me), { ...goal, title: '' }));
    await assertFails(setDoc(goalRef(me), { ...goal, startDay: '29/11/2026' }));
    await assertFails(setDoc(goalRef(me), { ...goal, repeatsDaily: 'yes' }));
  });
});

describe('days', () => {
  const dayRef = (uid, day = '2026-11-29', owner = uid) => doc(db(uid), 'users', owner, 'days', day);

  test('I can mark and unmark goals on a day', async () => {
    const write = (done) => setDoc(dayRef(me), { day: '2026-11-29', done, updatedAt: serverTimestamp() }, { merge: true });
    await assertSucceeds(write({ g1: 'Walk' }));
    await assertSucceeds(write({ g1: deleteField() }));
    // What a goal earned is kept beside it: love (0) or 5 to 10 drops.
    const earn = (drops) => setDoc(dayRef(me), { day: '2026-11-29', done: { g2: 'Call' }, drops }, { merge: true });
    await assertSucceeds(earn({ g2: 10 }));
    await assertSucceeds(earn({ g3: 0 }));
    await assertFails(earn({ g2: 50 }));
    await assertFails(earn({ g2: 'lots' }));
    // Unmarking on a day with no record yet still works.
    await assertSucceeds(setDoc(dayRef(me, '2026-11-30'), { day: '2026-11-30', done: { g1: deleteField() } }, { merge: true }));
  });

  test("the record has to match its day, and stays mine", async () => {
    await assertFails(setDoc(dayRef(me), { day: '2026-11-28', done: {} }));
    await assertFails(setDoc(dayRef(me, 'today'), { day: 'today', done: {} }));
    await assertFails(setDoc(dayRef(me, '2026-11-29', other), { day: '2026-11-29', done: {} }));
  });

  test("a day can't be filled in ahead of time", async () => {
    const key = (date) => date.toISOString().slice(0, 10);
    const tomorrow = key(new Date(Date.now() + 86400000));
    const nextMonth = key(new Date(Date.now() + 30 * 86400000));
    await assertSucceeds(setDoc(dayRef(me, tomorrow), { day: tomorrow, done: { g1: 'Walk' } }));
    await assertFails(setDoc(dayRef(me, nextMonth), { day: nextMonth, done: { g1: 'Walk' } }));
    await assertFails(setDoc(dayRef(me, '2026-13-45'), { day: '2026-13-45', done: {} }));
  });
});

describe('journal', () => {
  const entryRef = (uid, owner = uid) => doc(db(uid), 'users', owner, 'diary_entries', 'e1');

  test('my journal is mine alone', async () => {
    await assertSucceeds(setDoc(entryRef(me), entry));
    await assertSucceeds(getDoc(entryRef(me)));
    await assertFails(getDoc(entryRef(other, me)));
    await assertFails(setDoc(entryRef(me, other), entry));
    await assertSucceeds(deleteDoc(entryRef(me)));
  });

  test('empty or huge entries are refused', async () => {
    await assertFails(setDoc(entryRef(me), { ...entry, text: '' }));
    await assertFails(setDoc(entryRef(me), { ...entry, text: 'x'.repeat(7000) }));
  });
});

describe('everything else', () => {
  test('the old shared collections are closed', async () => {
    for (const name of ['daily_tasks', 'example_tasks', 'test']) {
      await assertFails(getDocs(collection(db(me), name)));
      await assertFails(setDoc(doc(db(me), name, 'x'), { title: 'hi' }));
      await assertFails(deleteDoc(doc(db(me), name, 'x')));
    }
  });
});

describe('wellbeing', () => {
  test('a day can hold a mood and a rest day', async () => {
    await assertSucceeds(setDoc(doc(db(me), 'users', me, 'days', '2026-12-07'), { day: '2026-12-07', mood: 'sad', rest: true }));
    await assertFails(setDoc(doc(db(me), 'users', me, 'days', '2026-12-08'), { day: '2026-12-08', rest: 'yes' }));
    await assertFails(setDoc(doc(db(me), 'users', me, 'days', '2026-12-09'), { day: '2026-12-09', mood: 'x'.repeat(50) }));
  });

  test('care times save on the profile', async () => {
    await assertSucceeds(setDoc(doc(db(me), 'users', me), { ...profile, care: { snackAt: serverTimestamp() } }));
    await assertFails(setDoc(doc(db(me), 'users', me), { ...profile, care: 'fed' }));
  });
});

describe('friends', () => {
  const card = { name: 'Alice', petName: 'Pip', morph: 'mist', outfit: {}, room: {}, streak: 2, weekDays: 3 };
  const request = { name: 'Alice', petName: 'Pip', morph: 'mist', createdAt: serverTimestamp() };

  async function befriend() {
    await assertSucceeds(setDoc(doc(db(me), 'users', other, 'friendRequests', me), request));
    const theirs = db(other);
    const batch = writeBatch(theirs);
    batch.set(doc(theirs, 'users', other, 'friends', me), { since: serverTimestamp() });
    batch.set(doc(theirs, 'users', me, 'friends', other), { since: serverTimestamp() });
    batch.delete(doc(theirs, 'users', other, 'friendRequests', me));
    await assertSucceeds(batch.commit());
  }

  test('a code belongs to whoever made it, and anyone signed in can look one up', async () => {
    await assertSucceeds(setDoc(doc(db(me), 'friendCodes', 'ABC234'), { uid: me }));
    await assertSucceeds(getDoc(doc(db(other), 'friendCodes', 'ABC234')));
    await assertFails(getDoc(doc(db(null), 'friendCodes', 'ABC234')));
    await assertFails(setDoc(doc(db(other), 'friendCodes', 'ABC234'), { uid: other }));
    await assertFails(setDoc(doc(db(other), 'friendCodes', 'XYZ789'), { uid: me }));
    await assertFails(setDoc(doc(db(me), 'friendCodes', 'bad'), { uid: me }));
  });

  test('cards are for friends only', async () => {
    await assertSucceeds(setDoc(doc(db(me), 'publicProfiles', me), card));
    await assertFails(getDoc(doc(db(other), 'publicProfiles', me)));
    await befriend();
    await assertSucceeds(getDoc(doc(db(other), 'publicProfiles', me)));
    await assertFails(setDoc(doc(db(other), 'publicProfiles', me), card));
  });

  test('requests come from who they say, and only the person asked can accept', async () => {
    await assertFails(setDoc(doc(db(me), 'users', other, 'friendRequests', 'carol'), request));
    await assertFails(setDoc(doc(db(me), 'users', other, 'friends', me), { since: serverTimestamp() }));
    // Stamped by the server, and nothing extra tucked in.
    await assertFails(setDoc(doc(db(me), 'users', other, 'friendRequests', me), { name: 'Alice', petName: 'Pip', morph: 'mist' }));
    await assertFails(setDoc(doc(db(me), 'users', other, 'friendRequests', me), { ...request, extra: 'x'.repeat(5000) }));
    await assertSucceeds(setDoc(doc(db(me), 'users', other, 'friendRequests', me), request));
    // Asking doesn't let you add yourself to their list.
    await assertFails(setDoc(doc(db(me), 'users', other, 'friends', me), { since: serverTimestamp() }));
    await assertFails(getDoc(doc(db(me), 'users', other, 'friendRequests', me)));
  });

  test('only friends can send cheers, and only as themselves', async () => {
    const cheer = { fromUid: me, fromName: 'Alice', kind: 'heart', createdAt: serverTimestamp() };
    await assertFails(addDoc(collection(db(me), 'users', other, 'cheers'), cheer));
    await befriend();
    await assertSucceeds(addDoc(collection(db(me), 'users', other, 'cheers'), cheer));
    await assertFails(addDoc(collection(db(me), 'users', other, 'cheers'), { ...cheer, fromUid: other }));
    await assertFails(addDoc(collection(db(me), 'users', other, 'cheers'), { ...cheer, kind: 'spam' }));
    // The new prompts, a visit, and a note of up to 140 characters.
    for (const kind of ['hi', 'glad', 'missedYou', 'loveYou', 'wishYouWereHere', 'visit']) {
      await assertSucceeds(addDoc(collection(db(me), 'users', other, 'cheers'), { ...cheer, kind }));
    }
    await assertSucceeds(addDoc(collection(db(me), 'users', other, 'cheers'), { ...cheer, note: 'x'.repeat(140) }));
    await assertFails(addDoc(collection(db(me), 'users', other, 'cheers'), { ...cheer, note: 'x'.repeat(141) }));
    await assertFails(addDoc(collection(db(me), 'users', other, 'cheers'), { ...cheer, extra: 1 }));
  });

  test('a card keeps to its shape', async () => {
    const mine = (data) => setDoc(doc(db(me), 'publicProfiles', me), data);
    await assertSucceeds(mine({ ...card, growth: 0.4, updatedAt: serverTimestamp() }));
    await assertFails(mine({ ...card, growth: 'big' }));
    await assertFails(mine({ ...card, growth: 2 }));
    await assertFails(mine({ ...card, weekDays: 9 }));
    await assertFails(mine({ ...card, email: 'alice@example.com' }));
  });

  test('blocking stops someone asking again, and the list is mine alone', async () => {
    const block = doc(db(me), 'users', me, 'blocked', other);
    const ask = () => setDoc(doc(db(other), 'users', me, 'friendRequests', other), request);
    await assertSucceeds(ask());
    await assertSucceeds(setDoc(block, { name: 'Bob', at: serverTimestamp() }));
    await assertSucceeds(deleteDoc(doc(db(me), 'users', me, 'friendRequests', other)));
    await assertFails(ask());
    await assertFails(getDoc(doc(db(other), 'users', me, 'blocked', other)));
    await assertFails(deleteDoc(doc(db(other), 'users', me, 'blocked', other)));
    await assertFails(setDoc(doc(db(other), 'users', me, 'blocked', 'carol'), { name: 'C', at: serverTimestamp() }));
    await assertFails(setDoc(block, { name: 'x'.repeat(41), at: serverTimestamp() }));
    // Unblocking lets them ask again.
    await assertSucceeds(deleteDoc(block));
    await assertSucceeds(ask());
  });

  test('a report is written once, as yourself, and read by nobody', async () => {
    const report = { from: me, about: other, reason: 'unkind', text: 'a note', createdAt: serverTimestamp() };
    const send = (uid, data) => addDoc(collection(db(uid), 'reports'), data);
    await assertSucceeds(send(me, report));
    await assertFails(send(me, { ...report, from: other }));
    await assertFails(send(me, { ...report, reason: 'because' }));
    await assertFails(send(me, { ...report, text: 'x'.repeat(301) }));
    await assertFails(send(me, { ...report, extra: 1 }));
    await assertFails(send(null, report));
    await assertFails(getDocs(collection(db(me), 'reports')));
  });

  test('either friend can end it', async () => {
    await befriend();
    await assertSucceeds(deleteDoc(doc(db(me), 'users', other, 'friends', me)));
    await assertSucceeds(deleteDoc(doc(db(me), 'users', me, 'friends', other)));
  });
});
