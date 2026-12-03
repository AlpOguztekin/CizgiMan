USE panelo;

ALTER TABLE series ADD COLUMN average_score DECIMAL(5,2) NULL;
ALTER TABLE series ADD COLUMN chapter_count INT NULL;
ALTER TABLE series ADD COLUMN volume_count INT NULL;

CREATE OR REPLACE VIEW v_series_catalog AS
SELECT s.series_id,s.title,s.original_title,s.description,s.school_id,s.publisher_id,
       s.average_score,s.chapter_count,s.volume_count,s.status,s.start_year,s.end_year,
       s.reading_direction,s.age_rating,s.cover_path,
       cs.name AS school_name, p.name AS publisher_name,
       ROUND(COALESCE(s.average_score,
         (SELECT AVG(r.rating) FROM reviews r WHERE r.series_id=s.series_id),
         0
       ), 2) AS avg_rating,
       (SELECT COUNT(*) FROM reviews r WHERE r.series_id=s.series_id) AS review_count
FROM series s
JOIN comic_schools cs ON cs.school_id=s.school_id
LEFT JOIN publishers p ON p.publisher_id=s.publisher_id;
