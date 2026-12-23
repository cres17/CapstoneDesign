-- 채팅에 공유한 장소. 글만 있는 메시지는 NULL이다.
-- 이미 적용한 DB에서 다시 실행하면 'Duplicate column name' 오류가 나고 바뀌는 것은 없다.
ALTER TABLE chat_messages ADD COLUMN place JSON NULL AFTER message;
