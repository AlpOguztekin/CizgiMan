package com.panelo.service;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.util.List;
import java.util.Map;

@Service
public class PaneloService {
    private final JdbcTemplate jdbc;
    private final PasswordEncoder passwordEncoder;

    public PaneloService(JdbcTemplate jdbc, PasswordEncoder passwordEncoder) {
        this.jdbc = jdbc;
        this.passwordEncoder = passwordEncoder;
    }

    public List<Map<String,Object>> catalog(String search, String sort) {
        String orderBy = switch (sort == null ? "title" : sort) {
            case "rating" -> "avg_rating DESC, title ASC";
            case "newest" -> "start_year DESC, title ASC";
            case "chapters" -> "chapter_count DESC, title ASC";
            default -> "title ASC";
        };
        if (search == null || search.isBlank()) {
            return jdbc.queryForList("SELECT * FROM v_series_catalog ORDER BY " + orderBy);
        }
        return jdbc.queryForList("SELECT * FROM v_series_catalog WHERE title LIKE CONCAT('%', ?, '%') OR original_title LIKE CONCAT('%', ?, '%') ORDER BY " + orderBy, search, search);
    }

    public List<Map<String,Object>> catalog(String search) {
        return catalog(search, "title");
    }

    public Map<String,Object> seriesDetail(int id) {
        List<Map<String,Object>> rows = jdbc.queryForList("SELECT * FROM v_series_catalog WHERE series_id=?", id);
        return rows.isEmpty() ? null : rows.getFirst();
    }

    public List<Map<String,Object>> library(int userId) {
        return jdbc.queryForList("SELECT s.series_id,s.title,s.cover_path,s.school_id,cs.name AS school_name,COALESCE(v.avg_rating,0) AS avg_rating,le.list_status,le.is_favorite FROM library_entries le JOIN series s ON s.series_id=le.series_id JOIN comic_schools cs ON cs.school_id=s.school_id LEFT JOIN v_series_catalog v ON v.series_id=s.series_id WHERE le.user_id=? ORDER BY le.added_at DESC", userId);
    }

    @Transactional
    public void saveLibrary(int userId, int seriesId, String status, boolean favorite) {
        jdbc.update("""
            INSERT INTO library_entries(user_id,series_id,list_status,is_favorite)
            VALUES(?,?,?,?)
            ON DUPLICATE KEY UPDATE list_status=VALUES(list_status), is_favorite=VALUES(is_favorite)
            """, userId, seriesId, status, favorite);
    }

    @Transactional
    public void saveReview(int userId, int seriesId, int rating, String comment) {
        if (rating < 1 || rating > 10) throw new IllegalArgumentException("Puan 1-10 arasında olmalıdır");
        jdbc.update("""
            INSERT INTO reviews(user_id,series_id,rating,comment)
            VALUES(?,?,?,?)
            ON DUPLICATE KEY UPDATE rating=VALUES(rating),comment=VALUES(comment)
            """, userId, seriesId, rating, comment);
    }

    @Transactional
    public void saveReadingLog(int userId, int seriesId, Integer chapterId, String logType, String note) {
        if ("read_chapter".equals(logType) && chapterId == null) {
            throw new IllegalArgumentException("Bölüm okudum kaydı için chapterId zorunludur");
        }
        if (chapterId != null) {
            Integer count = jdbc.queryForObject("SELECT COUNT(*) FROM chapters WHERE chapter_id=? AND series_id=?", Integer.class, chapterId, seriesId);
            if (count == null || count == 0) throw new IllegalArgumentException("Bölüm bu seriye ait değil");
        }
        jdbc.update("INSERT INTO reading_logs(user_id,series_id,chapter_id,log_type,logged_at,note) VALUES(?,?,?,?,NOW(),?)",
                userId, seriesId, chapterId, logType, note);
        if ("finished".equals(logType)) {
            jdbc.update("UPDATE library_entries SET list_status='completed' WHERE user_id=? AND series_id=?", userId, seriesId);
        }
    }

    public List<Map<String,Object>> chapters(int seriesId) {
        return jdbc.queryForList("SELECT chapter_id,chapter_number,title,language_code,release_date,page_count FROM chapters WHERE series_id=? ORDER BY chapter_number", seriesId);
    }

    public List<Map<String,Object>> analytics() {
        return jdbc.queryForList("""
            SELECT cs.name AS school_name,
                   COALESCE(logs.log_count,0) AS log_count,
                   COALESCE(logs.reader_count,0) AS reader_count,
                   COALESCE(ratings.avg_rating,0) AS avg_rating
            FROM comic_schools cs
            LEFT JOIN (
                SELECT s.school_id,COUNT(*) AS log_count,COUNT(DISTINCT rl.user_id) AS reader_count
                FROM series s JOIN reading_logs rl ON rl.series_id=s.series_id
                GROUP BY s.school_id
            ) logs ON logs.school_id=cs.school_id
            LEFT JOIN (
                SELECT s.school_id,ROUND(AVG(r.rating),2) AS avg_rating
                FROM series s JOIN reviews r ON r.series_id=s.series_id
                GROUP BY s.school_id
            ) ratings ON ratings.school_id=cs.school_id
            ORDER BY log_count DESC
            """);
    }

    public List<Map<String,Object>> fiveAnalytics() {
        return jdbc.queryForList("""
            SELECT s.title,cs.name AS school_name,
                   COALESCE(logs.log_count,0) AS log_count,
                   COALESCE(ratings.avg_rating,0) AS avg_rating,
                   RANK() OVER(PARTITION BY cs.school_id ORDER BY COALESCE(logs.log_count,0) DESC) AS school_rank
            FROM series s
            JOIN comic_schools cs ON cs.school_id=s.school_id
            LEFT JOIN (
                SELECT series_id,COUNT(*) AS log_count FROM reading_logs GROUP BY series_id
            ) logs ON logs.series_id=s.series_id
            LEFT JOIN (
                SELECT series_id,ROUND(AVG(rating),2) AS avg_rating FROM reviews GROUP BY series_id
            ) ratings ON ratings.series_id=s.series_id
            ORDER BY cs.name,school_rank
            """);
    }

    public Map<String,Object> authenticate(String username, String password) {
        List<Map<String,Object>> rows = jdbc.queryForList("""
            SELECT u.user_id,u.username,u.password_hash,r.role_name
            FROM users u JOIN roles r ON r.role_id=u.role_id
            WHERE u.username=? AND u.is_active=TRUE
            """, username);
        if (rows.isEmpty()) return null;
        Map<String,Object> user = rows.getFirst();
        Object stored = user.get("password_hash");
        if (stored == null || !passwordEncoder.matches(password, stored.toString())) return null;
        return user;
    }

    @Transactional
    public int register(String username, String email, String password) {
        if (username == null || username.isBlank() || email == null || email.isBlank() || password == null || password.length() < 6) {
            throw new IllegalArgumentException("Geçersiz kayıt bilgileri");
        }
        jdbc.update("INSERT INTO users(username,email,password_hash,role_id,is_active) VALUES(?,?,?,3,TRUE)",
                username.trim(), email.trim(), passwordEncoder.encode(password));
        return jdbc.queryForObject("SELECT user_id FROM users WHERE username=?", Integer.class, username.trim());
    }

    @Transactional
    public void createSeries(String title, String originalTitle, String description, int schoolId,
                             Integer publisherId, String status, Integer startYear, Integer endYear,
                             String readingDirection, String ageRating, String coverPath,
                             Integer chapterCount, Integer volumeCount) {
        jdbc.update("""
            INSERT INTO series(title,original_title,description,school_id,publisher_id,status,start_year,end_year,
                               reading_direction,age_rating,cover_path,chapter_count,volume_count)
            VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)
            """, title, originalTitle, description, schoolId, publisherId, status, startYear, endYear,
            readingDirection, ageRating, coverPath, chapterCount, volumeCount);
    }

    @Transactional
    public void updateSeries(int seriesId, String title, String originalTitle, String description, int schoolId,
                             Integer publisherId, String status, Integer startYear, Integer endYear,
                             String readingDirection, String ageRating, String coverPath,
                             Integer chapterCount, Integer volumeCount) {
        jdbc.update("""
            UPDATE series SET title=?,original_title=?,description=?,school_id=?,publisher_id=?,status=?,
                              start_year=?,end_year=?,reading_direction=?,age_rating=?,cover_path=?,
                              chapter_count=?,volume_count=? WHERE series_id=?
            """, title, originalTitle, description, schoolId, publisherId, status, startYear, endYear,
            readingDirection, ageRating, coverPath, chapterCount, volumeCount, seriesId);
    }

    @Transactional
    public void deleteSeries(int seriesId) {
        jdbc.update("DELETE FROM series WHERE series_id=?", seriesId);
    }

    @Transactional
    public void createChapter(int seriesId, Integer volumeId, double chapterNumber, String languageCode,
                              String title, Integer pageCount) {
        jdbc.update("""
            INSERT INTO chapters(series_id,volume_id,chapter_number,language_code,title,page_count)
            VALUES(?,?,?,?,?,?)
            """, seriesId, volumeId, chapterNumber, languageCode, title, pageCount);
    }

    public List<Map<String,Object>> schools() {
        return jdbc.queryForList("SELECT school_id,name FROM comic_schools ORDER BY name");
    }

    public List<Map<String,Object>> publishers() {
        return jdbc.queryForList("SELECT publisher_id,name FROM publishers ORDER BY name");
    }

    @Transactional
    public void setUserRole(int userId, int roleId) {
        jdbc.update("UPDATE users SET role_id=? WHERE user_id=?", roleId, userId);
    }

    @Transactional
    public void setUserActive(int userId, boolean isActive) {
        jdbc.update("UPDATE users SET is_active=? WHERE user_id=?", isActive, userId);
    }

    public List<Map<String,Object>> users() {
        return jdbc.queryForList("SELECT u.user_id,u.username,u.email,u.is_active,r.role_id,r.role_name FROM users u JOIN roles r ON r.role_id=u.role_id ORDER BY u.user_id");
    }

    public List<Map<String,Object>> reviewsForModeration() {
        return jdbc.queryForList("SELECT r.review_id,r.rating,r.comment,r.created_at,u.username,s.title FROM reviews r JOIN users u ON u.user_id=r.user_id JOIN series s ON s.series_id=r.series_id ORDER BY r.created_at DESC");
    }

    @Transactional
    public void deleteReview(int reviewId) {
        jdbc.update("DELETE FROM reviews WHERE review_id=?", reviewId);
    }

    @Transactional
    public void createPublisher(String name, Integer countryId, Integer foundedYear, String website) {
        jdbc.update("INSERT INTO publishers(name,country_id,founded_year,website) VALUES(?,?,?,?)", name,countryId,foundedYear,website);
    }

    @Transactional
    public void createCreator(String fullName, Integer countryId, String bio) {
        jdbc.update("INSERT INTO creators(full_name,country_id,bio) VALUES(?,?,?)", fullName,countryId,bio);
    }

    @Transactional
    public void createGenre(String name) {
        Integer id=jdbc.queryForObject("SELECT COALESCE(MAX(genre_id),0)+1 FROM genres",Integer.class);
        jdbc.update("INSERT IGNORE INTO genres(genre_id,name) VALUES(?,?)",id,name);
    }

    @Transactional
    public void createComicSchool(String name, String direction) {
        Integer id=jdbc.queryForObject("SELECT COALESCE(MAX(school_id),0)+1 FROM comic_schools",Integer.class);
        jdbc.update("INSERT IGNORE INTO comic_schools(school_id,name,default_reading_direction) VALUES(?,?,?)",id,name,direction);
    }
}
