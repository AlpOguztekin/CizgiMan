USE panelo;

-- Fast bulk insert example: insert 10,000 synthetic logs in one statement.
-- Use for small demo batches; the 250k procedure is separate and intentionally not run.
INSERT INTO reading_logs(user_id,series_id,chapter_id,log_type,logged_at,note)
WITH RECURSIVE numbers AS (
  SELECT 1 n
  UNION ALL
  SELECT n+1 FROM numbers WHERE n<10000
)
SELECT 1+(n MOD 3),1+(n MOD 4),
 CASE n MOD 4 WHEN 1 THEN 1+(n MOD 5) ELSE NULL END,
 CASE n MOD 4 WHEN 0 THEN 'started' WHEN 1 THEN 'read_chapter' WHEN 2 THEN 'finished' ELSE 'dropped' END,
 TIMESTAMP(DATE_SUB(CURDATE(),INTERVAL (n MOD 365) DAY),SEC_TO_TIME(n MOD 86400)),
 'Batch sample'
FROM numbers;
