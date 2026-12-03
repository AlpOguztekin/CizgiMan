USE panelo;

SET SESSION cte_max_recursion_depth = 10000;

-- Fast bulk insert example: insert 10,000 synthetic logs in one statement.
INSERT INTO reading_logs (user_id, series_id, chapter_id, log_type, logged_at, note)
WITH RECURSIVE numbers AS (
  SELECT 1 AS n
  UNION ALL
  SELECT n + 1 FROM numbers WHERE n < 10000
),
series_chapters AS (
  SELECT series_id, MIN(chapter_id) AS first_chapter_id
  FROM chapters
  GROUP BY series_id
),
valid_series AS (
  SELECT series_id, first_chapter_id,
         ROW_NUMBER() OVER (ORDER BY series_id) AS rn,
         COUNT(*) OVER () AS cnt
  FROM series_chapters
),
valid_users AS (
  SELECT user_id,
         ROW_NUMBER() OVER (ORDER BY user_id) AS rn,
         COUNT(*) OVER () AS cnt
  FROM (SELECT user_id FROM users ORDER BY user_id LIMIT 10) u
)
SELECT
  vu.user_id,
  vs.series_id,
  CASE nums.n MOD 4 WHEN 1 THEN vs.first_chapter_id ELSE NULL END AS chapter_id,
  CASE nums.n MOD 4
    WHEN 0 THEN 'started'
    WHEN 1 THEN 'read_chapter'
    WHEN 2 THEN 'finished'
    ELSE 'dropped'
  END AS log_type,
  TIMESTAMP(DATE_SUB(CURDATE(), INTERVAL (nums.n MOD 365) DAY), SEC_TO_TIME(nums.n MOD 86400)) AS logged_at,
  'Batch sample' AS note
FROM numbers nums
JOIN valid_users vu ON vu.rn = 1 + (nums.n MOD vu.cnt)
JOIN valid_series vs ON vs.rn = 1 + (nums.n MOD vs.cnt);
