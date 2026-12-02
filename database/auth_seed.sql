USE panelo;

UPDATE users
SET password_hash='$2a$10$qqEXpq3fVPO60K7ZuICLPOaLcsQgd.Uf89DrrThY/nRJ9lXxuCoDG'
WHERE username IN ('demo_reader','demo_editor','demo_admin');

SELECT user_id,username,r.role_name,created_at
FROM users u JOIN roles r ON r.role_id=u.role_id
ORDER BY u.user_id;
