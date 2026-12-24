// 프로필 사진 여러 장: 올리기, 지우기, 대표 사진 고르기, 권한을 확인하고 보여 주기
const crypto = require('crypto');
const express = require('express');
const fs = require('fs');
const multer = require('multer');
const path = require('path');

const MAX_PHOTOS = 6;

// MIME 헤더는 클라이언트가 정하므로 파일 앞부분으로 실제 형식을 확인한다
function imageExtension(file) {
  const head = Buffer.alloc(12);
  const fd = fs.openSync(file, 'r');
  fs.readSync(fd, head, 0, 12, 0);
  fs.closeSync(fd);
  if (head.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) return 'png';
  if (head[0] === 0xff && head[1] === 0xd8 && head[2] === 0xff) return 'jpg';
  if (head.subarray(0, 4).toString('latin1') === 'RIFF' && head.subarray(8, 12).toString('latin1') === 'WEBP') return 'webp';
  return null;
}

module.exports = function photoRoutes({ db, dir, requireAuth, requireSelf, uploadLimiter, partnerStep }) {
  const router = express.Router();
  const upload = multer({
    storage: multer.diskStorage({
      destination: dir,
      // 임시 이름으로 받고, 형식을 확인한 뒤 이름을 바꾼다
      filename: (req, file, cb) => cb(null, `upload-${Date.now()}-${crypto.randomBytes(8).toString('hex')}.tmp`),
    }),
    limits: { fileSize: 5 * 1024 * 1024, files: 1, fields: 5 },
    fileFilter: (req, file, cb) => cb(null, ['image/png', 'image/jpeg', 'image/webp'].includes(file.mimetype)),
  });

  const remove = (file) => fs.rmSync(path.join(dir, path.basename(file)), { force: true });

  async function photosOf(userId, conn = db) {
    const [rows] = await conn.query(
      'SELECT id, file, position FROM profile_photos WHERE user_id = ? ORDER BY position, id', [userId]);
    return rows;
  }

  // 받은 파일을 확인해 저장할 이름으로 바꾼다. 이미지가 아니면 지우고 null
  function accept(req) {
    if (!req.file) return null;
    const extension = imageExtension(req.file.path);
    if (!extension) {
      fs.rmSync(req.file.path, { force: true });
      return null;
    }
    const file = `${req.user.id}-${crypto.randomBytes(8).toString('hex')}.${extension}`;
    fs.renameSync(req.file.path, path.join(dir, file));
    return file;
  }
  const notImage = (res) => res.status(400).json({ error: 'PNG, JPEG, WebP 이미지(5MB 이하)를 올려주세요.' });

  // 본인이거나, 두 사람 모두 동의해 사진 공개(2단계) 이상인 상대만 볼 수 있다
  async function canSee(req, userId) {
    return userId === req.user.id || (await partnerStep(req.user.id, userId)) >= 2;
  }

  router.param('userId', (req, res, next, id) => (
    /^\d{1,10}$/.test(id) ? next() : res.status(400).json({ error: '잘못된 요청' })));

  // 같은 계정의 요청이 겹쳐도 사진 수를 지키도록 사용자 행을 잠그고 action을 한다
  async function withUserLock(userId, action) {
    const conn = await db.getConnection();
    try {
      await conn.beginTransaction();
      await conn.query('SELECT id FROM users WHERE id = ? FOR UPDATE', [userId]);
      const result = await action(conn);
      await conn.commit();
      return result;
    } catch (err) {
      await conn.rollback();
      throw err;
    } finally {
      conn.release();
    }
  }

  const handle = (name, action) => async (req, res) => {
    try {
      await action(req, res);
    } catch (err) {
      console.error(`${name} 오류:`, err);
      if (!res.headersSent) res.status(500).json({ error: '서버 오류' });
    }
  };

  function send(res, file) {
    res.set('Cache-Control', 'private, no-store');
    res.sendFile(path.join(dir, path.basename(file)), (err) => {
      if (err && !res.headersSent) res.status(404).send('이미지 없음');
    });
  }

  router.get('/users/:userId/photos', requireAuth, handle('사진 목록', async (req, res) => {
    const userId = Number(req.params.userId);
    if (!(await canSee(req, userId))) return res.status(403).json({ error: '사진 공개 전입니다.' });
    return res.json({ photos: (await photosOf(userId)).map((photo) => photo.id), max: MAX_PHOTOS });
  }));

  router.get('/users/:userId/photos/:photoId', requireAuth, handle('사진 보기', async (req, res) => {
    const userId = Number(req.params.userId);
    if (!(await canSee(req, userId))) return res.status(403).send('사진 공개 전입니다');
    const photo = (await photosOf(userId)).find((item) => item.id === Number(req.params.photoId));
    return photo ? send(res, photo.file) : res.status(404).send('이미지 없음');
  }));

  router.post('/users/:userId/photos', uploadLimiter, requireAuth, requireSelf, upload.single('photo'),
    handle('사진 추가', async (req, res) => {
      const file = accept(req);
      if (!file) return notImage(res);
      let id = null;
      try {
        id = await withUserLock(req.user.id, async (conn) => {
          const [[{ count, next }]] = await conn.query(
            'SELECT COUNT(*) AS count, COALESCE(MAX(position) + 1, 0) AS next FROM profile_photos WHERE user_id = ?',
            [req.user.id]);
          if (count >= MAX_PHOTOS) return null;
          const [result] = await conn.query(
            'INSERT INTO profile_photos (user_id, file, position) VALUES (?, ?, ?)', [req.user.id, file, next]);
          return result.insertId;
        });
      } finally {
        if (id === null) remove(file);
      }
      return id === null
        ? res.status(409).json({ error: `사진은 ${MAX_PHOTOS}장까지 올릴 수 있어요.` })
        : res.status(201).json({ id });
    }));

  router.delete('/users/:userId/photos/:photoId', requireAuth, requireSelf, handle('사진 삭제', async (req, res) => {
    const { photo, isLast } = await withUserLock(req.user.id, async (conn) => {
      const photos = await photosOf(req.user.id, conn);
      const photo = photos.find((item) => item.id === Number(req.params.photoId));
      // 서로 사진을 공개한 상대에게 빈 프로필이 보이지 않게 한 장은 남긴다
      const isLast = photos.length === 1;
      if (photo && !isLast) await conn.query('DELETE FROM profile_photos WHERE id = ?', [photo.id]);
      return { photo, isLast };
    });
    if (!photo) return res.status(404).json({ error: '사진을 찾을 수 없습니다.' });
    if (isLast) return res.status(409).json({ error: '사진은 한 장 이상 있어야 해요.' });
    remove(photo.file);
    return res.json({ success: true });
  }));

  router.put('/users/:userId/photos/main', requireAuth, requireSelf, handle('대표 사진', async (req, res) => {
    const photos = await photosOf(req.user.id);
    const photo = photos.find((item) => item.id === Number(req.body?.photoId));
    if (!photo) return res.status(404).json({ error: '사진을 찾을 수 없습니다.' });
    await db.query('UPDATE profile_photos SET position = ? WHERE id = ?', [photos[0].position - 1, photo.id]);
    return res.json({ success: true });
  }));

  // 가입할 때 쓰는 대표 사진 한 장. 이미 있으면 바꾼다
  router.post('/upload-profile-image', uploadLimiter, requireAuth, upload.single('profile_image'),
    handle('프로필 사진 올리기', async (req, res) => {
      const file = accept(req);
      if (!file) return notImage(res);
      const [main] = await photosOf(req.user.id);
      if (main) {
        await db.query('UPDATE profile_photos SET file = ? WHERE id = ?', [file, main.id]);
        remove(main.file);
      } else {
        await db.query('INSERT INTO profile_photos (user_id, file, position) VALUES (?, ?, 0)', [req.user.id, file]);
      }
      return res.json({ message: '이미지 업로드 성공' });
    }));

  // 대표 사진
  router.get('/user-profile/:userId', requireAuth, handle('대표 사진 보기', async (req, res) => {
    const userId = Number(req.params.userId);
    if (!(await canSee(req, userId))) return res.status(403).send('사진 공개 전입니다');
    const [main] = await photosOf(userId);
    return main ? send(res, main.file) : res.status(404).send('이미지 없음');
  }));

  return { router, photosOf, remove };
};
