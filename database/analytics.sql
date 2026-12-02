USE panelo;

-- 1. Ekol bazında en çok okuma kaydı olan seriler
SELECT s.series_id, s.title, cs.name AS school_name, COUNT(*) AS log_count
FROM reading_logs rl
JOIN series s ON s.series_id=rl.series_id
JOIN comic_schools cs ON cs.school_id=s.school_id
GROUP BY s.series_id,s.title,cs.name
ORDER BY log_count DESC LIMIT 10;

-- 2. Ekol ortalamasının üstündeki seriler
SELECT s.title, ROUND(AVG(r.rating),2) AS avg_rating
FROM series s JOIN reviews r ON r.series_id=s.series_id
GROUP BY s.series_id,s.title
HAVING AVG(r.rating) > (SELECT AVG(r2.rating) FROM reviews r2)
ORDER BY avg_rating DESC;

-- 3. Kullanıcıların türlerine göre en yüksek kayıt sıralaması
SELECT user_id,genre_name,genre_log_count
FROM (
  SELECT rl.user_id,g.name AS genre_name,COUNT(*) AS genre_log_count,
         RANK() OVER(PARTITION BY rl.user_id ORDER BY COUNT(*) DESC) AS ranking
  FROM reading_logs rl
  JOIN series_genres sg ON sg.series_id=rl.series_id
  JOIN genres g ON g.genre_id=sg.genre_id
  GROUP BY rl.user_id,g.genre_id,g.name
) ranked WHERE ranking=1;

-- 4. En az 100 yorum alan yayınevleri
SELECT p.name,COUNT(*) AS review_count,ROUND(AVG(r.rating),2) AS avg_rating
FROM reviews r
JOIN series s ON s.series_id=r.series_id
JOIN publishers p ON p.publisher_id=s.publisher_id
GROUP BY p.publisher_id,p.name
HAVING COUNT(*) >= 100
ORDER BY avg_rating DESC;

-- 5. Aylık okuma trendi ve önceki aya göre değişim
WITH monthly AS (
  SELECT DATE_FORMAT(logged_at,'%Y-%m') AS month,COUNT(*) AS log_count
  FROM reading_logs GROUP BY DATE_FORMAT(logged_at,'%Y-%m')
)
SELECT month,log_count,
       LAG(log_count) OVER(ORDER BY month) AS previous_month,
       log_count-LAG(log_count) OVER(ORDER BY month) AS monthly_change
FROM monthly ORDER BY month;
