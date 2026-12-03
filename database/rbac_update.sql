USE panelo;

CREATE ROLE IF NOT EXISTS 'comic_admin','comic_editor','comic_reader';

GRANT SELECT,INSERT,UPDATE,DELETE ON panelo.reviews TO 'comic_admin';
GRANT SELECT (user_id,username,password_hash,is_active,role_id) ON panelo.users TO 'comic_reader';
GRANT INSERT (username,email,password_hash,role_id,is_active) ON panelo.users TO 'comic_reader';
GRANT SELECT (role_id,role_name) ON panelo.roles TO 'comic_reader';

CREATE USER IF NOT EXISTS 'panelo_app'@'localhost' IDENTIFIED BY 'panelo123';
REVOKE ALL PRIVILEGES, GRANT OPTION FROM 'panelo_app'@'localhost';
GRANT 'comic_reader','comic_editor','comic_admin' TO 'panelo_app'@'localhost';
SET DEFAULT ROLE 'comic_reader' TO 'panelo_app'@'localhost';
