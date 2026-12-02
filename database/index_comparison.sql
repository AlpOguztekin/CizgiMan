USE panelo;

SELECT 'BEFORE: indexed reading_logs' AS measurement;
EXPLAIN ANALYZE
SELECT user_id,series_id,logged_at
FROM reading_logs
WHERE user_id BETWEEN 100 AND 5000
ORDER BY logged_at DESC
LIMIT 100;

ALTER TABLE reading_logs DROP INDEX idx_rl_user_time;

SELECT 'AFTER: index idx_rl_user_time removed' AS measurement;
EXPLAIN ANALYZE
SELECT user_id,series_id,logged_at
FROM reading_logs
WHERE user_id BETWEEN 100 AND 5000
ORDER BY logged_at DESC
LIMIT 100;

ALTER TABLE reading_logs ADD INDEX idx_rl_user_time(user_id,logged_at);

SELECT 'AFTER: index idx_rl_user_time restored' AS measurement;
EXPLAIN ANALYZE
SELECT user_id,series_id,logged_at
FROM reading_logs
WHERE user_id BETWEEN 100 AND 5000
ORDER BY logged_at DESC
LIMIT 100;

SELECT 'SERIES-TIME COMPARISON' AS measurement;
EXPLAIN ANALYZE
SELECT series_id,logged_at
FROM reading_logs
WHERE series_id=1
ORDER BY logged_at DESC
LIMIT 100;
