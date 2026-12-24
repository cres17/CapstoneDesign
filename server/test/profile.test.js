// 프로필 사진 여러 장과 내 정보 수정
const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const bcrypt = require('bcryptjs');
const h = require('./helpers');

const DIR = path.join(__dirname, '..', '..', 'assets', 'profile');
const png = (n) => Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), Buffer.from(`photo-${n}`.padEnd(16))]);

let conn; let srv; let me; let partner; let myToken; let partnerToken;

before(async () => {
  conn = await h.connectDb();
  await h.resetDb(conn);
  srv = await h.startServer(5106);
});
beforeEach(async () => {
  await conn.query('DELETE FROM users');
  me = await h.createUser(conn, `me-${Date.now()}`);
  partner = await h.createUser(conn, `partner-${Date.now()}`, '여성');
  myToken = h.tokenFor(me);
  partnerToken = h.tokenFor(partner);
});
after(async () => {
  await h.stopServer(srv);
  await conn.end();
  for (const file of fs.readdirSync(DIR)) {
    if (/^\d+-[0-9a-f]{16}\.(png|jpg|webp)$/.test(file)) fs.rmSync(path.join(DIR, file));
  }
});

const add = (n) => h.upload(srv.baseUrl, `/users/${me}/photos`, 'photo', png(n), { token: myToken });
const list = async (token = myToken) => h.request(srv.baseUrl, 'GET', `/users/${me}/photos`, { token });
const image = (id, token = myToken) => h.request(srv.baseUrl, 'GET', `/users/${me}/photos/${id}`, { token });
const files = () => fs.readdirSync(DIR).filter((file) => file.startsWith(`${me}-`));

test('올린 순서대로 보여 주고 대표 사진을 바꾸고 지운다', async () => {
  const ids = [];
  for (const n of [1, 2, 3]) ids.push((await add(n)).json.id);
  assert.deepEqual((await list()).json, { photos: ids, max: 6 });

  const main = () => h.request(srv.baseUrl, 'GET', `/user-profile/${me}`, { token: myToken });
  assert.match((await main()).text, /photo-1/);
  const changed = await h.request(srv.baseUrl, 'PUT', `/users/${me}/photos/main`, { token: myToken, body: { photoId: ids[2] } });
  assert.equal(changed.status, 200);
  assert.deepEqual((await list()).json.photos, [ids[2], ids[0], ids[1]]);
  assert.match((await main()).text, /photo-3/);

  const removed = await h.request(srv.baseUrl, 'DELETE', `/users/${me}/photos/${ids[0]}`, { token: myToken });
  assert.equal(removed.status, 200);
  assert.deepEqual((await list()).json.photos, [ids[2], ids[1]]);
  assert.equal(files().length, 2);
});

test('서로 동의하기 전에는 목록도 사진도 볼 수 없고, 남의 사진은 바꿀 수 없다', async () => {
  const { id } = (await add(1)).json;
  await conn.query('INSERT INTO call_partners (user_id, partner_id, count, step) VALUES (?, ?, 1, 1), (?, ?, 1, 1)', [me, partner, partner, me]);
  assert.equal((await list(partnerToken)).status, 403);
  assert.equal((await image(id, partnerToken)).status, 403);

  await conn.query('UPDATE call_partners SET step = 2');
  assert.deepEqual((await list(partnerToken)).json.photos, [id]);
  assert.equal((await image(id, partnerToken)).status, 200);

  for (const [method, url, body] of [
    ['DELETE', `/users/${me}/photos/${id}`],
    ['PUT', `/users/${me}/photos/main`, { photoId: id }],
    ['PUT', `/users/${me}/profile`, { nickname: '바꿔치기' }],
    ['PUT', `/users/${me}/password`, { current: 'x', next: 'new-password' }],
  ]) {
    assert.equal((await h.request(srv.baseUrl, method, url, { token: partnerToken, body })).status, 403, url);
  }
  // 다른 사람 주소로 내 사진 번호를 불러도 보이지 않는다
  assert.equal((await h.request(srv.baseUrl, 'GET', `/users/${partner}/photos/${id}`, { token: partnerToken })).status, 404);
});

test('여섯 장까지만 받고 한 장은 남긴다', async () => {
  const results = await Promise.all([1, 2, 3, 4, 5, 6, 7, 8].map(add));
  assert.deepEqual(results.map((res) => res.status).sort(), [201, 201, 201, 201, 201, 201, 409, 409]);
  assert.equal(files().length, 6);
  const { photos } = (await list()).json;
  for (const id of photos.slice(1)) await h.request(srv.baseUrl, 'DELETE', `/users/${me}/photos/${id}`, { token: myToken });
  const last = await h.request(srv.baseUrl, 'DELETE', `/users/${me}/photos/${photos[0]}`, { token: myToken });
  assert.equal(last.status, 409);
  assert.equal(files().length, 1);
});

test('두 장을 동시에 지워도 한 장은 남는다', async () => {
  const ids = [(await add(1)).json.id, (await add(2)).json.id];
  const results = await Promise.all(ids.map((id) => (
    h.request(srv.baseUrl, 'DELETE', `/users/${me}/photos/${id}`, { token: myToken }))));
  assert.deepEqual(results.map((res) => res.status).sort(), [200, 409]);
  assert.equal((await list()).json.photos.length, 1);
  assert.equal(files().length, 1);
});

test('사용자 번호가 숫자가 아니면 400을 돌려준다', async () => {
  for (const url of ['/users/abc/photos', '/users/abc/photos/1', '/user-profile/1.5']) {
    assert.equal((await h.request(srv.baseUrl, 'GET', url, { token: myToken })).status, 400, url);
  }
});

test('이미지가 아닌 파일은 MIME을 속여도 남기지 않는다', async () => {
  const before = fs.readdirSync(DIR).length;
  const res = await h.upload(srv.baseUrl, `/users/${me}/photos`, 'photo', Buffer.from('<script>alert(1)</script>'), { token: myToken });
  assert.equal(res.status, 400);
  assert.equal(fs.readdirSync(DIR).length, before);
});

test('가입할 때 올리는 사진은 대표 사진이 되고, 다시 올리면 그 사진만 바뀐다', async () => {
  const main = (n) => h.upload(srv.baseUrl, '/upload-profile-image', 'profile_image', png(n), { token: myToken });
  assert.equal((await main(1)).status, 200);
  const second = (await add(2)).json.id;
  assert.equal((await main(3)).status, 200);
  const { photos } = (await list()).json;
  assert.equal(photos.length, 2);
  assert.equal(photos[1], second);
  assert.match((await image(photos[0])).text, /photo-3/);
  assert.equal(files().length, 2);
});

test('탈퇴하면 올린 사진 파일이 모두 지워진다', async () => {
  await add(1);
  await add(2);
  assert.equal(files().length, 2);
  assert.equal((await h.request(srv.baseUrl, 'DELETE', `/users/${me}`, { token: myToken })).status, 200);
  assert.equal(files().length, 0);
});

test('닉네임과 관심사를 고치고, 이미 있는 닉네임은 받지 않는다', async () => {
  const put = (body) => h.request(srv.baseUrl, 'PUT', `/users/${me}/profile`, { token: myToken, body });
  assert.equal((await put({ nickname: ' 새 이름 ', interests: '산책, 국수' })).status, 200);
  const profile = await h.request(srv.baseUrl, 'GET', `/users/${me}/profile`, { token: myToken });
  assert.equal(profile.json.nickname, '새 이름');
  assert.equal(profile.json.interests, '산책, 국수');
  assert.equal('password_hash' in profile.json, false);

  const [[{ nickname }]] = await conn.query('SELECT nickname FROM users WHERE id = ?', [partner]);
  assert.equal((await put({ nickname })).status, 409);
  assert.equal((await put({ nickname: '  ' })).status, 400);
  assert.equal((await put({ nickname: '가'.repeat(31) })).status, 400);
});

test('지금 비밀번호가 맞을 때만 새 비밀번호로 바꾼다', async () => {
  await conn.query('UPDATE users SET password_hash = ? WHERE id = ?', [await bcrypt.hash('old-password', 4), me]);
  const put = (body) => h.request(srv.baseUrl, 'PUT', `/users/${me}/password`, { token: myToken, body });
  assert.equal((await put({ current: 'wrong', next: 'new-password' })).status, 403);
  assert.equal((await put({ current: 'old-password', next: 'short' })).status, 400);
  assert.equal((await put({ current: 'old-password', next: 'new-password' })).status, 200);
  const [[{ password_hash }]] = await conn.query('SELECT password_hash FROM users WHERE id = ?', [me]);
  assert.equal(await bcrypt.compare('new-password', password_hash), true);
});

test('쓰고 있던 DB에 적용하면 올렸던 사진이 대표 사진이 되고, 적용 전에는 서버가 시작하지 않는다', async () => {
  const migration = fs.readFileSync(path.join(__dirname, '..', 'migrations', '001-profile-photos.sql'), 'utf8');
  await conn.query('DROP TABLE profile_photos');
  await assert.rejects(h.startServer(5107), /001-profile-photos\.sql/);

  await conn.query("UPDATE users SET profile_image = 'assets/profile/x.png' WHERE id = ?", [me]);
  await conn.query(migration);
  await conn.query(migration);
  const [rows] = await conn.query('SELECT user_id, file, position FROM profile_photos');
  assert.deepEqual(rows.map((row) => ({ ...row })), [{ user_id: me, file: `${me}.png`, position: 0 }]);
});
