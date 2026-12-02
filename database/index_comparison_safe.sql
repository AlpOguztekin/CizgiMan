USE panelo;

CREATE INDEX idx_benchmark_user ON reading_logs(user_id,logged_at);

SELECT 'BEFORE_DROP: benchmark index present' AS measurement;
EXPLAIN ANALYZE
SELECT user_id,series_id,logged_at
FROM reading_logs
WHERE user_id BETWEEN 100 AND 5000
ORDER BY logged_at DESC
LIMIT 100;

DROP INDEX idx_benchmark_user ON reading_logs;

SELECT 'AFTER_DROP: benchmark index removed' AS measurement;
EXPLAIN ANALYZE
SELECT user_id,series_id,logged_at
FROM reading_logs
WHERE user_id BETWEEN 100 AND 5000
ORDER BY logged_at DESC
LIMIT 100;

CREATE INDEX idx_benchmark_user ON reading_logs(user_id,logged_at);

SELECT 'AFTER_CREATE: benchmark index restored' AS measurement;
EXPLAIN ANALYZE
SELECT user_id,series_id,logged_at
FROM reading_logs
WHERE user_id BETWEEN 100 AND 5000
ORDER BY logged_at DESC
LIMIT 100;
