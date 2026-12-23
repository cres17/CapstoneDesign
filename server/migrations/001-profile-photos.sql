-- 프로필 사진을 여러 장 저장한다. 이미 올린 사진 한 장은 대표 사진으로 옮긴다.
-- 여러 번 실행해도 결과가 같다.
CREATE TABLE IF NOT EXISTS profile_photos (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  file VARCHAR(255) NOT NULL,             -- assets/profile 안의 파일 이름
  position INT NOT NULL,                  -- 작은 순서로 보여 주고 첫 장이 대표 사진이다
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_photo_order (user_id, position),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) DEFAULT CHARSET = utf8mb4;

INSERT INTO profile_photos (user_id, file, position)
SELECT u.id, CONCAT(u.id, '.png'), 0
FROM users u
WHERE u.profile_image IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM profile_photos p WHERE p.user_id = u.id);
