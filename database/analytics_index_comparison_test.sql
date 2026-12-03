USE panelo;

SELECT '=== START: TARGETED FK/INDEX REMOVAL ===' AS measurement;
ALTER TABLE reading_logs DROP FOREIGN KEY fk_rl_series;
ALTER TABLE reviews DROP FOREIGN KEY fk_rev_series;
ALTER TABLE series DROP FOREIGN KEY fk_series_school;

DROP INDEX idx_rl_series_time ON reading_logs;
DROP INDEX idx_rev_series ON reviews;
DROP INDEX idx_series_school ON series;

SELECT '=== INDEX-FREE TARGETS ===' AS measurement;
SHOW INDEX FROM reading_logs;
SHOW INDEX FROM reviews;
SHOW INDEX FROM series;

EXPLAIN ANALYZE
SELECT s.series_id, s.title, cs.name AS school_name, COUNT(*) AS log_count
FROM reading_logs rl JOIN series s ON s.series_id=rl.series_id JOIN comic_schools cs ON cs.school_id=s.school_id
GROUP BY s.series_id,s.title,cs.name ORDER BY log_count DESC LIMIT 10;

EXPLAIN ANALYZE
SELECT s.title, cs.name AS school_name, ROUND(AVG(r.rating),2) AS avg_rating
FROM series s JOIN comic_schools cs ON cs.school_id=s.school_id JOIN reviews r ON r.series_id=s.series_id
GROUP BY s.series_id,s.title,cs.school_id,cs.name
HAVING AVG(r.rating) > (
  SELECT AVG(r2.rating) FROM series s2 JOIN reviews r2 ON r2.series_id=s2.series_id
  WHERE s2.school_id=cs.school_id
)
ORDER BY avg_rating DESC;

EXPLAIN ANALYZE
SELECT user_id,genre_name,genre_log_count FROM (
  SELECT rl.user_id,g.name AS genre_name,COUNT(*) AS genre_log_count,
         RANK() OVER(PARTITION BY rl.user_id ORDER BY COUNT(*) DESC) AS ranking
  FROM reading_logs rl JOIN series_genres sg ON sg.series_id=rl.series_id JOIN genres g ON g.genre_id=sg.genre_id
  GROUP BY rl.user_id,g.genre_id,g.name
) ranked WHERE ranking=1;

EXPLAIN ANALYZE
SELECT p.name,COUNT(*) AS review_count,ROUND(AVG(r.rating),2) AS avg_rating
FROM reviews r JOIN series s ON s.series_id=r.series_id JOIN publishers p ON p.publisher_id=s.publisher_id
GROUP BY p.publisher_id,p.name HAVING COUNT(*) >= 100 ORDER BY avg_rating DESC;

EXPLAIN ANALYZE
WITH monthly AS (
  SELECT cs.school_id,cs.name AS school_name,DATE_FORMAT(rl.logged_at,'%Y-%m') AS month,COUNT(*) AS log_count
  FROM reading_logs rl JOIN series s ON s.series_id=rl.series_id JOIN comic_schools cs ON cs.school_id=s.school_id
  GROUP BY cs.school_id,cs.name,DATE_FORMAT(rl.logged_at,'%Y-%m')
)
SELECT school_name,month,log_count,
       LAG(log_count) OVER(PARTITION BY school_id ORDER BY month) AS previous_month,
       log_count-LAG(log_count) OVER(PARTITION BY school_id ORDER BY month) AS monthly_change
FROM monthly ORDER BY school_name,month;

CREATE INDEX idx_rl_series_time ON reading_logs(series_id,logged_at);
CREATE INDEX idx_rev_series ON reviews(series_id);
CREATE INDEX idx_series_school ON series(school_id);

ALTER TABLE reading_logs ADD CONSTRAINT fk_rl_series
  FOREIGN KEY(series_id) REFERENCES series(series_id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE reviews ADD CONSTRAINT fk_rev_series
  FOREIGN KEY(series_id) REFERENCES series(series_id) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE series ADD CONSTRAINT fk_series_school
  FOREIGN KEY(school_id) REFERENCES comic_schools(school_id) ON DELETE RESTRICT ON UPDATE CASCADE;

SELECT '=== INDEXES AND FOREIGN KEYS RESTORED ===' AS measurement;
SHOW INDEX FROM reading_logs;
SHOW INDEX FROM reviews;
SHOW INDEX FROM series;
