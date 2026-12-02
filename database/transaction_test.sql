USE panelo;

-- Successful transaction demonstration
START TRANSACTION;
INSERT INTO library_entries(user_id,series_id,list_status,is_favorite,added_at)
VALUES(1,1,'reading',TRUE,CURRENT_TIMESTAMP)
ON DUPLICATE KEY UPDATE list_status='reading',is_favorite=TRUE;
INSERT INTO reading_logs(user_id,series_id,chapter_id,log_type,logged_at,note)
VALUES(1,1,NULL,'started',NOW(),'Transaction success demo');
COMMIT;

SELECT 'AFTER_COMMIT' AS result,
       (SELECT COUNT(*) FROM reading_logs WHERE user_id=1 AND note='Transaction success demo') AS log_count,
       (SELECT list_status FROM library_entries WHERE user_id=1 AND series_id=1) AS list_status;

-- Failed transaction demonstration: rollback removes both statements
START TRANSACTION;
INSERT INTO reading_logs(user_id,series_id,chapter_id,log_type,logged_at,note)
VALUES(1,1,NULL,'started',NOW(),'Rollback demo');
UPDATE library_entries SET list_status='completed' WHERE user_id=1 AND series_id=1;
ROLLBACK;

SELECT 'AFTER_ROLLBACK' AS result,
       (SELECT COUNT(*) FROM reading_logs WHERE user_id=1 AND note='Rollback demo') AS log_count,
       (SELECT list_status FROM library_entries WHERE user_id=1 AND series_id=1) AS list_status;
