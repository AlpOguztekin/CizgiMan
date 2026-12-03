USE panelo;

-- Index impact for user reading history
EXPLAIN ANALYZE
SELECT user_id, logged_at, series_id
FROM reading_logs
WHERE user_id BETWEEN 10 AND 200
ORDER BY logged_at DESC
LIMIT 100;

-- Three-table join analytics
EXPLAIN ANALYZE
SELECT cs.name, s.title, COUNT(rl.log_id) AS log_count
FROM comic_schools cs
JOIN series s ON s.school_id=cs.school_id
JOIN reading_logs rl ON rl.series_id=s.series_id
GROUP BY cs.school_id,cs.name,s.series_id,s.title
ORDER BY log_count DESC
LIMIT 25;

-- Multi-table review analysis
EXPLAIN ANALYZE
SELECT p.name,COUNT(r.review_id),ROUND(AVG(r.rating),2)
FROM publishers p
JOIN series s ON s.publisher_id=p.publisher_id
JOIN reviews r ON r.series_id=s.series_id
GROUP BY p.publisher_id,p.name
HAVING COUNT(r.review_id)>=3;

-- Window ranking query
EXPLAIN ANALYZE
SELECT * FROM (
 SELECT rl.user_id,g.name genre_name,COUNT(*) log_count,
 RANK() OVER(PARTITION BY rl.user_id ORDER BY COUNT(*) DESC) ranking
 FROM reading_logs rl
 JOIN series_genres sg ON sg.series_id=rl.series_id
 JOIN genres g ON g.genre_id=sg.genre_id
 GROUP BY rl.user_id,g.genre_id,g.name
) x WHERE ranking<=3;

-- Monthly trend query
EXPLAIN ANALYZE
WITH monthly AS (
 SELECT cs.school_id,cs.name school_name,
        DATE_FORMAT(rl.logged_at,'%Y-%m') month_key,COUNT(*) log_count
 FROM reading_logs rl
 JOIN series s ON s.series_id=rl.series_id
 JOIN comic_schools cs ON cs.school_id=s.school_id
 GROUP BY cs.school_id,cs.name,DATE_FORMAT(rl.logged_at,'%Y-%m')
)
SELECT school_name,month_key,log_count,
       LAG(log_count) OVER(PARTITION BY school_id ORDER BY month_key)
FROM monthly ORDER BY school_name,month_key;
