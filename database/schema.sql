DROP DATABASE IF EXISTS panelo;
CREATE DATABASE panelo
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;
USE panelo;

-- ---------------------------------------------------------------------
-- 1. TABLES
-- ---------------------------------------------------------------------

CREATE TABLE roles (
    role_id    TINYINT     PRIMARY KEY,
    role_name  VARCHAR(20) NOT NULL UNIQUE
);

CREATE TABLE users (
    user_id        INT          AUTO_INCREMENT PRIMARY KEY,
    username       VARCHAR(40)  NOT NULL UNIQUE,
    email          VARCHAR(120) NOT NULL UNIQUE,
    password_hash  VARCHAR(255) NOT NULL,
    role_id        TINYINT      NOT NULL,
    birth_date     DATE         NULL,
    created_at     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    is_active      BOOLEAN      NOT NULL DEFAULT TRUE,
    CONSTRAINT fk_users_role FOREIGN KEY (role_id)
        REFERENCES roles (role_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE countries (
    country_id  SMALLINT    PRIMARY KEY,
    name        VARCHAR(80) NOT NULL UNIQUE,
    iso_code    CHAR(2)     NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE publishers (
    publisher_id  INT          AUTO_INCREMENT PRIMARY KEY,
    name          VARCHAR(120) NOT NULL UNIQUE,
    country_id    SMALLINT     NULL,
    founded_year  SMALLINT     NULL,
    website       VARCHAR(200) NULL,
    CONSTRAINT fk_publishers_country FOREIGN KEY (country_id)
        REFERENCES countries (country_id)
        ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT chk_publishers_founded CHECK (founded_year IS NULL OR founded_year >= 1800)
) ENGINE=InnoDB;

CREATE TABLE creators (
    creator_id  INT          AUTO_INCREMENT PRIMARY KEY,
    full_name   VARCHAR(120) NOT NULL,
    birth_date  DATE         NULL,
    country_id  SMALLINT     NULL,
    bio         TEXT         NULL,
    CONSTRAINT fk_creators_country FOREIGN KEY (country_id)
        REFERENCES countries (country_id)
        ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE comic_schools (
    school_id                  TINYINT     PRIMARY KEY,
    name                       VARCHAR(50) NOT NULL UNIQUE,
    default_reading_direction  ENUM('LTR', 'RTL', 'VERTICAL') NOT NULL
) ENGINE=InnoDB;

CREATE TABLE genres (
    genre_id  SMALLINT    PRIMARY KEY,
    name      VARCHAR(40) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE series (
    series_id          INT          AUTO_INCREMENT PRIMARY KEY,
    title              VARCHAR(200) NOT NULL,
    original_title     VARCHAR(200) NULL,
    description        TEXT         NULL,
    school_id          TINYINT      NOT NULL,
    publisher_id       INT          NULL,
    average_score      DECIMAL(5,2) NULL,
    chapter_count      INT          NULL,
    volume_count       INT          NULL,
    status             ENUM('ongoing', 'completed', 'hiatus', 'cancelled') NOT NULL,
    start_year         SMALLINT     NULL,
    end_year           SMALLINT     NULL,
    reading_direction  ENUM('LTR', 'RTL', 'VERTICAL') NOT NULL,
    age_rating         ENUM('all', 'teen', 'mature') NOT NULL,
    cover_path         VARCHAR(500) NULL,
    UNIQUE KEY uq_series_title (title),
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
    credit_role  ENUM('writer', 'artist', 'writer_artist') NOT NULL,
    PRIMARY KEY (series_id, creator_id, credit_role),
    CONSTRAINT fk_sc_series FOREIGN KEY (series_id)
        REFERENCES series (series_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_sc_creator FOREIGN KEY (creator_id)
        REFERENCES creators (creator_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE volumes (
    volume_id      INT          AUTO_INCREMENT PRIMARY KEY,
    series_id      INT          NOT NULL,
    volume_number  SMALLINT     NOT NULL,
    title          VARCHAR(200) NULL,
    release_date   DATE         NULL,
    isbn           VARCHAR(20)  NULL,
    UNIQUE KEY uq_volumes_series_number (series_id, volume_number),
    UNIQUE KEY uq_volumes_isbn (isbn),
    CONSTRAINT fk_volumes_series FOREIGN KEY (series_id)
        REFERENCES series (series_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE chapters (
    chapter_id      INT          AUTO_INCREMENT PRIMARY KEY,
    series_id       INT          NOT NULL,
    volume_id       INT          NULL,
    chapter_number  DECIMAL(6,1) NOT NULL,
    language_code   CHAR(2)      NOT NULL,
    title           VARCHAR(200) NULL,
    release_date    DATE         NULL,
    page_count      SMALLINT     NULL,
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
    list_status  ENUM('reading', 'plan_to_read', 'completed', 'dropped') NOT NULL,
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

CREATE TABLE reading_logs (
    log_id      BIGINT       AUTO_INCREMENT PRIMARY KEY,
    user_id     INT          NOT NULL,
    series_id   INT          NOT NULL,
    chapter_id  INT          NULL,
    log_type    ENUM('started', 'read_chapter', 'finished', 'dropped') NOT NULL,
    logged_at   DATETIME     NOT NULL,
    note        VARCHAR(500) NULL,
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
    review_id   BIGINT   AUTO_INCREMENT PRIMARY KEY,
    user_id     INT      NOT NULL,
    series_id   INT      NOT NULL,
    rating      TINYINT  NOT NULL,
    comment     TEXT     NULL,
    created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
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
-- 2. TRIGGERS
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

    IF NEW.chapter_id IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM chapters c
           WHERE c.chapter_id = NEW.chapter_id
             AND c.series_id  = NEW.series_id
       ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'chapter_id belirtilen seriye ait degil';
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

    IF NEW.chapter_id IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM chapters c
           WHERE c.chapter_id = NEW.chapter_id
             AND c.series_id  = NEW.series_id
       ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'chapter_id belirtilen seriye ait degil';
    END IF;
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- 3. INDEXES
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
-- 4. VIEWS
-- ---------------------------------------------------------------------

CREATE OR REPLACE VIEW v_series_catalog AS
SELECT s.series_id,
       s.title,
       s.original_title,
       s.description,
       s.school_id,
       s.publisher_id,
       s.average_score,
       s.chapter_count,
       s.volume_count,
       s.status,
       s.start_year,
       s.end_year,
       s.reading_direction,
       s.age_rating,
       s.cover_path,
       cs.name AS school_name,
       p.name  AS publisher_name,
       ROUND((SELECT AVG(r.rating) FROM reviews r WHERE r.series_id = s.series_id), 2) AS avg_rating,
       (SELECT COUNT(*)            FROM reviews r WHERE r.series_id = s.series_id)     AS review_count
FROM series s
JOIN comic_schools cs ON cs.school_id = s.school_id
LEFT JOIN publishers p ON p.publisher_id = s.publisher_id;

CREATE OR REPLACE VIEW v_users_public AS
SELECT user_id, username, created_at
FROM users
WHERE is_active = TRUE;

-- ---------------------------------------------------------------------
-- 5. SEED & DEMO DATA
-- ---------------------------------------------------------------------

INSERT INTO roles VALUES
    (1, 'admin'),
    (2, 'editor'),
    (3, 'reader');

INSERT INTO comic_schools VALUES
    (1, 'Manga',          'RTL'),
    (2, 'Manhwa',         'VERTICAL'),
    (3, 'Manhua',         'VERTICAL'),
    (4, 'Amerikan',       'LTR'),
    (5, 'Franko-Belçika', 'LTR'),
    (6, 'Türk',           'LTR');

INSERT INTO countries VALUES
    (1, 'Japonya',                     'JP'),
    (2, 'Güney Kore',                  'KR'),
    (3, 'Çin',                         'CN'),
    (4, 'Amerika Birleşik Devletleri', 'US'),
    (5, 'Fransa',                      'FR'),
    (6, 'Belçika',                     'BE'),
    (7, 'Türkiye',                     'TR');

INSERT INTO genres VALUES
    (1,  'Aksiyon'),
    (2,  'Macera'),
    (3,  'Komedi'),
    (4,  'Drama'),
    (5,  'Fantastik'),
    (6,  'Bilim Kurgu'),
    (7,  'Romantik'),
    (8,  'Korku'),
    (9,  'Gerilim'),
    (10, 'Süper Kahraman'),
    (11, 'Günlük Yaşam'),
    (12, 'Spor');

INSERT INTO publishers (name, country_id, founded_year) VALUES
    ('Kodansha',      1, 1909),
    ('Shueisha',      1, 1925),
    ('VIZ Media',     4, 1986),
    ('Marmara Çizgi', 7, 2001);

INSERT INTO creators (full_name, country_id, bio) VALUES
    ('Aki Hayashi', 1, 'Sentetik yaratıcı kaydı'),
    ('Leyla Demir', 7, 'Sentetik yaratıcı kaydı'),
    ('Minsu Park',  2, 'Sentetik yaratıcı kaydı');

INSERT INTO series (
    title, original_title, description, school_id, publisher_id,
    status, start_year, end_year, reading_direction, age_rating
) VALUES
    ('Neon Shogun',   'Shōgun Neon',         'Cyberpunk manga serisi',                 1, 1,    'ongoing',   2023, NULL, 'RTL',      'teen'),
    ('The Last Moon', 'Son Ay',              'Okul fantazisi manhwa serisi',           2, NULL, 'ongoing',   2022, NULL, 'VERTICAL', 'teen'),
    ('Ankara Heroes', 'Ankara Kahramanları', 'Türk çizgi roman süper kahraman serisi', 6, 4,    'completed', 2018, 2024, 'LTR',      'all'),
    ('Red Horizon',   'Kızıl Ufuk',          'Mekanik macera serisi',                  4, 3,    'hiatus',    2020, NULL, 'LTR',      'mature');

INSERT INTO series_genres VALUES
    (1, 1), (1, 5), (1, 6),
    (2, 5), (2, 7),
    (3, 10), (3, 11),
    (4, 2), (4, 9);

INSERT INTO series_creators VALUES
    (1, 1, 'writer_artist'),
    (2, 3, 'writer_artist'),
    (3, 2, 'writer_artist'),
    (4, 1, 'writer');

INSERT INTO volumes (series_id, volume_number, title, release_date) VALUES
    (1, 1, 'Neon Shogun 1', '2023-05-10'),
    (2, 1, 'Son Ay 1',      '2022-03-01'),
    (3, 1, 'İlk Birleşim',  '2018-06-15'),
    (4, 1, 'Sınır',         '2020-09-20');

INSERT INTO chapters (series_id, volume_id, chapter_number, language_code, title, release_date, page_count) VALUES
    (1, 1, 1.0, 'JA', 'Başlangıç',    '2023-05-10', 35),
    (1, 1, 2.0, 'JA', 'Kılıç',        '2023-06-10', 38),
    (2, 2, 1.0, 'KR', 'Ayın Çağrısı', '2022-03-01', 42),
    (3, 3, 1.0, 'TR', 'Birlik',       '2018-06-15', 30),
    (4, 4, 1.0, 'EN', 'Horizon',      '2020-09-20', 28);

INSERT INTO users (username, email, password_hash, role_id, birth_date) VALUES
    ('demo_reader', 'reader@panelo.local', '$2a$10$demoHashOnly', 3, '2003-01-15'),
    ('demo_editor', 'editor@panelo.local', '$2a$10$demoHashOnly', 2, '1998-05-20'),
    ('demo_admin',  'admin@panelo.local',  '$2a$10$demoHashOnly', 1, '1995-11-02');

INSERT INTO library_entries VALUES
    (1, 1, 'reading',      TRUE,  CURRENT_TIMESTAMP),
    (1, 2, 'plan_to_read', FALSE, CURRENT_TIMESTAMP),
    (1, 3, 'completed',    TRUE,  CURRENT_TIMESTAMP);

INSERT INTO reading_logs (user_id, series_id, chapter_id, log_type, logged_at, note) VALUES
    (1, 1, 1, 'read_chapter', NOW(), 'İlginç başlangıç'),
    (1, 1, 2, 'read_chapter', NOW(), 'Devam ediyor'),
    (1, 3, 4, 'finished',     NOW(), 'Bitti');

INSERT INTO reviews (user_id, series_id, rating, comment) VALUES
    (1, 1, 9, 'Harika atmosfer'),
    (1, 3, 8, 'Güçlü yerel kahramanlar');

-- ---------------------------------------------------------------------
-- 6. ROLES, PRIVILEGES & APP USER
-- ---------------------------------------------------------------------

CREATE ROLE IF NOT EXISTS 'comic_admin', 'comic_editor', 'comic_reader';

-- comic_admin
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.roles           TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.users           TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.countries       TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.publishers      TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.creators        TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.comic_schools   TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.genres          TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.series          TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.volumes         TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.chapters        TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.series_genres   TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.series_creators TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.library_entries TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.reading_logs    TO 'comic_admin';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.reviews         TO 'comic_admin';

-- comic_editor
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

-- views
GRANT SELECT ON panelo.v_series_catalog TO 'comic_editor', 'comic_reader';

-- comic_reader
GRANT SELECT (user_id, username, password_hash, is_active, role_id)
    ON panelo.users TO 'comic_reader';
GRANT INSERT (username, email, password_hash, role_id, is_active)
    ON panelo.users TO 'comic_reader';
GRANT SELECT (role_id, role_name)
    ON panelo.roles TO 'comic_reader';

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

GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.library_entries TO 'comic_reader';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.reading_logs    TO 'comic_reader';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.reviews         TO 'comic_reader';

-- Application user
CREATE USER IF NOT EXISTS 'panelo_app'@'localhost' IDENTIFIED BY 'panelo123';
REVOKE ALL PRIVILEGES, GRANT OPTION FROM 'panelo_app'@'localhost';
GRANT 'comic_reader', 'comic_editor', 'comic_admin' TO 'panelo_app'@'localhost';
SET DEFAULT ROLE 'comic_reader' TO 'panelo_app'@'localhost';
