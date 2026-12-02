USE panelo;

SET GLOBAL local_infile=1;

CREATE TEMPORARY TABLE IF NOT EXISTS tmp_users (
  username VARCHAR(40), email VARCHAR(120), password_hash VARCHAR(255),
  role_id TINYINT, birth_date DATE, is_active BOOLEAN
);

LOAD DATA LOCAL INFILE '/tmp/panelo_load/users.csv'
INTO TABLE tmp_users
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
(username,email,password_hash,role_id,birth_date,is_active);

INSERT IGNORE INTO users(username,email,password_hash,role_id,birth_date,is_active)
SELECT username,email,password_hash,role_id,birth_date,is_active FROM tmp_users;

LOAD DATA LOCAL INFILE '/tmp/panelo_load/logs.csv'
INTO TABLE reading_logs
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
(user_id,series_id,@chapter_id,log_type,logged_at,note)
SET chapter_id=NULLIF(@chapter_id,'');

LOAD DATA LOCAL INFILE '/tmp/panelo_load/reviews.csv'
INTO TABLE reviews
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
(user_id,series_id,rating,comment,created_at);

SELECT COUNT(*) AS reading_log_count FROM reading_logs;
SELECT COUNT(*) AS review_count FROM reviews;
