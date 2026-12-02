USE panelo;

UPDATE series SET cover_path='/covers/neon-shogun.svg', chapter_count=28, volume_count=4, average_score=8.20 WHERE title='Neon Shogun';
UPDATE series SET cover_path='/covers/the-last-moon.svg', chapter_count=36, volume_count=5, average_score=8.50 WHERE title='The Last Moon';
UPDATE series SET cover_path='/covers/ankara-heroes.svg', chapter_count=24, volume_count=3, average_score=8.10 WHERE title='Ankara Heroes';
UPDATE series SET cover_path='/covers/red-horizon.svg', chapter_count=32, volume_count=4, average_score=7.90 WHERE title='Red Horizon';

DELETE c FROM chapters c JOIN series s ON s.series_id=c.series_id WHERE s.title IN ('Neon Shogun','The Last Moon','Ankara Heroes','Red Horizon');

INSERT INTO chapters(series_id,volume_id,chapter_number,language_code,title,release_date,page_count)
SELECT s.series_id,v.volume_id,n.chapter_number,n.language_code,n.title,n.release_date,n.page_count
FROM series s
JOIN volumes v ON v.series_id=s.series_id
JOIN (
  SELECT 'Neon Shogun' title,1 chapter_number,'JA' language_code,'Kül Şehri' title_ch,'2023-05-10' release_date,38 page_count
  UNION ALL SELECT 'Neon Shogun',2,'JA','Bıçak ve Rüzgar','2023-06-10',36
  UNION ALL SELECT 'Neon Shogun',3,'JA','Neonli Gece','2023-07-10',40
  UNION ALL SELECT 'Neon Shogun',4,'JA','Shogun Uyanıyor','2023-08-10',42
  UNION ALL SELECT 'The Last Moon',1,'KR','Ayın Çağrısı','2022-03-01',44
  UNION ALL SELECT 'The Last Moon',2,'KR','Gölge Akademisi','2022-04-01',46
  UNION ALL SELECT 'The Last Moon',3,'KR','Son Ay Tutulması','2022-05-01',48
  UNION ALL SELECT 'The Last Moon',4,'KR','Umut Kulesi','2022-06-01',43
  UNION ALL SELECT 'Ankara Heroes',1,'TR','İlk Birleşim','2018-06-15',32
  UNION ALL SELECT 'Ankara Heroes',2,'TR','Başkentte Fırtına','2018-09-10',34
  UNION ALL SELECT 'Ankara Heroes',3,'TR','Gece Mühafızları','2019-01-20',35
  UNION ALL SELECT 'Ankara Heroes',4,'TR','Şehrin Sesi','2019-05-15',36
  UNION ALL SELECT 'Red Horizon',1,'EN','Horizon','2020-09-20',30
  UNION ALL SELECT 'Red Horizon',2,'EN','Kızıl Çöl','2020-10-20',33
  UNION ALL SELECT 'Red Horizon',3,'EN','Mekanik Direniş','2020-11-20',31
  UNION ALL SELECT 'Red Horizon',4,'EN','Ufuk Ötesi','2020-12-20',37
) n ON n.title=s.title AND v.volume_number=1
ORDER BY s.series_id,n.chapter_number;
