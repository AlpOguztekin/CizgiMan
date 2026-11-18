-- =====================================================================
-- BIL372 - Panelo (Çizgi Roman Veritabanı, Puanlama ve Okuma Kaydı)
-- MySQL 8.x / InnoDB / utf8mb4
-- Sıra: veritabanı -> tablolar -> trigger'lar -> indeksler -> view'lar -> roller
-- =====================================================================

DROP DATABASE IF EXISTS panelo;
CREATE DATABASE panelo
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;
USE panelo;

-- ---------------------------------------------------------------------
-- 1. TABLOLAR
-- ---------------------------------------------------------------------

CREATE TABLE roles (
    role_id    TINYINT      NOT NULL,
    role_name  VARCHAR(20)  NOT NULL,
    PRIMARY KEY (role_id),
    UNIQUE KEY uq_roles_name (role_name)
) ENGINE=InnoDB;

CREATE TABLE users (
    user_id        INT          NOT NULL AUTO_INCREMENT,
    username       VARCHAR(40)  NOT NULL,
    email          VARCHAR(120) NOT NULL,
    password_hash  VARCHAR(255) NOT NULL,
    role_id        TINYINT      NOT NULL,
    birth_date     DATE         NULL,
    created_at     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    is_active      BOOLEAN      NOT NULL DEFAULT TRUE,
    PRIMARY KEY (user_id),
    UNIQUE KEY uq_users_username (username),
    UNIQUE KEY uq_users_email (email),
    CONSTRAINT fk_users_role FOREIGN KEY (role_id)
        REFERENCES roles (role_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE countries (
    country_id  SMALLINT    NOT NULL,
    name        VARCHAR(80) NOT NULL,
    iso_code    CHAR(2)     NOT NULL,
    PRIMARY KEY (country_id),
    UNIQUE KEY uq_countries_name (name),
    UNIQUE KEY uq_countries_iso (iso_code)
) ENGINE=InnoDB;

CREATE TABLE publishers (
    publisher_id  INT          NOT NULL AUTO_INCREMENT,
    name          VARCHAR(120) NOT NULL,
    country_id    SMALLINT     NULL,
    founded_year  SMALLINT     NULL,
    website       VARCHAR(200) NULL,
    PRIMARY KEY (publisher_id),
    UNIQUE KEY uq_publishers_name (name),
    CONSTRAINT fk_publishers_country FOREIGN KEY (country_id)
        REFERENCES countries (country_id)
        ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT chk_publishers_founded CHECK (founded_year IS NULL OR founded_year >= 1800)
) ENGINE=InnoDB;

CREATE TABLE creators (
    creator_id  INT          NOT NULL AUTO_INCREMENT,
    full_name   VARCHAR(120) NOT NULL,
    birth_date  DATE         NULL,
    country_id  SMALLINT     NULL,
    bio         TEXT         NULL,
    PRIMARY KEY (creator_id),
    CONSTRAINT fk_creators_country FOREIGN KEY (country_id)
        REFERENCES countries (country_id)
        ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE comic_schools (
    school_id                 TINYINT     NOT NULL,
    name                      VARCHAR(50) NOT NULL,
    default_reading_direction ENUM('LTR','RTL','VERTICAL') NOT NULL,
    PRIMARY KEY (school_id),
    UNIQUE KEY uq_schools_name (name)
) ENGINE=InnoDB;

CREATE TABLE genres (
    genre_id  SMALLINT    NOT NULL,
    name      VARCHAR(40) NOT NULL,
    PRIMARY KEY (genre_id),
    UNIQUE KEY uq_genres_name (name)
) ENGINE=InnoDB;

CREATE TABLE series (
    series_id         INT          NOT NULL AUTO_INCREMENT,
    title             VARCHAR(200) NOT NULL,
    original_title    VARCHAR(200) NULL,
    description       TEXT         NULL,
    school_id         TINYINT      NOT NULL,
    publisher_id      INT          NULL,
    status            ENUM('ongoing','completed','hiatus','cancelled') NOT NULL,
    start_year        SMALLINT     NULL,
    end_year          SMALLINT     NULL,
    reading_direction ENUM('LTR','RTL','VERTICAL') NOT NULL,
    age_rating        ENUM('all','teen','mature') NOT NULL,
    cover_path        VARCHAR(500) NULL,
    PRIMARY KEY (series_id),
    CONSTRAINT fk_series_school FOREIGN KEY (school_id)
        REFERENCES comic_schools (school_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_series_publisher FOREIGN KEY (publisher_id)
        REFERENCES publishers (publisher_id)
        ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT chk_series_years CHECK (end_year IS NULL OR start_year IS NULL OR end_year >= start_year)
) ENGINE=InnoDB;

CREATE TABLE series_genres (
    series_id  INT      NOT NULL,
    genre_id   SMALLINT NOT NULL,
    PRIMARY KEY (series_id, genre_id),
    CONSTRAINT fk_sg_series FOREIGN KEY (series_id)
        REFERENCES series (series_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_sg_genre FOREIGN KEY (genre_id)
        REFERENCES genres (genre_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE series_creators (
    series_id    INT NOT NULL,
    creator_id   INT NOT NULL,
    credit_role  ENUM('writer','artist','writer_artist') NOT NULL,
    PRIMARY KEY (series_id, creator_id, credit_role),
    CONSTRAINT fk_sc_series FOREIGN KEY (series_id)
        REFERENCES series (series_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_sc_creator FOREIGN KEY (creator_id)
        REFERENCES creators (creator_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE volumes (
    volume_id      INT          NOT NULL AUTO_INCREMENT,
    series_id      INT          NOT NULL,
    volume_number  SMALLINT     NOT NULL,
    title          VARCHAR(200) NULL,
    release_date   DATE         NULL,
    isbn           VARCHAR(20)  NULL,
    PRIMARY KEY (volume_id),
    UNIQUE KEY uq_volumes_series_number (series_id, volume_number),
    UNIQUE KEY uq_volumes_isbn (isbn),
    CONSTRAINT fk_volumes_series FOREIGN KEY (series_id)
        REFERENCES series (series_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE chapters (
    chapter_id      INT          NOT NULL AUTO_INCREMENT,
    series_id       INT          NOT NULL,
    volume_id       INT          NULL,
    chapter_number  DECIMAL(6,1) NOT NULL,
    language_code   CHAR(2)      NOT NULL,
    title           VARCHAR(200) NULL,
    release_date    DATE         NULL,
    page_count      SMALLINT     NULL,
    PRIMARY KEY (chapter_id),
    UNIQUE KEY uq_chapters_series_num_lang (series_id, chapter_number, language_code),
    CONSTRAINT fk_chapters_series FOREIGN KEY (series_id)
        REFERENCES series (series_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_chapters_volume FOREIGN KEY (volume_id)
        REFERENCES volumes (volume_id)
        ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT chk_chapters_pages CHECK (page_count IS NULL OR page_count > 0)
) ENGINE=InnoDB;

CREATE TABLE library_entries (
    user_id      INT      NOT NULL,
    series_id    INT      NOT NULL,
    list_status  ENUM('reading','plan_to_read','completed','dropped') NOT NULL,
    is_favorite  BOOLEAN  NOT NULL DEFAULT FALSE,
    added_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, series_id),
    CONSTRAINT fk_le_user FOREIGN KEY (user_id)
        REFERENCES users (user_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_le_series FOREIGN KEY (series_id)
        REFERENCES series (series_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- NOT: chapter_id üzerindeki CHECK, MySQL 8'de FK referential action (CASCADE)
-- ile aynı sütunda kullanılamaz (hata 3823). Bu yüzden "read_chapter => chapter_id
-- dolu" kuralı aşağıdaki trigger'larla uygulanır.
CREATE TABLE reading_logs (
    log_id      BIGINT       NOT NULL AUTO_INCREMENT,
    user_id     INT          NOT NULL,
    series_id   INT          NOT NULL,
    chapter_id  INT          NULL,
    log_type    ENUM('started','read_chapter','finished','dropped') NOT NULL,
    logged_at   DATETIME     NOT NULL,
    note        VARCHAR(500) NULL,
    PRIMARY KEY (log_id),
    CONSTRAINT fk_rl_user FOREIGN KEY (user_id)
        REFERENCES users (user_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_rl_series FOREIGN KEY (series_id)
        REFERENCES series (series_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_rl_chapter FOREIGN KEY (chapter_id)
        REFERENCES chapters (chapter_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE reviews (
    review_id   BIGINT   NOT NULL AUTO_INCREMENT,
    user_id     INT      NOT NULL,
    series_id   INT      NOT NULL,
    rating      TINYINT  NOT NULL,
    comment     TEXT     NULL,
    created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (review_id),
    UNIQUE KEY uq_reviews_user_series (user_id, series_id),
    CONSTRAINT fk_rev_user FOREIGN KEY (user_id)
        REFERENCES users (user_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_rev_series FOREIGN KEY (series_id)
        REFERENCES series (series_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT chk_reviews_rating CHECK (rating BETWEEN 1 AND 10)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 2. TRIGGER'LAR (reading_logs bütünlük kuralları)
--    - log_type = 'read_chapter' ise chapter_id zorunlu
--    - chapter_id doluysa o bölüm aynı seriye ait olmalı
-- ---------------------------------------------------------------------

DELIMITER $$

CREATE TRIGGER trg_reading_logs_bi
BEFORE INSERT ON reading_logs
FOR EACH ROW
BEGIN
    IF NEW.log_type = 'read_chapter' AND NEW.chapter_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'read_chapter kaydi icin chapter_id zorunludur';
    END IF;
    IF NEW.chapter_id IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM chapters
                       WHERE chapter_id = NEW.chapter_id
                         AND series_id  = NEW.series_id) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'chapter_id belirtilen seriye ait degil';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_reading_logs_bu
BEFORE UPDATE ON reading_logs
FOR EACH ROW
BEGIN
    IF NEW.log_type = 'read_chapter' AND NEW.chapter_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'read_chapter kaydi icin chapter_id zorunludur';
    END IF;
    IF NEW.chapter_id IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM chapters
                       WHERE chapter_id = NEW.chapter_id
                         AND series_id  = NEW.series_id) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'chapter_id belirtilen seriye ait degil';
        END IF;
    END IF;
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- 3. İNDEKSLER (UNIQUE/PK/FK ile otomatik gelenlere ek olarak)
--    Not: son raporda EXPLAIN karşılaştırması için, veri yüklendikten sonra
--    bu indeksleri DROP/CREATE ederek önce-sonra ölçüm yapabilirsin.
-- ---------------------------------------------------------------------

CREATE INDEX idx_rl_user_time    ON reading_logs (user_id, logged_at);
CREATE INDEX idx_rl_series_time  ON reading_logs (series_id, logged_at);
CREATE INDEX idx_ch_series_date  ON chapters (series_id, release_date);
CREATE INDEX idx_rev_series      ON reviews (series_id);
CREATE INDEX idx_rev_user_time   ON reviews (user_id, created_at);
CREATE INDEX idx_le_series_stat  ON library_entries (series_id, list_status);
CREATE INDEX idx_series_school   ON series (school_id);
CREATE INDEX idx_series_pub      ON series (publisher_id);
CREATE FULLTEXT INDEX ftx_series_title ON series (title);

-- ---------------------------------------------------------------------
-- 4. VIEW'LAR (hassas sütunları gizlemek ve katalog sorguları için)
-- ---------------------------------------------------------------------

CREATE OR REPLACE VIEW v_series_catalog AS
SELECT s.series_id,
       s.title,
       s.original_title,
       s.description,
       cs.name  AS school_name,
       p.name   AS publisher_name,
       s.status,
       s.start_year,
       s.end_year,
       s.reading_direction,
       s.age_rating,
       s.cover_path,
       (SELECT ROUND(AVG(r.rating), 2) FROM reviews r WHERE r.series_id = s.series_id) AS avg_rating,
       (SELECT COUNT(*)                FROM reviews r WHERE r.series_id = s.series_id) AS review_count
FROM series s
JOIN comic_schools cs ON cs.school_id = s.school_id
LEFT JOIN publishers p ON p.publisher_id = s.publisher_id;

-- password_hash ve email içermeyen herkese açık kullanıcı görünümü
CREATE OR REPLACE VIEW v_users_public AS
SELECT user_id, username, created_at
FROM users
WHERE is_active = TRUE;

-- ---------------------------------------------------------------------
-- 5. ROLLER VE YETKİLER (MySQL 8 roles)
-- ---------------------------------------------------------------------

CREATE ROLE IF NOT EXISTS 'comic_admin', 'comic_editor', 'comic_reader';

-- Yönetici: her şey
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.* TO 'comic_admin';

-- Editör: içerik tablolarında SELECT/INSERT/UPDATE, yalnızca chapters'ta DELETE
GRANT SELECT, INSERT, UPDATE ON panelo.series          TO 'comic_editor';
GRANT SELECT, INSERT, UPDATE ON panelo.volumes         TO 'comic_editor';
GRANT SELECT, INSERT, UPDATE ON panelo.chapters        TO 'comic_editor';
GRANT SELECT, INSERT, UPDATE ON panelo.creators        TO 'comic_editor';
GRANT SELECT, INSERT, UPDATE ON panelo.publishers      TO 'comic_editor';
GRANT SELECT, INSERT, UPDATE ON panelo.genres          TO 'comic_editor';
GRANT SELECT, INSERT, UPDATE ON panelo.comic_schools   TO 'comic_editor';
GRANT SELECT, INSERT, UPDATE ON panelo.countries       TO 'comic_editor';
GRANT SELECT, INSERT, UPDATE ON panelo.series_genres   TO 'comic_editor';
GRANT SELECT, INSERT, UPDATE ON panelo.series_creators TO 'comic_editor';
GRANT DELETE ON panelo.chapters TO 'comic_editor';
GRANT SELECT ON panelo.v_series_catalog TO 'comic_editor';
-- users tablosuna erişim yok

-- Okuyucu: içerikte yalnızca SELECT
GRANT SELECT ON panelo.series          TO 'comic_reader';
GRANT SELECT ON panelo.volumes         TO 'comic_reader';
GRANT SELECT ON panelo.chapters        TO 'comic_reader';
GRANT SELECT ON panelo.creators        TO 'comic_reader';
GRANT SELECT ON panelo.publishers      TO 'comic_reader';
GRANT SELECT ON panelo.genres          TO 'comic_reader';
GRANT SELECT ON panelo.comic_schools   TO 'comic_reader';
GRANT SELECT ON panelo.countries       TO 'comic_reader';
GRANT SELECT ON panelo.series_genres   TO 'comic_reader';
GRANT SELECT ON panelo.series_creators TO 'comic_reader';
GRANT SELECT ON panelo.v_series_catalog TO 'comic_reader';
GRANT SELECT ON panelo.v_users_public   TO 'comic_reader';
-- Kişisel tablolar: "kendi kayıtları" kısıtı uygulama katmanında (WHERE user_id = ?)
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.library_entries TO 'comic_reader';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.reading_logs    TO 'comic_reader';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.reviews         TO 'comic_reader';
-- users: password_hash hariç sütun düzeyinde yetki
GRANT SELECT (user_id, username, email, role_id, birth_date, created_at, is_active)
    ON panelo.users TO 'comic_reader';
GRANT UPDATE (email, birth_date) ON panelo.users TO 'comic_reader';

-- ---------------------------------------------------------------------
-- 6. BAŞLANGIÇ (SEED) VERİSİ - sabit lookup tabloları
-- ---------------------------------------------------------------------

INSERT INTO roles (role_id, role_name) VALUES
    (1, 'admin'), (2, 'editor'), (3, 'reader');

INSERT INTO comic_schools (school_id, name, default_reading_direction) VALUES
    (1, 'Manga',          'RTL'),
    (2, 'Manhwa',         'VERTICAL'),
    (3, 'Manhua',         'VERTICAL'),
    (4, 'Amerikan',       'LTR'),
    (5, 'Franko-Belçika', 'LTR'),
    (6, 'Türk',           'LTR');

INSERT INTO countries (country_id, name, iso_code) VALUES
    (1, 'Japonya', 'JP'), (2, 'Güney Kore', 'KR'), (3, 'Çin', 'CN'),
    (4, 'Amerika Birleşik Devletleri', 'US'), (5, 'Fransa', 'FR'),
    (6, 'Belçika', 'BE'), (7, 'Türkiye', 'TR');

INSERT INTO genres (genre_id, name) VALUES
    (1, 'Aksiyon'), (2, 'Macera'), (3, 'Komedi'), (4, 'Drama'),
    (5, 'Fantastik'), (6, 'Bilim Kurgu'), (7, 'Romantik'), (8, 'Korku'),
    (9, 'Gerilim'), (10, 'Süper Kahraman'), (11, 'Günlük Yaşam'), (12, 'Spor');

-- Not: uygulama kullanıcıları için gerçek hesaplar şu şekilde oluşturulur:
--   CREATE USER 'panelo_app'@'localhost' IDENTIFIED BY '...';
--   GRANT 'comic_reader' TO 'panelo_app'@'localhost';
--   SET DEFAULT ROLE 'comic_reader' TO 'panelo_app'@'localhost';
