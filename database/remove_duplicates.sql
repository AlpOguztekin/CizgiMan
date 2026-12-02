USE panelo;

DROP TEMPORARY TABLE IF EXISTS duplicate_series_map;
CREATE TEMPORARY TABLE duplicate_series_map (
  duplicate_id INT PRIMARY KEY,
  keep_id INT NOT NULL,
  INDEX idx_keep (keep_id)
);

INSERT INTO duplicate_series_map(duplicate_id, keep_id)
SELECT s.series_id,
       (SELECT MIN(s2.series_id)
          FROM series s2
         WHERE LOWER(TRIM(s2.title)) = LOWER(TRIM(s.title)))
FROM series s
WHERE EXISTS (
    SELECT 1 FROM series s3
     WHERE LOWER(TRIM(s3.title)) = LOWER(TRIM(s.title))
       AND s3.series_id < s.series_id
);

-- Preserve existing user relationships while remapping to the retained series.
INSERT IGNORE INTO library_entries(user_id,series_id,list_status,is_favorite,added_at)
SELECT le.user_id,m.keep_id,le.list_status,le.is_favorite,le.added_at
FROM library_entries le
JOIN duplicate_series_map m ON m.duplicate_id=le.series_id;
DELETE le FROM library_entries le
JOIN duplicate_series_map m ON m.duplicate_id=le.series_id;

INSERT IGNORE INTO reviews(user_id,series_id,rating,comment,created_at)
SELECT r.user_id,m.keep_id,r.rating,r.comment,r.created_at
FROM reviews r
JOIN duplicate_series_map m ON m.duplicate_id=r.series_id;
DELETE r FROM reviews r
JOIN duplicate_series_map m ON m.duplicate_id=r.series_id;

INSERT IGNORE INTO series_genres(series_id,genre_id)
SELECT m.keep_id,sg.genre_id
FROM series_genres sg
JOIN duplicate_series_map m ON m.duplicate_id=sg.series_id;
DELETE sg FROM series_genres sg
JOIN duplicate_series_map m ON m.duplicate_id=sg.series_id;

INSERT IGNORE INTO series_creators(series_id,creator_id,credit_role)
SELECT m.keep_id,sc.creator_id,sc.credit_role
FROM series_creators sc
JOIN duplicate_series_map m ON m.duplicate_id=sc.series_id;
DELETE sc FROM series_creators sc
JOIN duplicate_series_map m ON m.duplicate_id=sc.series_id;

UPDATE volumes v
JOIN duplicate_series_map m ON m.duplicate_id=v.series_id
SET v.series_id=m.keep_id;

UPDATE chapters c
JOIN duplicate_series_map m ON m.duplicate_id=c.series_id
SET c.series_id=m.keep_id;

UPDATE reading_logs rl
JOIN duplicate_series_map m ON m.duplicate_id=rl.series_id
SET rl.series_id=m.keep_id;

DELETE s FROM series s
JOIN duplicate_series_map m ON m.duplicate_id=s.series_id;

ALTER TABLE series ADD UNIQUE INDEX uq_series_title(title);

SELECT COUNT(*) AS remaining_duplicate_groups
FROM (
  SELECT LOWER(TRIM(title)) FROM series
  GROUP BY LOWER(TRIM(title)) HAVING COUNT(*)>1
) duplicate_groups;

SELECT COUNT(*) AS series_count FROM series;
