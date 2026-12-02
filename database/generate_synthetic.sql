USE panelo;

DROP PROCEDURE IF EXISTS sp_generate_synthetic;
DELIMITER $$
CREATE PROCEDURE sp_generate_synthetic()
BEGIN
  DECLARE i INT DEFAULT 1;
  DECLARE log_count INT DEFAULT 300000;

  SET FOREIGN_KEY_CHECKS=0;
  WHILE i <= 62500 DO
    INSERT IGNORE INTO users(username,email,password_hash,role_id,birth_date,is_active)
    VALUES(CONCAT('synthetic_',i),CONCAT('synthetic_',i,'@load.local'),'not-used',3,'2000-01-01',TRUE);
    SET i=i+1;
  END WHILE;
  SET FOREIGN_KEY_CHECKS=1;

  SET i=1;
  WHILE i <= log_count DO
    SET @log_series_id = 1 + ((i - 1) MOD 4);
    SET @log_type = ELT(1 + (i MOD 4),'started','read_chapter','finished','dropped');
    SET @log_chapter_id = CASE @log_series_id
      WHEN 1 THEN 1 + (i MOD 2)
      WHEN 2 THEN 3
      WHEN 3 THEN 4
      WHEN 4 THEN 5
    END;
    INSERT INTO reading_logs(user_id,series_id,chapter_id,log_type,logged_at,note)
    VALUES(4 + ((i - 1) MOD 62500), @log_series_id,
      CASE WHEN @log_type='read_chapter' THEN @log_chapter_id ELSE NULL END,
      @log_type,
      TIMESTAMP(DATE_SUB(CURDATE(),INTERVAL (i MOD 365) DAY),SEC_TO_TIME(i MOD 86400)),
      'Sentetik veri');
    SET i=i+1;
  END WHILE;

  SET i=1;
  WHILE i <= 62500 DO
    INSERT IGNORE INTO reviews(user_id,series_id,rating,comment)
    VALUES(4+i,1,1+(i MOD 10),'Sentetik puan'),
          (4+i,2,1+((i+2) MOD 10),'Sentetik puan'),
          (4+i,3,1+((i+4) MOD 10),'Sentetik puan'),
          (4+i,4,1+((i+6) MOD 10),'Sentetik puan');
    SET i=i+1;
  END WHILE;
END$$
DELIMITER ;

CALL sp_generate_synthetic();
DROP PROCEDURE sp_generate_synthetic;

SELECT COUNT(*) AS reading_log_count FROM reading_logs;
SELECT COUNT(*) AS review_count FROM reviews;
