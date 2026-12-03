USE panelo;

-- 1. Ekol bazında en çok okuma kaydı olan seriler
SELECT s.series_id, s.title, cs.name AS school_name, COUNT(*) AS log_count
FROM reading_logs rl
JOIN series s ON s.series_id=rl.series_id
JOIN comic_schools cs ON cs.school_id=s.school_id
GROUP BY s.series_id,s.title,cs.name
ORDER BY log_count DESC LIMIT 10;

-- 2. Ekol ortalamasının üstündeki seriler
SELECT s.title, cs.name AS school_name, ROUND(AVG(r.rating),2) AS avg_rating
FROM series s
JOIN comic_schools cs ON cs.school_id=s.school_id
JOIN reviews r ON r.series_id=s.series_id
GROUP BY s.series_id,s.title,cs.school_id,cs.name
HAVING AVG(r.rating) > (
  SELECT AVG(r2.rating)
  FROM series s2 JOIN reviews r2 ON r2.series_id=s2.series_id
  WHERE s2.school_id=cs.school_id
)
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

-- 5. Ekol bazında aylık okuma trendi ve önceki aya göre değişim
WITH monthly AS (
  SELECT cs.school_id,cs.name AS school_name,
         DATE_FORMAT(rl.logged_at,'%Y-%m') AS month,COUNT(*) AS log_count
  FROM reading_logs rl
  JOIN series s ON s.series_id=rl.series_id
  JOIN comic_schools cs ON cs.school_id=s.school_id
  GROUP BY cs.school_id,cs.name,DATE_FORMAT(rl.logged_at,'%Y-%m')
)
SELECT school_name,month,log_count,
       LAG(log_count) OVER(PARTITION BY school_id ORDER BY month) AS previous_month,
       log_count-LAG(log_count) OVER(PARTITION BY school_id ORDER BY month) AS monthly_change
FROM monthly ORDER BY school_name,month;

-- INDEXSIZ PLANLARI (DEMO)
-- Asagidaki EXPLAIN ANALYZE sorgularini tek tek calistirmak icin baslarindaki
-- "-- " yorum isaretlerini kaldirin. IGNORE INDEX indeksi silmez; sadece
-- belirtilen sorguda hedef indeksi optimizer'a kullandirtmaz. PRIMARY KEY ve
-- burada adi gecmeyen diger indeksler kullanilabilir durumda kalir.
-- Indeksli plani gormek icin yukaridaki sorguyu EXPLAIN ANALYZE ile calistirin.

-- 1. Ekol bazinda en cok okuma kaydi olan seriler
-- EXPLAIN ANALYZE
-- SELECT s.series_id, s.title, cs.name AS school_name, COUNT(*) AS log_count
-- FROM reading_logs rl IGNORE INDEX (idx_rl_series_time, idx_rl_user_time, idx_benchmark_user)
-- JOIN series s ON s.series_id=rl.series_id
-- JOIN comic_schools cs ON cs.school_id=s.school_id
-- GROUP BY s.series_id,s.title,cs.name
-- ORDER BY log_count DESC LIMIT 10;

-- 2. Ekol ortalamasinin ustundeki seriler
-- EXPLAIN ANALYZE
-- SELECT s.title, cs.name AS school_name, ROUND(AVG(r.rating),2) AS avg_rating
-- FROM series s IGNORE INDEX (idx_series_school)
-- JOIN comic_schools cs ON cs.school_id=s.school_id
-- JOIN reviews r IGNORE INDEX (idx_rev_series) ON r.series_id=s.series_id
-- GROUP BY s.series_id,s.title,cs.school_id,cs.name
-- HAVING AVG(r.rating) > (
--   SELECT AVG(r2.rating)
--   FROM series s2 IGNORE INDEX (idx_series_school)
--   JOIN reviews r2 IGNORE INDEX (idx_rev_series) ON r2.series_id=s2.series_id
--   WHERE s2.school_id=cs.school_id
-- )
-- ORDER BY avg_rating DESC;

-- 3. Kullanici turlerine gore en yuksek okuma kaydi siralamasi
-- EXPLAIN ANALYZE
-- SELECT user_id,genre_name,genre_log_count
-- FROM (
--   SELECT rl.user_id,g.name AS genre_name,COUNT(*) AS genre_log_count,
--          RANK() OVER(PARTITION BY rl.user_id ORDER BY COUNT(*) DESC) AS ranking
--   FROM reading_logs rl IGNORE INDEX (idx_rl_series_time, idx_rl_user_time, idx_benchmark_user)
--   JOIN series_genres sg ON sg.series_id=rl.series_id
--   JOIN genres g ON g.genre_id=sg.genre_id
--   GROUP BY rl.user_id,g.genre_id,g.name
-- ) ranked WHERE ranking=1;

-- 4. En az 100 yorum alan yayinevleri
-- EXPLAIN ANALYZE
-- SELECT p.name,COUNT(*) AS review_count,ROUND(AVG(r.rating),2) AS avg_rating
-- FROM reviews r IGNORE INDEX (idx_rev_series) 
-- JOIN series s ON s.series_id=r.series_id
-- JOIN publishers p ON p.publisher_id=s.publisher_id
-- GROUP BY p.publisher_id,p.name
-- HAVING COUNT(*) >= 100
-- ORDER BY avg_rating DESC;

-- 5. Ekol bazinda aylik okuma trendi
-- EXPLAIN ANALYZE
-- WITH monthly AS (
--   SELECT cs.school_id,cs.name AS school_name,
--          DATE_FORMAT(rl.logged_at,'%Y-%m') AS month,COUNT(*) AS log_count
--   FROM reading_logs rl IGNORE INDEX (idx_rl_series_time, idx_rl_user_time, idx_benchmark_user)
--   JOIN series s ON s.series_id=rl.series_id
--   JOIN comic_schools cs ON cs.school_id=s.school_id
--   GROUP BY cs.school_id,cs.name,DATE_FORMAT(rl.logged_at,'%Y-%m')
-- )
-- SELECT school_name,month,log_count,
--        LAG(log_count) OVER(PARTITION BY school_id ORDER BY month) AS previous_month,
--        log_count-LAG(log_count) OVER(PARTITION BY school_id ORDER BY month) AS monthly_change
-- FROM monthly ORDER BY school_name,month;
