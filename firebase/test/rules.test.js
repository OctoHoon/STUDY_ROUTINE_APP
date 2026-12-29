import { readFileSync } from 'node:fs';
import { after, before, beforeEach, test } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { collection, deleteDoc, doc, getDoc, getDocs, query, serverTimestamp, setDoc, updateDoc, where } from 'firebase/firestore';

let env;
const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();
const at = () => serverTimestamp();
const ask = (from, to) => {
  const uids = [from, to].sort();
  return setDoc(doc(db(from), 'links', uids.join('_')), { uids, from, state: 'asked', at: at() });
};
const accept = (me, other) =>
  updateDoc(doc(db(me), 'links', [me, other].sort().join('_')), { state: 'friend', at: at() });
const card = (uid) => setDoc(doc(db(uid), 'cards', uid), { card: '{"n":"콩이"}', at: at() });
const face = (uid) => setDoc(doc(db(uid), 'faces', uid), { n: '콩이', sp: 'cat', st: 2 });

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-haru',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
beforeEach(() => env.clearFirestore());
after(() => env.cleanup());

test('집 카드는 나와 서로 친구인 사람만 읽는다', async () => {
  await assertSucceeds(card('a'));
  await assertSucceeds(getDoc(doc(db('a'), 'cards', 'a')));
  await assertFails(getDoc(doc(db('b'), 'cards', 'a')));
  await assertFails(getDoc(doc(db(null), 'cards', 'a')));
  await assertSucceeds(ask('b', 'a'));
  await assertFails(getDoc(doc(db('b'), 'cards', 'a'))); // 요청만으로는 안 된다
  await assertSucceeds(accept('a', 'b'));
  await assertSucceeds(getDoc(doc(db('b'), 'cards', 'a')));
  await assertFails(getDocs(collection(db('b'), 'cards'))); // 통째로는 못 본다
  await assertSucceeds(deleteDoc(doc(db('a'), 'links', 'a_b')));
  await assertFails(getDoc(doc(db('b'), 'cards', 'a'))); // 끊으면 바로 안 보인다
});

test('남의 카드·얼굴은 못 쓰고, 큰 자료나 모르는 칸도 못 올린다', async () => {
  await assertFails(setDoc(doc(db('b'), 'cards', 'a'), { card: '{}', at: at() }));
  await assertFails(setDoc(doc(db('a'), 'cards', 'a'), { card: 'x'.repeat(60000), at: at() }));
  await assertFails(setDoc(doc(db('a'), 'cards', 'a'), { card: '{}', at: at(), extra: 1 }));
  await assertFails(setDoc(doc(db('a'), 'faces', 'a'), { n: '가'.repeat(25), sp: 'cat', st: 1 }));
});

test('얼굴(이름·펫)은 요청을 주고받은 사이부터 보인다', async () => {
  await assertSucceeds(face('a'));
  await assertFails(getDoc(doc(db('b'), 'faces', 'a')));
  await ask('b', 'a');
  await assertSucceeds(getDoc(doc(db('b'), 'faces', 'a')));
  await assertFails(getDoc(doc(db('c'), 'faces', 'a')));
});

test('수락은 요청받은 쪽만, 처음부터 친구로 만들 수도 없다', async () => {
  await ask('a', 'b');
  await assertFails(accept('a', 'b'));
  await assertFails(accept('c', 'b'));
  await assertSucceeds(accept('b', 'a'));
  await assertFails(setDoc(doc(db('a'), 'links', 'a_c'), { uids: ['a', 'c'], from: 'a', state: 'friend', at: at() }));
  await assertFails(setDoc(doc(db('a'), 'links', 'a_c'), { uids: ['a', 'c'], from: 'c', state: 'asked', at: at() })); // 남의 이름으로 요청
  await assertFails(setDoc(doc(db('a'), 'links', 'b_c'), { uids: ['b', 'c'], from: 'a', state: 'asked', at: at() })); // 남들 사이
  await assertFails(setDoc(doc(db('a'), 'links', 'c_a'), { uids: ['c', 'a'], from: 'a', state: 'asked', at: at() })); // 순서가 다른 중복
});

test('내 관계만 찾을 수 있다', async () => {
  await ask('a', 'b');
  const q = (me, who) => getDocs(query(collection(db(me), 'links'), where('uids', 'array-contains', who)));
  await assertSucceeds(q('a', 'a'));
  await assertFails(q('c', 'a'));
});

test('차단하면 어느 쪽도 다시 요청할 수 없고, 막혔는지 몰래 볼 수 없다', async () => {
  await assertSucceeds(setDoc(doc(db('a'), 'blocks', 'a', 'who', 'b'), { at: at() }));
  await assertFails(ask('b', 'a'));
  await assertFails(ask('a', 'b'));
  await assertFails(getDoc(doc(db('b'), 'blocks', 'a', 'who', 'b')));
  await assertFails(deleteDoc(doc(db('b'), 'blocks', 'a', 'who', 'b')));
  await assertSucceeds(ask('c', 'a'));
});

test('친구 코드: 빈 코드만 내 것으로, 남의 코드는 못 빼앗고, 목록은 못 본다', async () => {
  await assertSucceeds(setDoc(doc(db('a'), 'codes', 'K7M2QX'), { uid: 'a' }));
  await assertFails(setDoc(doc(db('b'), 'codes', 'K7M2QX'), { uid: 'b' }));
  await assertFails(setDoc(doc(db('b'), 'codes', 'K0M2QX'), { uid: 'b' })); // 헷갈리는 글자
  await assertFails(setDoc(doc(db('b'), 'codes', 'K7M2QY'), { uid: 'a' }));
  await assertSucceeds(getDoc(doc(db('b'), 'codes', 'K7M2QX')));
  await assertFails(getDoc(doc(db(null), 'codes', 'K7M2QX')));
  await assertFails(getDocs(collection(db('b'), 'codes')));
  await assertFails(deleteDoc(doc(db('b'), 'codes', 'K7M2QX')));
  await assertSucceeds(deleteDoc(doc(db('a'), 'codes', 'K7M2QX')));
});

test('신고는 쓰기만 된다', async () => {
  const r = { from: 'a', about: 'b', why: 'name', name: '나쁜 이름', motto: '', at: at() };
  await assertSucceeds(setDoc(doc(db('a'), 'reports', '1'), r));
  await assertFails(getDoc(doc(db('a'), 'reports', '1')));
  await assertFails(setDoc(doc(db('a'), 'reports', '2'), { ...r, from: 'c' }));
  await assertFails(updateDoc(doc(db('a'), 'reports', '1'), { why: 'spam' }));
});

test('계정 지우기: 내 것을 모두 지울 수 있다', async () => {
  await card('a'); await face('a');
  await setDoc(doc(db('a'), 'codes', 'K7M2QX'), { uid: 'a' });
  await setDoc(doc(db('a'), 'blocks', 'a', 'who', 'z'), { at: at() });
  await ask('b', 'a');
  for (const p of [['cards', 'a'], ['faces', 'a'], ['codes', 'K7M2QX'], ['blocks', 'a', 'who', 'z'], ['links', 'a_b']]) {
    await assertSucceeds(deleteDoc(doc(db('a'), ...p)));
  }
});
