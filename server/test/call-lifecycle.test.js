// 매칭 → 수락 → 종료 → 통화내역까지, 한 통화가 한 번만 기록되고 상대에게 전달되는지 검사
const { test, before, after, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert/strict');
const h = require('./helpers');

let conn;
let srv;
let alice; let bob; let carol;
let sockets = [];

async function online(id) {
  const s = await h.connectSocket(srv.baseUrl, h.tokenFor(id));
  sockets.push(s);
  s.emit('register');
  await h.sleep(50);
  return s;
}

const match = (id) => h.request(srv.baseUrl, 'GET', '/match', { token: h.tokenFor(id) });
const saveHistory = (id, partner) => h.request(srv.baseUrl, 'POST', '/api/call-history', {
  token: h.tokenFor(id),
  body: { partner_id: String(partner) },
});
async function row(user, partner) {
  const [rows] = await conn.query('SELECT count, step FROM call_partners WHERE user_id = ? AND partner_id = ?', [user, partner]);
  return rows[0];
}

// caller가 걸고 callee가 받는 통화 한 번. 수락이 발신자에게 전달됐는지 돌려준다
async function startCall(callerSocket, caller, calleeSocket, callee) {
  callerSocket.emit('call', { callee, offer: { sdp: 'x', type: 'offer' } });
  const accepted = h.waitFor(callerSocket, 'callAccepted', 700);
  await h.waitFor(calleeSocket, 'incomingCall', 700);
  calleeSocket.emit('acceptCall', { caller: String(caller) });
  return accepted;
}

before(async () => {
  conn = await h.connectDb();
});
beforeEach(async () => {
  await h.resetDb(conn);
  alice = await h.createUser(conn, 'alice', '여성');
  bob = await h.createUser(conn, 'bob', '남성');
  carol = await h.createUser(conn, 'carol', '여성');
  srv = await h.startServer(5104);
});
afterEach(async () => {
  for (const s of sockets) s.close();
  sockets = [];
  await h.stopServer(srv);
});
after(async () => {
  await conn.end();
});

test('한 통화는 양쪽이 모두 저장 요청을 보내도 방향별로 한 번만 기록된다', async () => {
  const a = await online(alice);
  const b = await online(bob);
  assert.ok(await startCall(a, alice, b, bob));

  const ended = h.waitFor(b, 'callEnded');
  a.emit('endCall', { target: String(bob) });
  assert.ok(await ended, '상대에게 종료가 전달되어야 한다');
  // 앱은 통화가 끝나면 양쪽에서 각각 통화내역 저장을 요청한다
  const [ra, rb] = await Promise.all([saveHistory(alice, bob), saveHistory(bob, alice)]);
  assert.equal(ra.status, 200);
  assert.equal(rb.status, 200);

  assert.equal((await row(alice, bob)).count, 1);
  assert.equal((await row(bob, alice)).count, 1);
});

test('종료 이벤트 없이 저장 요청만 와도 기록된다', async () => {
  const a = await online(alice);
  const b = await online(bob);
  await startCall(a, alice, b, bob);
  assert.equal((await saveHistory(bob, alice)).status, 200);
  assert.equal((await row(alice, bob)).count, 1);
  assert.equal((await row(bob, alice)).count, 1);
});

test('같은 상대와 다시 통화하면 수락이 전달되고 횟수가 하나 늘며 관계 단계는 유지된다', async () => {
  const a = await online(alice);
  const b = await online(bob);
  await startCall(a, alice, b, bob);
  a.emit('endCall', { target: String(bob) });
  await saveHistory(alice, bob);
  await conn.query('UPDATE call_partners SET step = 3, my_agree = 2, partner_agree = 2');

  assert.ok(await startCall(a, alice, b, bob), '두 번째 통화의 수락도 전달되어야 한다');
  a.emit('endCall', { target: String(bob) });
  await saveHistory(alice, bob);
  await h.sleep(100);

  assert.deepEqual({ ...(await row(alice, bob)) }, { count: 2, step: 3 });
  assert.deepEqual({ ...(await row(bob, alice)) }, { count: 2, step: 3 });
});

test('매칭은 두 사람에게 서로를 돌려주고 세 번째 사람은 기다리게 한다', async () => {
  await online(alice);
  await online(bob);
  await online(carol);
  assert.equal((await match(alice)).status, 404);
  assert.equal((await match(bob)).json?.matchedUserId, alice);
  assert.equal((await match(alice)).json?.matchedUserId, bob);
  // alice와 bob은 이미 짝이 정해졌으므로 carol에게 주지 않는다
  assert.equal((await match(carol)).status, 404);
});

test('매칭을 요청하지 않은 접속자나 대기를 취소한 사람은 상대로 고르지 않는다', async () => {
  const a = await online(alice);
  await online(bob);
  assert.equal((await match(bob)).status, 404);

  assert.equal((await match(alice)).json?.matchedUserId, bob);
  a.emit('leaveWaiting');
  await h.sleep(50);
  assert.equal((await match(bob)).status, 404);
  assert.equal((await match(carol)).json?.matchedUserId, undefined, '소켓에 등록하지 않은 사람은 매칭하지 않는다');
});

test('짝이 된 상대가 연결을 끊으면 다시 대기한다', async () => {
  const a = await online(alice);
  await online(bob);
  await match(alice);
  assert.equal((await match(bob)).json?.matchedUserId, alice);
  a.close();
  await h.sleep(100);
  assert.equal((await match(bob)).status, 404);
});
