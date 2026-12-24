// 데이트 장소: 한국관광공사 TourAPI(KorService2)를 중계한다. 서비스 키는 서버에만 둔다
const express = require('express');

const BASE = process.env.TOUR_API_URL || 'https://apis.data.go.kr/B551011/KorService2';

// 앱에서 고를 수 있는 종류와, 종류마다 이름이 다른 소개 항목
const TYPES = {
  39: { hours: 'opentimefood', closed: 'restdatefood', tel: 'infocenterfood', menu: ['firstmenu', 'treatmenu'] }, // 음식점, 카페
  12: { hours: 'usetime', closed: 'restdate', tel: 'infocenter' }, // 관광지
  14: { hours: 'usetimeculture', closed: 'restdateculture', tel: 'infocenterculture', fee: 'usefee' }, // 문화시설
};

const DAY = 24 * 60 * 60 * 1000;
const CACHE_SIZE = 500;

// TourAPI 글에는 <br> 같은 태그와 HTML 엔티티가 섞여 있다
function plain(value) {
  const entities = { amp: '&', lt: '<', gt: '>', quot: '"', nbsp: ' ', '#39': "'" };
  return String(value ?? '')
    .replace(/<br\s*\/?>/gi, '\n')
    .replace(/<[^>]*>/g, '')
    .replace(/&(amp|lt|gt|quot|nbsp|#39);/g, (_, name) => entities[name])
    .replace(/[ \t]+/g, ' ')
    .replace(/\s*\n\s*/g, '\n')
    .trim();
}

const https = (url) => String(url || '').replace(/^http:\/\//, 'https://');

async function call(operation, params) {
  const url = new URL(`${BASE}/${operation}`);
  url.search = new URLSearchParams({
    MobileOS: 'ETC', MobileApp: 'daon', serviceKey: process.env.TOUR_API_KEY, _type: 'json', ...params,
  }).toString();
  const upstream = await fetch(url, { signal: AbortSignal.timeout(15000) });
  const { response } = await upstream.json();
  // 요청 한도를 넘기면 200과 함께 오류 코드가 온다
  if (response?.header?.resultCode !== '0000') {
    throw new Error(`TourAPI ${operation}: ${response?.header?.resultCode ?? upstream.status}`);
  }
  const item = response.body?.items?.item;
  return Array.isArray(item) ? item : item ? [item] : [];
}

const cache = new Map(); // 'contentId:종류' -> { at, detail }

// 장소 한 곳의 상세 정보. 없는 장소면 null
async function placeDetail(id, type) {
  // 종류가 틀린 요청의 결과가 올바른 요청에 섞이지 않게 종류까지 함께 기억한다
  const key = `${id}:${type}`;
  const saved = cache.get(key);
  if (saved && Date.now() - saved.at < DAY) return saved.detail;
  const fields = TYPES[type];
  const optional = (operation, params) => call(operation, params).catch((err) => {
    console.error('장소 상세 일부를 읽지 못함:', err.message);
    return null;
  });
  const [common, intro, images] = await Promise.all([
    call('detailCommon2', { contentId: id }),
    optional('detailIntro2', { contentId: id, contentTypeId: type }),
    optional('detailImage2', { contentId: id, imageYN: 'Y', numOfRows: '10' }),
  ]);
  const [item] = common;
  if (!item) return null;
  const about = intro?.[0] || {};
  const pick = (names) => plain([names || []].flat().map((name) => about[name]).find((value) => plain(value)));
  const detail = {
    id,
    type: Number(type),
    title: plain(item.title),
    address: plain([item.addr1, item.addr2].filter(Boolean).join(' ')),
    latitude: Number(item.mapy) || null,
    longitude: Number(item.mapx) || null,
    overview: plain(item.overview),
    hours: pick(fields.hours),
    closed: pick(fields.closed),
    menu: pick(fields.menu),
    fee: pick(fields.fee),
    tel: plain(item.tel) || pick(fields.tel),
    images: [...new Set([item.firstimage, ...(images || []).map((image) => image.originimgurl)]
      .filter(Boolean).map(https))],
  };
  // 일부만 읽었으면 다음에 다시 시도한다
  if (intro && images) {
    if (cache.size >= CACHE_SIZE) cache.delete(cache.keys().next().value);
    cache.set(key, { at: Date.now(), detail });
  }
  return detail;
}

// 요청에 담긴 장소 번호와 종류. 올바르지 않으면 null
function placeKey(id, type) {
  return /^\d{1,12}$/.test(String(id ?? '')) && TYPES[type] ? { id: String(id), type: String(type) } : null;
}

function placeRoutes({ requireAuth, limiter }) {
  const router = express.Router();

  router.use('/api/date-spots', limiter, requireAuth, (req, res, next) => (
    process.env.TOUR_API_KEY ? next() : res.status(503).json({ error: '장소 추천 설정이 없습니다.' })));

  // 가까운 순서의 장소 목록. 응답은 TourAPI XML 그대로다
  router.get('/api/date-spots', async (req, res) => {
    const lat = Number(req.query.lat);
    const lng = Number(req.query.lng);
    const rows = Math.min(Math.max(parseInt(req.query.rows, 10) || 10, 1), 100);
    const type = req.query.type ?? '39';
    if (!Number.isFinite(lat) || !Number.isFinite(lng) || Math.abs(lat) > 90 || Math.abs(lng) > 180 || !TYPES[type]) {
      return res.status(400).json({ error: '위치나 장소 종류가 올바르지 않습니다.' });
    }
    const url = new URL(`${BASE}/locationBasedList2`);
    url.search = new URLSearchParams({
      MobileOS: 'ETC', MobileApp: 'daon', mapX: String(lng), mapY: String(lat), radius: '5000', arrange: 'E',
      contentTypeId: String(type), serviceKey: process.env.TOUR_API_KEY, _type: 'xml', numOfRows: String(rows),
    }).toString();
    try {
      const upstream = await fetch(url, { signal: AbortSignal.timeout(15000) });
      const text = await upstream.text();
      return res.status(upstream.ok ? 200 : 502).type('application/xml').send(text);
    } catch (err) {
      console.error('장소 추천 중계 오류:', err.message);
      return res.status(502).json({ error: '장소 추천 요청에 실패했습니다.' });
    }
  });

  router.get('/api/date-spots/:id', async (req, res) => {
    const key = placeKey(req.params.id, req.query.type);
    if (!key) return res.status(400).json({ error: '장소가 올바르지 않습니다.' });
    try {
      const detail = await placeDetail(key.id, key.type);
      return detail ? res.json(detail) : res.status(404).json({ error: '장소 정보를 찾을 수 없어요.' });
    } catch (err) {
      console.error('장소 상세 중계 오류:', err.message);
      return res.status(502).json({ error: '장소 정보를 불러오지 못했습니다.' });
    }
  });

  return router;
}

module.exports = { placeRoutes, placeDetail, placeKey };
