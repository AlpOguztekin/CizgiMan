package com.panelo.service;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.function.Supplier;

@Service
public class PaneloService {
    private final JdbcTemplate jdbc;
    private final PasswordEncoder passwordEncoder;

    public PaneloService(JdbcTemplate jdbc, PasswordEncoder passwordEncoder) {
        this.jdbc = jdbc;
        this.passwordEncoder = passwordEncoder;
    }

    public List<Map<String,Object>> catalog(String search, String sort) {
        return catalog(search, sort, null, null, null, null, null, null);
    }

    public List<Map<String,Object>> catalog(String search, String sort, Integer schoolId, Integer genreId,
                                             String status, Integer publisherId, Integer year, String ageRating) {
        String orderBy = switch (sort == null ? "title" : sort) {
            case "rating" -> "avg_rating DESC, title ASC";
            case "newest" -> "start_year DESC, title ASC";
            case "chapters" -> "chapter_count DESC, title ASC";
            default -> "title ASC";
        };
        StringBuilder sql = new StringBuilder("SELECT * FROM v_series_catalog WHERE 1=1");
        List<Object> parameters = new ArrayList<>();
        if (search != null && !search.isBlank()) {
            sql.append(" AND (title LIKE CONCAT('%', ?, '%') OR original_title LIKE CONCAT('%', ?, '%'))");
            parameters.add(search);
            parameters.add(search);
        }
        if (schoolId != null) {
            sql.append(" AND school_id=?");
            parameters.add(schoolId);
        }
        if (genreId != null) {
            sql.append(" AND EXISTS (SELECT 1 FROM series_genres sg WHERE sg.series_id=v_series_catalog.series_id AND sg.genre_id=?)");
            parameters.add(genreId);
        }
        if (status != null && !status.isBlank()) {
            sql.append(" AND status=?");
            parameters.add(status);
        }
        if (publisherId != null) {
            sql.append(" AND publisher_id=?");
            parameters.add(publisherId);
        }
        if (year != null) {
            sql.append(" AND start_year<=? AND (end_year IS NULL OR end_year>=?)");
            parameters.add(year);
            parameters.add(year);
        }
        if (ageRating != null && !ageRating.isBlank()) {
            sql.append(" AND age_rating=?");
            parameters.add(ageRating);
        }
        sql.append(" ORDER BY ").append(orderBy);
        return jdbc.queryForList(sql.toString(), parameters.toArray());
    }

    public List<Map<String,Object>> catalog(String search) {
        return catalog(search, "title");
    }

    public List<Map<String,Object>> catalogPage(int limit, int offset) {
        validatePageBounds(limit, offset);
        return jdbc.queryForList("""
                SELECT * FROM v_series_catalog
                ORDER BY title ASC
                LIMIT ? OFFSET ?
                """, limit, offset);
    }

    public List<Map<String,Object>> seriesOptions(String query) {
        String search = query == null ? "" : query.trim();
        return jdbc.queryForList("""
                SELECT series_id,title
                FROM series
                WHERE title LIKE CONCAT('%', ?, '%')
                ORDER BY title
                LIMIT 30
                """, search);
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

    public List<Map<String,Object>> readingLogs(int userId, int seriesId) {
        return jdbc.queryForList("""
            SELECT log_id,chapter_id,log_type,logged_at,note
            FROM reading_logs WHERE user_id=? AND series_id=? ORDER BY logged_at DESC
            """, userId, seriesId);
    }

    public Map<String,Object> review(int userId, int seriesId) {
        List<Map<String,Object>> rows = jdbc.queryForList("""
            SELECT rating,comment FROM reviews WHERE user_id=? AND series_id=?
            """, userId, seriesId);
        return rows.isEmpty() ? null : rows.getFirst();
    }

    @Transactional
    public void deleteReview(int userId, int seriesId) {
        jdbc.update("DELETE FROM reviews WHERE user_id=? AND series_id=?", userId, seriesId);
    }

    @Transactional
    public void updateReadingLog(int userId, long logId, Integer chapterId, String logType, String note) {
        if ("read_chapter".equals(logType) && chapterId == null) {
            throw new IllegalArgumentException("Bölüm okudum kaydı için chapterId zorunludur");
        }
        Integer seriesId = jdbc.query("""
            SELECT series_id FROM reading_logs WHERE log_id=? AND user_id=?
            """, rs -> rs.next() ? rs.getInt(1) : null, logId, userId);
        if (seriesId == null) {
            throw new IllegalArgumentException("Okuma kaydı bulunamadı");
        }
        if (chapterId != null) {
            Integer count = jdbc.queryForObject("SELECT COUNT(*) FROM chapters WHERE chapter_id=? AND series_id=?",
                    Integer.class, chapterId, seriesId);
            if (count == null || count == 0) throw new IllegalArgumentException("Bölüm bu seriye ait değil");
        }
        jdbc.update("""
            UPDATE reading_logs SET chapter_id=?,log_type=?,note=? WHERE log_id=? AND user_id=?
            """, chapterId, logType, note, logId, userId);
    }

    @Transactional
    public void deleteReadingLog(int userId, long logId) {
        jdbc.update("DELETE FROM reading_logs WHERE log_id=? AND user_id=?", logId, userId);
    }

    public List<Map<String,Object>> genres() {
        return jdbc.queryForList("SELECT genre_id,name FROM genres ORDER BY name");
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
                             Integer chapterCount, Integer volumeCount, String role) {
        withDatabaseRole(role, () -> jdbc.update("""
                INSERT INTO series(title,original_title,description,school_id,publisher_id,status,start_year,end_year,
                                   reading_direction,age_rating,cover_path,chapter_count,volume_count)
                VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)
                """, title, originalTitle, description, schoolId, publisherId, status, startYear, endYear,
                readingDirection, ageRating, coverPath, chapterCount, volumeCount));
    }

    @Transactional
    public void updateSeries(int seriesId, String title, String originalTitle, String description, int schoolId,
                             Integer publisherId, String status, Integer startYear, Integer endYear,
                             String readingDirection, String ageRating, String coverPath,
                             Integer chapterCount, Integer volumeCount, String role) {
        withDatabaseRole(role, () -> jdbc.update("""
                UPDATE series SET title=?,original_title=?,description=?,school_id=?,publisher_id=?,status=?,
                                  start_year=?,end_year=?,reading_direction=?,age_rating=?,cover_path=?,
                                  chapter_count=?,volume_count=? WHERE series_id=?
                """, title, originalTitle, description, schoolId, publisherId, status, startYear, endYear,
                readingDirection, ageRating, coverPath, chapterCount, volumeCount, seriesId));
    }

    @Transactional
    public void deleteSeries(int seriesId, String role) {
        withDatabaseRole(role, () -> jdbc.update("DELETE FROM series WHERE series_id=?", seriesId));
    }

    @Transactional
    public void createChapter(int seriesId, Integer volumeId, double chapterNumber, String languageCode,
                              String title, Integer pageCount, String role) {
        withDatabaseRole(role, () -> jdbc.update("""
                INSERT INTO chapters(series_id,volume_id,chapter_number,language_code,title,page_count)
                VALUES(?,?,?,?,?,?)
                """, seriesId, volumeId, chapterNumber, languageCode, title, pageCount));
    }

    public List<Map<String,Object>> schools() {
        return jdbc.queryForList("SELECT school_id,name FROM comic_schools ORDER BY name");
    }

    public List<Map<String,Object>> publishers() {
        return jdbc.queryForList("SELECT publisher_id,name FROM publishers ORDER BY name");
    }

    @Transactional
    public void setUserRole(int userId, int roleId) {
        withDatabaseRole("admin", () -> jdbc.update("UPDATE users SET role_id=? WHERE user_id=?", roleId, userId));
    }

    @Transactional
    public void setUserActive(int userId, boolean isActive) {
        withDatabaseRole("admin", () -> jdbc.update("UPDATE users SET is_active=? WHERE user_id=?", isActive, userId));
    }

    @Transactional(readOnly = true)
    public List<Map<String,Object>> usersPage(int limit, int offset) {
        validatePageBounds(limit, offset);
        return withDatabaseRoleResult("admin", () -> jdbc.queryForList("""
                SELECT u.user_id,u.username,u.email,u.is_active,r.role_id,r.role_name
                FROM users u JOIN roles r ON r.role_id=u.role_id
                ORDER BY u.user_id
                LIMIT ? OFFSET ?
                """, limit, offset));
    }

    @Transactional(readOnly = true)
    public List<Map<String,Object>> reviewsForModerationPage(int limit, int offset) {
        validatePageBounds(limit, offset);
        return withDatabaseRoleResult("admin", () -> jdbc.queryForList("""
                SELECT r.review_id,r.rating,r.comment,r.created_at,u.username,s.title
                FROM reviews r
                JOIN users u ON u.user_id=r.user_id
                JOIN series s ON s.series_id=r.series_id
                ORDER BY r.created_at DESC, r.review_id DESC
                LIMIT ? OFFSET ?
                """, limit, offset));
    }

    @Transactional
    public void deleteReview(int reviewId) {
        withDatabaseRole("admin", () -> jdbc.update("DELETE FROM reviews WHERE review_id=?", reviewId));
    }

    @Transactional
    public void createPublisher(String name, Integer countryId, Integer foundedYear, String website, String role) {
        withDatabaseRole(role, () -> jdbc.update("INSERT INTO publishers(name,country_id,founded_year,website) VALUES(?,?,?,?)", name,countryId,foundedYear,website));
    }

    @Transactional
    public void createCreator(String fullName, Integer countryId, String bio, String role) {
        withDatabaseRole(role, () -> jdbc.update("INSERT INTO creators(full_name,country_id,bio) VALUES(?,?,?)", fullName,countryId,bio));
    }

    @Transactional
    public void createGenre(String name, String role) {
        withDatabaseRole(role, () -> {
            Integer id=jdbc.queryForObject("SELECT COALESCE(MAX(genre_id),0)+1 FROM genres",Integer.class);
            jdbc.update("INSERT IGNORE INTO genres(genre_id,name) VALUES(?,?)",id,name);
        });
    }

    @Transactional
    public void createComicSchool(String name, String direction, String role) {
        withDatabaseRole(role, () -> {
            Integer id=jdbc.queryForObject("SELECT COALESCE(MAX(school_id),0)+1 FROM comic_schools",Integer.class);
            jdbc.update("INSERT IGNORE INTO comic_schools(school_id,name,default_reading_direction) VALUES(?,?,?)",id,name,direction);
        });
    }

    @Transactional
    public void createVolume(int seriesId, int volumeNumber, String title, String role) {
        withDatabaseRole(role, () -> jdbc.update("INSERT INTO volumes(series_id,volume_number,title) VALUES(?,?,?)",
                seriesId, volumeNumber, title));
    }

    private void withDatabaseRole(String applicationRole, Runnable action) {
        withDatabaseRoleResult(applicationRole, () -> {
            action.run();
            return null;
        });
    }

    private <T> T withDatabaseRoleResult(String applicationRole, Supplier<T> action) {
        String databaseRole = switch (applicationRole) {
            case "admin" -> "comic_admin";
            case "editor" -> "comic_editor";
            default -> throw new IllegalArgumentException("Bu işlem için geçerli bir rol gereklidir");
        };
        jdbc.execute("SET ROLE " + databaseRole);
        try {
            return action.get();
        } finally {
            jdbc.execute("SET ROLE DEFAULT");
        }
    }

    private void validatePageBounds(int limit, int offset) {
        if (limit < 1 || limit > 100 || offset < 0) {
            throw new IllegalArgumentException("Geçersiz sayfalama sınırları");
        }
    }
}
