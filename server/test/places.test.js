// 데이트 장소 중계와 채팅 공유. TourAPI 대신 가짜 서버를 띄운다
const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const h = require('./helpers');

let conn; let srv; let tour; let calls; let failing;
let alice; let bob; let carol; let room; let aliceToken;

const DETAIL = {
  detailCommon2: {
    title: '성수 &amp; 식당', addr1: '서울특별시 성동구 서울숲길 00', addr2: '1층', mapx: '127.04', mapy: '37.54', tel: '',
    overview: '제철 나물을 내는 곳이다.<br />\n<b>자리</b>가 여덟 개다.', firstimage: 'http://tong.visitkorea.or.kr/a.jpg',
  },
  detailIntro2: { opentimefood: '11:30~21:00', restdatefood: '월요일', firstmenu: '', treatmenu: '솥밥', infocenterfood: '02-000-0000' },
  detailImage2: [{ originimgurl: 'http://tong.visitkorea.or.kr/a.jpg' }, { originimgurl: 'http://tong.visitkorea.or.kr/b.jpg' }],
};

before(async () => {
  tour = http.createServer((req, res) => {
    const url = new URL(req.url, 'http://tour');
    const operation = url.pathname.split('/').pop();
    calls.push({ operation, query: Object.fromEntries(url.searchParams) });
    if (operation === 'locationBasedList2') return res.end('<response><header><resultCode>0000</resultCode></header></response>');
    const item = url.searchParams.get('contentId') === '404' ? undefined : DETAIL[operation];
    const resultCode = failing.has(operation) ? '0022' : '0000';
    return res.end(JSON.stringify({ response: { header: { resultCode }, body: { items: item ? { item } : '' } } }));
  });
  await new Promise((resolve) => tour.listen(0, '127.0.0.1', resolve));
  calls = [];
  failing = new Set();
  conn = await h.connectDb();
  await h.resetDb(conn);
  alice = await h.createUser(conn, 'alice', '여성');
  bob = await h.createUser(conn, 'bob');
  carol = await h.createUser(conn, 'carol', '여성');
  aliceToken = h.tokenFor(alice);
  room = (await conn.query('INSERT INTO chat_rooms (user1_id, user2_id) VALUES (?, ?)', [alice, bob]))[0].insertId;
  srv = await h.startServer(5108, { TOUR_API_KEY: 'key', TOUR_API_URL: `http://127.0.0.1:${tour.address().port}` });
});
beforeEach(() => { calls = []; failing = new Set(); });
after(async () => {
  await h.stopServer(srv);
  await conn.end();
  tour.close();
});

const get = (url, token = aliceToken) => h.request(srv.baseUrl, 'GET', url, { token });
const share = (body, token = aliceToken, target = room) => (
  h.request(srv.baseUrl, 'POST', `/chat-rooms/${target}/places`, { token, body }));

test('고른 종류를 가까운 순서로 요청하고 알 수 없는 종류는 받지 않는다', async () => {
  assert.equal((await get('/api/date-spots?lat=37.5&lng=127&rows=500&type=14')).status, 200);
  const { contentTypeId, arrange, numOfRows, mapX, mapY } = calls[0].query;
  assert.deepEqual({ contentTypeId, arrange, numOfRows, mapX, mapY },
    { contentTypeId: '14', arrange: 'E', numOfRows: '100', mapX: '127', mapY: '37.5' });
  // 종류를 보내지 않는 예전 앱은 음식점을 받는다
  await get('/api/date-spots?lat=37.5&lng=127');
  assert.equal(calls[1].query.contentTypeId, '39');
  assert.equal((await get('/api/date-spots?lat=37.5&lng=127&type=32')).status, 400);
  assert.equal(calls.length, 2);
});

test('상세 정보를 글로 정리해 돌려주고 다음에는 다시 요청하지 않는다', async () => {
  const { status, json } = await get('/api/date-spots/100?type=39');
  assert.equal(status, 200);
  assert.deepEqual(json, {
    id: '100', type: 39, title: '성수 & 식당', address: '서울특별시 성동구 서울숲길 00 1층',
    latitude: 37.54, longitude: 127.04, overview: '제철 나물을 내는 곳이다.\n자리가 여덟 개다.',
    hours: '11:30~21:00', closed: '월요일', menu: '솥밥', fee: '', tel: '02-000-0000',
    images: ['https://tong.visitkorea.or.kr/a.jpg', 'https://tong.visitkorea.or.kr/b.jpg'],
  });
  assert.equal(calls.length, 3);
  await get('/api/date-spots/100?type=39');
  assert.equal(calls.length, 3);
});

test('종류를 틀리게 요청한 결과가 올바른 요청에 섞이지 않는다', async () => {
  assert.equal((await get('/api/date-spots/103?type=12')).json.hours, '');
  assert.equal((await get('/api/date-spots/103?type=39')).json.hours, '11:30~21:00');
});

test('소개나 사진을 못 읽어도 나머지를 보여 주고, 다음에 다시 시도한다', async () => {
  failing = new Set(['detailIntro2', 'detailImage2']);
  const partial = await get('/api/date-spots/101?type=39');
  assert.equal(partial.status, 200);
  assert.equal(partial.json.hours, '');
  assert.deepEqual(partial.json.images, ['https://tong.visitkorea.or.kr/a.jpg']);
  failing = new Set();
  assert.equal((await get('/api/date-spots/101?type=39')).json.hours, '11:30~21:00');

  failing = new Set(['detailCommon2']);
  assert.equal((await get('/api/date-spots/102?type=39')).status, 502);
  assert.equal((await get('/api/date-spots/404?type=39')).status, 502);
  failing = new Set();
  assert.equal((await get('/api/date-spots/404?type=39')).status, 404);
  assert.equal((await get('/api/date-spots/..%2Fadmin?type=39')).status, 400);
});

test('장소를 공유하면 상대가 바로 받고, 목록에도 남는다', async () => {
  const socket = await h.connectSocket(srv.baseUrl, h.tokenFor(bob));
  try {
    socket.emit('joinRoom', room);
    await h.sleep(200);
    const received = [];
    socket.on('receiveMessage', (message) => received.push(message));
    // 앱이 제목이나 사진을 함께 보내도 쓰지 않는다
    const res = await share({ id: '100', type: 39, message: ' 여기 어때요? ', title: '가짜', image: 'https://tracker.example/x.png' });
    assert.equal(res.status, 201);
    await h.sleep(200);
    assert.deepEqual(received.map((message) => message.message), ['장소를 공유했어요: 성수 & 식당', '여기 어때요?']);
    const place = {
      id: '100', type: 39, title: '성수 & 식당', address: '서울특별시 성동구 서울숲길 00 1층',
      latitude: 37.54, longitude: 127.04, image: 'https://tong.visitkorea.or.kr/a.jpg',
    };
    assert.deepEqual(received[0].place, place);
    assert.equal(received[1].place, null);

    const { messages } = (await get(`/chat-messages/${room}`)).json;
    assert.deepEqual(messages.map((message) => message.id), received.map((message) => message.id));
    assert.deepEqual(messages[0].place, place);
    assert.equal((await get(`/chat-rooms/${alice}`)).json.rooms[0].last_message, '여기 어때요?');
  } finally {
    socket.close();
  }
});

test('참여하지 않은 방이나 확인할 수 없는 장소는 공유하지 않는다', async () => {
  const count = async () => (await conn.query('SELECT COUNT(*) AS n FROM chat_messages'))[0][0].n;
  const before = await count();
  assert.equal((await share({ id: '100', type: 39 }, h.tokenFor(carol))).status, 403);
  assert.equal((await share({ id: '1; DROP', type: 39 })).status, 400);
  assert.equal((await share({ id: '100', type: 99 })).status, 400);
  assert.equal((await share({ id: '404', type: 39 })).status, 502);
  assert.equal(await count(), before);
});
