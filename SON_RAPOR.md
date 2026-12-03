# BIL372 Veritabanı Sistemleri – Son Rapor

## Panelo: Çizgi Roman Kataloğu, Puanlama ve Okuma Kaydı Platformu

| | |
|---|---|
| **Ders** | BIL372 – Veritabanı Sistemleri |
| **Proje adı** | Panelo |
| **Grup üyeleri** | _Ad Soyad – Öğrenci No_ / _Ad Soyad – Öğrenci No_ / _Ad Soyad – Öğrenci No_ |
| **Teslim tarihi** | 3 Aralık 2026 |
| **VTYS** | MySQL 8.0 (InnoDB, utf8mb4) |
| **Uygulama** | Web uygulaması – Java 21, Spring Boot 3.3.6, Spring JDBC, Thymeleaf |

---

## İçindekiler
1. Gerçek Dünya Probleminin Tanımı
2. Gereksinim Analizi
3. Kavramsal Tasarım (EER Diyagramı)
4. Mantıksal Tasarım ve Şema Diyagramları
5. Tasarımın Uyarlanması
   - 5.1 Uygulama mimarisi ve JDBC erişimi
   - 5.2 Yazılım, donanım ortamı ve VTYS
   - 5.3 Tabloların oluşturulması
   - 5.4 Kısıtlar ve yabancı anahtar kuralları
   - 5.5 Tetikleyiciler (Trigger)
   - 5.6 Rol tabanlı erişim güvenliği (GRANT/REVOKE)
   - 5.7 Görüntüler (View)
   - 5.8 Veri yükleme (Bulk / Batch Insert)
   - 5.9 İndeksler
   - 5.10 Sorgu tasarımları, maliyet analizi ve indeks karşılaştırması
   - 5.11 Transaction yönetimi
6. Uygulama Programı Tanıtımı ve Örnek Kullanım
7. Sonuç
8. Referanslar
9. Ek: Teslim Edilen Dosyalar

---

## 1. Gerçek Dünya Probleminin Tanımı

Çizgi roman okurları bugün birbirinden kopuk birçok platform kullanmaktadır: manga için MyAnimeList/AniList, Kore manhwaları için Webtoon, Amerikan çizgi romanları için Comic Vine/League of Comic Geeks gibi siteler. Türk ve Franko-Belçika çizgi romanları ise bu platformlarda çoğunlukla hiç yer almaz. Bir okurun okuduğu tüm serileri **tek bir kütüphanede** toplaması, ilerlemesini bölüm bazında takip etmesi ve farklı ekoller arasında karşılaştırma yapması mümkün değildir.

**Panelo**, bu soruna yönelik geliştirilmiş, son kullanıcıya yönelik (B2C) bir çevrimiçi hizmettir. Manga, manhwa, manhua, Amerikan, Franko-Belçika ve Türk çizgi roman ekollerini tek bir katalogda birleştirir. Kullanıcılar:

- Serileri arayabilir, puana / yayın yılına / bölüm sayısına göre sıralayabilir,
- Serileri kişisel kütüphanelerine "okuyorum / okuyacağım / tamamladım / bıraktım" durumlarıyla ekleyebilir ve favorileyebilir,
- Bölüm bazında okuma kaydı (reading log) tutabilir,
- Serilere 1–10 arasında puan ve yorum verebilir.

Editörler katalog içeriğini (seri, cilt, bölüm, yayınevi, yazar/çizer, tür, ekol) yönetir; yöneticiler ise kullanıcı rolleri, hesap durumu ve yorum moderasyonundan sorumludur.

Bu tür bir platform zaman içinde çok yüksek hacimde **işlem verisi** (okuma kayıtları, puanlar, kütüphane hareketleri) biriktirir. Bu nedenle tasarımda indeksleme, toplu veri yükleme ve analitik sorgu performansı öncelikli olarak ele alınmıştır.

---

## 2. Gereksinim Analizi

### 2.1 Miniworld
Miniworld; çizgi roman serileri ve bunların ciltleri, bölümleri, yaratıcıları (yazar/çizer), yayınevleri, türleri, ekolleri ve ülkeleri ile bu katalogla etkileşime giren kullanıcılardan oluşur.

### 2.2 Mevcut sistemlerin özellikleri
| Sistem | Güçlü yön | Eksik yön |
|---|---|---|
| AniList / MyAnimeList | Geniş manga kataloğu, puanlama, liste takibi | Batı ve Türk çizgi romanları yok |
| Webtoon | Dikey okuma, manhwa odaklı | Tek yayıncı, kişisel kütüphane sınırlı |
| Comic Vine | Amerikan çizgi roman ansiklopedisi | Okuma takibi ve puanlama zayıf |

Panelo, bu sistemlerin ortak özelliklerini (katalog, liste, puan) ekol-bağımsız tek bir veri modelinde birleştirir. Katalog verisi bu açık kaynaklardan (AniList GraphQL API vb.) içe aktarılmıştır.

### 2.3 Fonksiyonel gereksinimler
| No | Gereksinim | Aktör |
|---|---|---|
| F1 | Kayıt olma, giriş/çıkış (BCrypt ile parola doğrulama) | Herkes |
| F2 | Katalogda arama ve sıralama (başlık, puan, yıl, bölüm sayısı) | Herkes |
| F3 | Seri detayı: kapak, ekol, yayınevi, ortalama puan, bölüm listesi | Herkes |
| F4 | Kütüphaneye ekleme, durum ve favori güncelleme | Okuyucu |
| F5 | Puan (1–10) ve yorum yazma / güncelleme | Okuyucu |
| F6 | Okuma kaydı oluşturma (başladım / bölüm okudum / bitirdim / bıraktım) | Okuyucu |
| F7 | Seri ekleme, düzenleme; bölüm, yayınevi, yaratıcı, tür, ekol ekleme | Editör, Admin |
| F8 | Seri silme, kullanıcı rolü değiştirme, hesap pasifleştirme, yorum silme | Admin |
| F9 | Ekol bazlı ve sıralamalı analitik raporlar | Herkes |

### 2.4 Fonksiyonel olmayan gereksinimler
- **Hacim:** Ana işlem tablolarında (reading_logs, reviews) en az 250.000 satır.
- **Performans:** Sık kullanılan erişim yolları için bileşik indeksler; analitik sorguların execution plan ile ölçülmesi.
- **Tutarlılık:** Birden fazla tabloyu etkileyen işlemlerin transaction içinde yürütülmesi.
- **Güvenlik:** Veritabanı seviyesinde rol tabanlı yetkilendirme; parolaların hash olarak saklanması; hassas sütunları gizleyen görünümler.
- **Uluslararasılaştırma:** Japonca, Korece, Çince ve Türkçe karakterler için `utf8mb4`.

### 2.5 İş kuralları
1. Her kullanıcının tam olarak bir rolü vardır (admin, editor, reader).
2. Bir kullanıcı aynı seriye yalnızca **bir** puan/yorum verebilir; tekrar puanlama mevcut kaydı günceller.
3. Puan 1 ile 10 arasında olmalıdır.
4. "Bölüm okudum" (`read_chapter`) tipindeki okuma kaydı mutlaka bir bölüme bağlı olmalı ve bu bölüm kaydın serisine ait olmalıdır.
5. "Bitirdim" (`finished`) kaydı oluşturulduğunda kütüphane durumu otomatik olarak `completed` yapılır.
6. Bir serinin bitiş yılı başlangıç yılından küçük olamaz; bölüm sayfa sayısı pozitif olmalıdır.
7. Seri silindiğinde ona bağlı cilt, bölüm, tür/yaratıcı eşleşmeleri, kütüphane girdileri, okuma kayıtları ve yorumlar da silinir.
8. Yayınevi veya ülke silindiğinde bağlı kayıtlar silinmez; ilgili alan `NULL` olur.
9. Bir role bağlı kullanıcı varken rol silinemez.

---

## 3. Kavramsal Tasarım (EER Diyagramı)

Tam EER diyagramı Chen notasyonunda çizilmiştir: [`EER_Diagram.svg`](EER_Diagram.svg) (kaynak: [`panelo_chen_eer.drawio`](panelo_chen_eer.drawio)).

![Panelo EER Diyagramı](EER_Diagram.svg)

### 3.1 Varlıklar ve öz nitelikler
| Varlık | Anahtar | Önemli öz nitelikler |
|---|---|---|
| ROLE | role_id | role_name (tekil) |
| USER | user_id | username (tekil), email (tekil), password_hash, birth_date, created_at, is_active |
| COUNTRY | country_id | name (tekil), iso_code (tekil) |
| PUBLISHER | publisher_id | name (tekil), founded_year, website |
| CREATOR | creator_id | full_name, birth_date, bio |
| COMIC_SCHOOL | school_id | name (tekil), default_reading_direction |
| GENRE | genre_id | name (tekil) |
| SERIES | series_id | title (tekil), original_title, description, status, start_year, end_year, reading_direction, age_rating, cover_path, anilist_id, average_score, chapter_count, volume_count |
| VOLUME (zayıf varlık) | (series_id, volume_number) | title, release_date, isbn |
| CHAPTER (zayıf varlık) | (series_id, chapter_number, language_code) | title, release_date, page_count |

### 3.2 İlişkiler
| İlişki | Varlıklar | Kardinalite | Katılım | İlişki öz nitelikleri |
|---|---|---|---|---|
| HAS_ROLE | ROLE – USER | 1 : N | USER tam | – |
| LOCATED_IN | COUNTRY – PUBLISHER | 1 : N | kısmi | – |
| FROM | COUNTRY – CREATOR | 1 : N | kısmi | – |
| CATEGORIZES | COMIC_SCHOOL – SERIES | 1 : N | SERIES tam | – |
| PUBLISHES | PUBLISHER – SERIES | 1 : N | kısmi | – |
| CONTAINS | SERIES – VOLUME | 1 : N | VOLUME tam (tanımlayıcı) | – |
| CONTAINS | SERIES – CHAPTER | 1 : N | CHAPTER tam (tanımlayıcı) | – |
| GROUPS | VOLUME – CHAPTER | 1 : N | kısmi | – |
| TAGGED_WITH | SERIES – GENRE | M : N | kısmi | – |
| CREDITED | SERIES – CREATOR | M : N | kısmi | credit_role (writer / artist / writer_artist) |
| LIBRARY_ENTRY | USER – SERIES | M : N | kısmi | list_status, is_favorite, added_at |
| REVIEWS | USER – SERIES | M : N (çift başına 1) | kısmi | rating, comment, created_at |
| READING_LOG | USER – SERIES – CHAPTER (opsiyonel) | 1 : N (olay) | kısmi | log_type, logged_at, note |

### 3.3 Uzmanlaşma / Kategorileme (EER)
- **USER** üst sınıfı, `role_id` öz niteliğine göre tanımlanan **ADMIN / EDITOR / READER** alt sınıflarına ayrılır (öz nitelik tanımlı, ayrık – disjoint, tam – total uzmanlaşma). Alt sınıflar ek öz nitelik taşımadığı için tek tablo + tip sütunu (`role_id`) yöntemiyle eşlenmiştir.
- **SERIES** üst sınıfı, `school_id` öz niteliğine göre **Manga / Manhwa / Manhua / Amerikan / Franko-Belçika / Türk** alt sınıflarına ayrılır (ayrık, tam). Her ekolün varsayılan okuma yönü (`RTL`, `VERTICAL`, `LTR`) ekol tablosunda tutulur.

### 3.4 Yapısal kısıtlar
- Bir SERIES en az bir COMIC_SCHOOL'a aittir (min = 1, max = 1).
- Bir CHAPTER bir VOLUME'a bağlı olmak zorunda değildir (min = 0) — özellikle haftalık yayınlanan ve henüz cilde toplanmamış bölümler için.
- Bir READING_LOG bir CHAPTER'a bağlı olmak zorunda değildir; ancak `log_type = 'read_chapter'` ise zorunludur (trigger ile sağlanır, bkz. 5.5).

---

## 4. Mantıksal Tasarım ve Şema Diyagramları

### 4.1 EER'den ilişkisel modele dönüşüm
| EER yapısı | Dönüşüm kuralı | Sonuç |
|---|---|---|
| Güçlü varlıklar | Her varlık bir tablo, anahtar → PK | roles, users, countries, publishers, creators, comic_schools, genres, series |
| Zayıf varlıklar (VOLUME, CHAPTER) | Vekil PK (`volume_id`, `chapter_id`) + kısmi anahtar için UNIQUE kısıt | `uq_volumes_series_number`, `uq_chapters_series_num_lang` |
| 1:N ilişkiler | N tarafına FK | users.role_id, series.school_id, series.publisher_id, chapters.volume_id, … |
| M:N ilişkiler | Ayrı ilişki tablosu, bileşik PK | series_genres, series_creators, library_entries |
| M:N + çift başına tek kayıt | Vekil PK + bileşik UNIQUE | reviews (`uq_reviews_user_series`) |
| Olay tipi ilişki (çoklu kayıt) | Vekil PK (BIGINT) + FK'lar | reading_logs |
| Uzmanlaşma | Tek tablo + tip öz niteliği | users.role_id, series.school_id |

### 4.2 İlişkisel şema
(PK altı çizili yerine **kalın**, FK → hedef tablo)

- **roles**(**role_id**, role_name)
- **users**(**user_id**, username, email, password_hash, role_id → roles, birth_date, created_at, is_active)
- **countries**(**country_id**, name, iso_code)
- **publishers**(**publisher_id**, name, country_id → countries, founded_year, website)
- **creators**(**creator_id**, full_name, birth_date, country_id → countries, bio)
- **comic_schools**(**school_id**, name, default_reading_direction)
- **genres**(**genre_id**, name)
- **series**(**series_id**, title, original_title, description, school_id → comic_schools, publisher_id → publishers, anilist_id, average_score, chapter_count, volume_count, status, start_year, end_year, reading_direction, age_rating, cover_path)
- **series_genres**(**series_id** → series, **genre_id** → genres)
- **series_creators**(**series_id** → series, **creator_id** → creators, **credit_role**)
- **volumes**(**volume_id**, series_id → series, volume_number, title, release_date, isbn)
- **chapters**(**chapter_id**, series_id → series, volume_id → volumes, chapter_number, language_code, title, release_date, page_count)
- **library_entries**(**user_id** → users, **series_id** → series, list_status, is_favorite, added_at)
- **reading_logs**(**log_id**, user_id → users, series_id → series, chapter_id → chapters, log_type, logged_at, note)
- **reviews**(**review_id**, user_id → users, series_id → series, rating, comment, created_at)

### 4.3 Şema diyagramı

```mermaid
erDiagram
    ROLES ||--o{ USERS : assigns
    COUNTRIES |o--o{ PUBLISHERS : hosts
    COUNTRIES |o--o{ CREATORS : originates
    COMIC_SCHOOLS ||--o{ SERIES : categorizes
    PUBLISHERS |o--o{ SERIES : publishes
    SERIES ||--o{ VOLUMES : contains
    SERIES ||--o{ CHAPTERS : contains
    VOLUMES |o--o{ CHAPTERS : groups
    USERS ||--o{ LIBRARY_ENTRIES : maintains
    SERIES ||--o{ LIBRARY_ENTRIES : listed_in
    USERS ||--o{ REVIEWS : writes
    SERIES ||--o{ REVIEWS : receives
    USERS ||--o{ READING_LOGS : creates
    SERIES ||--o{ READING_LOGS : tracks
    CHAPTERS |o--o{ READING_LOGS : optionally_links
    SERIES ||--o{ SERIES_GENRES : tagged_with
    GENRES ||--o{ SERIES_GENRES : describes
    SERIES ||--o{ SERIES_CREATORS : credited_in
    CREATORS ||--o{ SERIES_CREATORS : contributes

    ROLES { tinyint role_id PK
            varchar role_name UK }
    USERS { int user_id PK
            varchar username UK
            varchar email UK
            varchar password_hash
            tinyint role_id FK
            boolean is_active }
    COUNTRIES { smallint country_id PK
                varchar name UK
                char iso_code UK }
    PUBLISHERS { int publisher_id PK
                 varchar name UK
                 smallint country_id FK }
    CREATORS { int creator_id PK
               varchar full_name
               smallint country_id FK }
    COMIC_SCHOOLS { tinyint school_id PK
                    varchar name UK
                    enum default_reading_direction }
    GENRES { smallint genre_id PK
             varchar name UK }
    SERIES { int series_id PK
             varchar title UK
             tinyint school_id FK
             int publisher_id FK
             int anilist_id UK
             enum status }
    VOLUMES { int volume_id PK
              int series_id FK
              smallint volume_number
              varchar isbn UK }
    CHAPTERS { int chapter_id PK
               int series_id FK
               int volume_id FK
               decimal chapter_number
               char language_code }
    SERIES_GENRES { int series_id PK
                    smallint genre_id PK }
    SERIES_CREATORS { int series_id PK
                      int creator_id PK
                      enum credit_role PK }
    LIBRARY_ENTRIES { int user_id PK
                      int series_id PK
                      enum list_status
                      boolean is_favorite }
    READING_LOGS { bigint log_id PK
                   int user_id FK
                   int series_id FK
                   int chapter_id FK
                   enum log_type
                   datetime logged_at }
    REVIEWS { bigint review_id PK
              int user_id FK
              int series_id FK
              tinyint rating }
```

### 4.4 Normalizasyon

**Fonksiyonel bağımlılıklar (seçilmiş):**
- users: `user_id → username, email, password_hash, role_id, …`; `username → user_id`; `email → user_id`
- series: `series_id → title, school_id, publisher_id, status, …`; `title → series_id`; `anilist_id → series_id`
- chapters: `chapter_id → series_id, volume_id, chapter_number, language_code, …`; `(series_id, chapter_number, language_code) → chapter_id`
- reviews: `review_id → user_id, series_id, rating, comment, created_at`; `(user_id, series_id) → review_id`
- library_entries: `(user_id, series_id) → list_status, is_favorite, added_at`

| Normal form | Sağlanma şekli |
|---|---|
| **1NF** | Tüm sütunlar atomiktir. Çoklu değerli öz nitelikler (bir serinin türleri, yaratıcıları) ayrı ilişki tablolarına (`series_genres`, `series_creators`) taşınmıştır. Tekrarlayan grup yoktur. |
| **2NF** | Bileşik anahtarlı tablolarda (`library_entries`, `series_genres`, `series_creators`) anahtar dışı öz nitelikler anahtarın tamamına bağlıdır; örn. `list_status` yalnızca `user_id`'ye ya da yalnızca `series_id`'ye değil, ikilisine bağlıdır. Kısmi bağımlılık yoktur. |
| **3NF** | Geçişli bağımlılıklar ayrıştırılmıştır: rol adı `users` yerine `roles`'ta, ülke adı `publishers/creators` yerine `countries`'te, ekol adı ve varsayılan okuma yönü `series` yerine `comic_schools`'ta, yayınevi bilgileri `publishers`'ta tutulur. |
| **BCNF** | Her tablodaki tüm belirleyiciler (determinant) aday anahtardır: `username`, `email`, `title`, `anilist_id`, `iso_code` ve zayıf varlıkların kısmi anahtarları UNIQUE kısıtlarıyla aday anahtar olarak tanımlanmıştır. |

> **Bilinçli denormalizasyon:** `series.reading_direction`, ekolün varsayılan yönünden farklı olabilen seriler (örn. sola-sağa çevrilmiş manga baskıları) için seri düzeyinde tutulur; bu bir geçişli bağımlılık değil, seriye özgü bir öz niteliktir. `average_score`, `chapter_count`, `volume_count` sütunları AniList'ten gelen dış kaynak meta verisini saklar ve kullanıcı yorumlarından hesaplanan değerlerle karıştırılmaz.

---

## 5. Tasarımın Uyarlanması

### 5.1 Uygulama mimarisi ve JDBC erişimi

Uygulama **üç katmanlı** mimaride geliştirilmiştir:

```mermaid
flowchart LR
    A["Sunum Katmanı<br/>Thymeleaf şablonları + CSS<br/>(templates/*.html)"] --> B["İş Mantığı Katmanı<br/>PaneloController, AuthController<br/>PaneloService (@Transactional)"]
    B --> C["Veri Erişim Katmanı<br/>Spring JdbcTemplate<br/>HikariCP bağlantı havuzu"]
    C -->|"JDBC – MySQL Connector/J"| D[("MySQL 8.0<br/>panelo veritabanı")]
```

- **Sunum katmanı:** `src/main/resources/templates` altındaki Thymeleaf sayfaları (home, series, detail, library, login, admin, series-edit, analytics).
- **İş mantığı katmanı:** `PaneloController` ve `AuthController` HTTP isteklerini karşılar, oturumdaki role göre yetki kontrolü yapar; `PaneloService` iş kurallarını uygular ve transaction sınırlarını belirler.
- **Veri erişim katmanı:** ORM kullanılmamıştır; tüm SQL ifadeleri `JdbcTemplate` üzerinden **parametreli (PreparedStatement)** olarak çalıştırılır. Bu, SQL enjeksiyonunu engeller ve yazılan sorguların doğrudan kontrol edilmesini sağlar.
- **Bağlantı:** `jdbc:mysql://localhost:3306/panelo` adresine **JDBC** sürücüsü (`com.mysql.cj.jdbc.Driver`) ile `panelo_app` kullanıcısı üzerinden bağlanılır (`application.properties`).

### 5.2 Yazılım, donanım ortamı ve seçilen VTYS

| Bileşen | Sürüm / Açıklama |
|---|---|
| VTYS | MySQL Community Server 8.0 |
| Depolama motoru | InnoDB (FK, transaction, satır kilitleme desteği) |
| Karakter seti | utf8mb4 / utf8mb4_0900_ai_ci |
| Programlama dili | Java 21 |
| Çatı | Spring Boot 3.3.6 (spring-web, spring-jdbc, thymeleaf, validation) |
| JDBC sürücüsü | MySQL Connector/J |
| Parola hash | Spring Security Crypto – BCrypt |
| Derleme aracı | Maven 3.8+ |
| Veri betikleri | Python 3 (AniList içe aktarma, CSV üretimi) |
| IDE | IntelliJ IDEA |
| Sürüm kontrol | Git |
| İşletim sistemi | _Geliştirme: Windows 11 / Linux (Ubuntu) — ekip ortamına göre doldurunuz_ |
| Donanım | _İşlemci: …, RAM: … GB, Disk: SSD … GB — ekip ortamına göre doldurunuz_ |

**Neden MySQL 8?** Pencere fonksiyonları (`RANK`, `LAG`), CTE (`WITH`, `WITH RECURSIVE`), `CHECK` kısıtları, rol tabanlı yetkilendirme (`CREATE ROLE`), `EXPLAIN ANALYZE` ile gerçek çalışma planı ölçümü ve `LOAD DATA LOCAL INFILE` ile hızlı toplu yükleme özelliklerini tek bir açık kaynak sistemde sunmaktadır.

### 5.3 Tabloların oluşturulması

Tüm şema [`database/schema.sql`](database/schema.sql) dosyası ile tek seferde oluşturulur (sıra: veritabanı → tablolar → trigger'lar → indeksler → view'lar → başlangıç verisi → roller). Toplam **15 tablo** vardır:

| Grup | Tablolar |
|---|---|
| Referans / sözlük | roles, countries, comic_schools, genres |
| Katalog | publishers, creators, series, volumes, chapters, series_genres, series_creators |
| Kullanıcı | users |
| İşlem (yüksek hacimli) | library_entries, reading_logs, reviews |

Örnek – en yüksek hacimli işlem tablosu:

```sql
CREATE TABLE reading_logs (
    log_id      BIGINT       AUTO_INCREMENT PRIMARY KEY,
    user_id     INT          NOT NULL,
    series_id   INT          NOT NULL,
    chapter_id  INT          NULL,
    log_type    ENUM('started','read_chapter','finished','dropped') NOT NULL,
    logged_at   DATETIME     NOT NULL,
    note        VARCHAR(500) NULL,
    CONSTRAINT fk_rl_user    FOREIGN KEY (user_id)    REFERENCES users (user_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_rl_series  FOREIGN KEY (series_id)  REFERENCES series (series_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_rl_chapter FOREIGN KEY (chapter_id) REFERENCES chapters (chapter_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;
```

`log_id` için `BIGINT` seçilmiştir; çünkü okuma kayıtları platformun en hızlı büyüyen tablosudur ve `INT` sınırına (≈2,1 milyar) ulaşabilir.

### 5.4 Kısıtlar ve yabancı anahtar kuralları

**Anahtar ve tekil değer kısıtları**
| Tablo | Kısıt |
|---|---|
| users | `username` UNIQUE, `email` UNIQUE |
| countries | `name` UNIQUE, `iso_code` UNIQUE |
| publishers / genres / comic_schools / roles | `name` UNIQUE |
| series | `uq_series_title (title)`, `anilist_id` UNIQUE |
| volumes | `uq_volumes_series_number (series_id, volume_number)`, `uq_volumes_isbn (isbn)` |
| chapters | `uq_chapters_series_num_lang (series_id, chapter_number, language_code)` |
| reviews | `uq_reviews_user_series (user_id, series_id)` – kullanıcı başına seri başına tek yorum |

**Alan (domain) kısıtları**
| Kısıt | Tanım |
|---|---|
| `chk_reviews_rating` | `rating BETWEEN 1 AND 10` |
| `chk_series_years` | `end_year IS NULL OR start_year IS NULL OR end_year >= start_year` |
| `chk_chapters_pages` | `page_count IS NULL OR page_count > 0` |
| `chk_publishers_founded` | `founded_year IS NULL OR founded_year >= 1800` |
| ENUM alanlar | `status`, `reading_direction`, `age_rating`, `list_status`, `log_type`, `credit_role` yalnızca tanımlı değerleri alır |
| NOT NULL / DEFAULT | `created_at DEFAULT CURRENT_TIMESTAMP`, `is_active DEFAULT TRUE`, `is_favorite DEFAULT FALSE` |

**Yabancı anahtar silme/güncelleme kuralları ve iş mantığı gerekçeleri**
| FK | ON DELETE | ON UPDATE | Gerekçe |
|---|---|---|---|
| users.role_id → roles | **RESTRICT** | CASCADE | Kullanıcısı olan bir rolün silinmesi sistemi tutarsız bırakır; engellenir. |
| publishers.country_id → countries | **SET NULL** | CASCADE | Ülke kaydı silinse de yayınevi var olmaya devam eder. |
| creators.country_id → countries | **SET NULL** | CASCADE | Aynı gerekçe. |
| series.school_id → comic_schools | **RESTRICT** | CASCADE | Her seri bir ekole ait olmak zorundadır (tam katılım). |
| series.publisher_id → publishers | **SET NULL** | CASCADE | Yayınevi kapansa/silinse bile seri katalogda kalır. |
| series_genres, series_creators → series / genres / creators | **CASCADE** | CASCADE | Eşleşme kayıtları tek başına anlam taşımaz. |
| volumes.series_id, chapters.series_id → series | **CASCADE** | CASCADE | Zayıf varlıklar sahibi silindiğinde silinir. |
| chapters.volume_id → volumes | **SET NULL** | CASCADE | Cilt silinse de bölüm "ciltsiz bölüm" olarak kalır. |
| library_entries, reviews, reading_logs → users | **CASCADE** | CASCADE | Hesabını silen kullanıcının kişisel verileri de silinir (KVKK uyumu). |
| library_entries, reviews, reading_logs → series | **CASCADE** | CASCADE | Katalogdan kaldırılan seriye ait kullanıcı verileri anlamını yitirir. |
| reading_logs.chapter_id → chapters | **CASCADE** | CASCADE | Silinen bölüme ait okuma olayı silinir. |

> Uygulamada kullanıcılar fiziksel olarak silinmek yerine `is_active = FALSE` ile **pasifleştirilir** (soft delete). Böylece CASCADE ile veri kaybı yalnızca bilinçli yönetici işlemlerinde gerçekleşir.

### 5.5 Tetikleyiciler (Trigger)

CHECK kısıtları başka bir tabloya başvuramadığından, "okunan bölüm gerçekten o seriye mi ait?" kuralı `BEFORE INSERT` ve `BEFORE UPDATE` tetikleyicileriyle sağlanmıştır:

```sql
CREATE TRIGGER trg_reading_logs_bi
BEFORE INSERT ON reading_logs
FOR EACH ROW
BEGIN
    IF NEW.log_type = 'read_chapter' AND NEW.chapter_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'read_chapter kaydi icin chapter_id zorunludur';
    END IF;
    IF NEW.chapter_id IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM chapters c
                       WHERE c.chapter_id = NEW.chapter_id
                         AND c.series_id  = NEW.series_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'chapter_id belirtilen seriye ait degil';
    END IF;
END
```

Aynı kural uygulama katmanında (`PaneloService.saveReadingLog`) da kontrol edilerek kullanıcıya anlamlı hata mesajı döndürülür; veritabanı tetikleyicisi ise uygulama dışından gelebilecek hatalı verilere karşı son savunma hattıdır.

### 5.6 Rol tabanlı erişim güvenliği (GRANT / REVOKE)

Veritabanı seviyesinde üç rol tanımlanmıştır ve yetkiler **en az yetki prensibine** göre dağıtılmıştır:

```sql
CREATE ROLE IF NOT EXISTS 'comic_admin', 'comic_editor', 'comic_reader';
```

| Tablo grubu | comic_admin | comic_editor | comic_reader |
|---|---|---|---|
| roles, users | SELECT, INSERT, UPDATE, DELETE | – | – |
| Katalog (series, volumes, chapters, creators, publishers, genres, comic_schools, countries, series_genres, series_creators) | SELECT, INSERT, UPDATE, DELETE | SELECT, INSERT, UPDATE (**DELETE yok**) | SELECT |
| library_entries, reading_logs, reviews | SELECT, INSERT, UPDATE, DELETE | – | SELECT, INSERT, UPDATE, DELETE |
| v_series_catalog (view) | (tablolar üzerinden) | SELECT | SELECT |

Örnek yetkilendirmeler:
```sql
GRANT SELECT, INSERT, UPDATE ON panelo.series TO 'comic_editor';
GRANT SELECT ON panelo.series TO 'comic_reader';
GRANT SELECT ON panelo.v_series_catalog TO 'comic_editor', 'comic_reader';
GRANT SELECT, INSERT, UPDATE, DELETE ON panelo.reviews TO 'comic_reader';
```

Yetki geri alma (REVOKE) örneği – örneğin bir editörün yayınevi düzenleme yetkisinin kaldırılması:
```sql
REVOKE UPDATE ON panelo.publishers FROM 'comic_editor';
SHOW GRANTS FOR 'comic_editor';
```

Uygulama kullanıcısı:
```sql
CREATE USER IF NOT EXISTS 'panelo_app'@'localhost' IDENTIFIED BY 'panelo123';
GRANT 'comic_reader', 'comic_editor', 'comic_admin' TO 'panelo_app'@'localhost';
SET DEFAULT ROLE 'comic_reader' TO 'panelo_app'@'localhost';
```

Uygulama katmanında ise oturumdaki rol (`admin`, `editor`, `reader`) her yönetim isteğinde kontrol edilir: seri silme, rol değiştirme, hesap pasifleştirme ve yorum silme yalnızca **admin**'e; seri/bölüm/yayınevi/yaratıcı/tür ekleme ve düzenleme **admin ve editor**'e açıktır. Parolalar BCrypt ile hash'lenir; düz metin parola veritabanında tutulmaz.

### 5.7 Görüntüler (View)

| View | Amaç |
|---|---|
| `v_series_catalog` | Seri, ekol adı, yayınevi adı, ortalama puan (`avg_rating`) ve yorum sayısını tek sanal tabloda birleştirir. Katalog, detay ve kütüphane sayfaları bu view'ı kullanır; okuyucu rolüne yalnızca bu view üzerinden okuma imkânı tanınabilir. |
| `v_users_public` | Yalnızca aktif kullanıcıların `user_id`, `username`, `created_at` sütunlarını gösterir; `email` ve `password_hash` gibi hassas alanları gizler (güvenlik amaçlı view). |

```sql
CREATE OR REPLACE VIEW v_series_catalog AS
SELECT s.*, cs.name AS school_name, p.name AS publisher_name,
       ROUND(COALESCE(s.average_score,
             (SELECT AVG(r.rating) FROM reviews r WHERE r.series_id = s.series_id), 0), 2) AS avg_rating,
       (SELECT COUNT(*) FROM reviews r WHERE r.series_id = s.series_id) AS review_count
FROM series s
JOIN comic_schools cs ON cs.school_id = s.school_id
LEFT JOIN publishers p ON p.publisher_id = s.publisher_id;
```

### 5.8 Veri yükleme

Veri iki kaynaktan oluşur: **gerçek katalog verisi** ve **sentetik işlem verisi**.

**a) Gerçek katalog verisi**
| Betik | Açıklama |
|---|---|
| [`database/import_anilist.py`](database/import_anilist.py) | AniList GraphQL API'sinden popülerliğe göre ilk 500 manga/manhwa/manhua serisini çeker; ülke ve formata göre ekol atar; çok baytlı karakterleri güvenle aktarmak için metinleri `CONVERT(X'..' USING utf8mb4)` biçiminde yazar ve [`database/anilist_import.sql`](database/anilist_import.sql) dosyasını üretir. |
| [`import_open_data.py`](import_open_data.py) | AniList, Comic Vine (Amerikan çizgi roman), MangaDex (bölüm/cilt meta verisi) ve elle hazırlanmış [`extra_series.csv`](extra_series.csv) (Franko-Belçika, Türk) kaynaklarından katalog yükleyici. |
| [`database/custom_series.sql`](database/custom_series.sql) | Demo serileri için ek cilt ve bölüm verisi. |
| [`database/remove_duplicates.sql`](database/remove_duplicates.sql) | Farklı kaynaklardan gelen mükerrer seri başlıklarını tespit eder, ilişkili tüm kayıtları (kütüphane, yorum, tür, yaratıcı, cilt, bölüm, okuma kaydı) korunacak kayda yeniden bağlar, kopyaları siler ve ardından `uq_series_title` tekil kısıtını ekler. |

**b) Sentetik işlem verisi – Toplu yükleme (Bulk Insert)**

Tekli `INSERT` ifadeleriyle 500.000+ satır yüklemek her satır için ayrı ağ gidiş-dönüşü, ayrı log yazımı ve indeks güncellemesi gerektirdiğinden sistemi tıkar. Bu nedenle üç toplu yükleme yöntemi hazırlanmıştır:

1. **CSV + `LOAD DATA LOCAL INFILE` (ana yöntem):**
   [`database/generate_synthetic_files.py`](database/generate_synthetic_files.py) 62.500 kullanıcı, 300.000 okuma kaydı ve 250.000 yorum satırını CSV olarak üretir; [`database/load_synthetic_files.sql`](database/load_synthetic_files.sql) bunları MySQL'in en hızlı toplu yükleme komutu ile aktarır:
   ```sql
   LOAD DATA LOCAL INFILE '/tmp/panelo_load/logs.csv'
   INTO TABLE reading_logs
   CHARACTER SET utf8mb4
   FIELDS TERMINATED BY ',' ENCLOSED BY '"'
   LINES TERMINATED BY '\n'
   (user_id, series_id, @chapter_id, log_type, logged_at, note)
   SET chapter_id = NULLIF(@chapter_id, '');
   ```
   Kullanıcılar önce geçici tabloya (`tmp_users`) yüklenip `INSERT IGNORE … SELECT` ile asıl tabloya aktarılır; böylece tekil kısıt ihlali olan satırlar yüklemeyi durdurmadan atlanır.

2. **Çok satırlı `INSERT … SELECT` (Batch Insert):**
   [`database/batch_loading.sql`](database/batch_loading.sql) `WITH RECURSIVE` ile 10.000 satırı **tek bir SQL ifadesinde** üretip ekler.

3. **Python ile parametreli toplu ekleme:**
   [`generate_synthetic_data.py`](generate_synthetic_data.py) gerçek serilere ve bölümlere bağlı, tekrarlanabilir (`--seed`) kullanıcı, kütüphane, okuma kaydı ve yorum verisini `mysql-connector-python` ile toplu olarak yükler.

**Yükleme sonrası ölçülen hacim**
| Tablo | Satır sayısı |
|---|---|
| reading_logs | **300.000** |
| reviews | **250.002** |
| users | 62.500 sentetik + demo kullanıcılar |
| series | 501 |

### 5.9 İndeksler

PK ve UNIQUE kısıtlarının otomatik oluşturduğu indekslere ek olarak, uygulamanın sık kullandığı erişim yollarına göre aşağıdaki ikincil indeksler tanımlanmıştır:

| İndeks | Tablo (sütunlar) | Desteklediği sorgu |
|---|---|---|
| `idx_rl_user_time` | reading_logs (user_id, logged_at) | Kullanıcının okuma geçmişi, zamana göre sıralı (ORDER BY de indeksten karşılanır) |
| `idx_rl_series_time` | reading_logs (series_id, logged_at) | Seri bazlı okuma istatistikleri, ekol analizleri, JOIN'ler |
| `idx_ch_series_date` | chapters (series_id, release_date) | Seri detay sayfasındaki bölüm listesi |
| `idx_rev_series` | reviews (series_id) | Ortalama puan ve yorum sayısı alt sorguları (`v_series_catalog`) |
| `idx_rev_user_time` | reviews (user_id, created_at) | Kullanıcının yorum geçmişi |
| `idx_le_series_stat` | library_entries (series_id, list_status) | "Bu seriyi kaç kişi okuyor/tamamladı" sorguları |
| `idx_series_school` | series (school_id) | Ekol bazlı filtre ve gruplama |
| `idx_series_pub` | series (publisher_id) | Yayınevi bazlı gruplama |
| `ftx_series_title` | series (title) – FULLTEXT | Başlıkta tam metin arama |

**Tasarım ilkeleri:** Bileşik indekslerde eşitlik koşulu uygulanan sütun (`user_id`, `series_id`) başa, aralık/sıralama sütunu (`logged_at`) sona konmuştur. Böylece `WHERE user_id = ? ORDER BY logged_at DESC` sorgusu ek sıralama (filesort) yapmadan indeksten okunur. Yazma maliyetini artırmamak için yalnızca sorgu desenlerinde gerçekten kullanılan sütunlar indekslenmiştir.

### 5.10 Sorgu tasarımları, maliyet analizi ve indeks karşılaştırması

Beş analitik sorgu [`database/analytics.sql`](database/analytics.sql), bunların `EXPLAIN ANALYZE` sürümleri [`database/performance_test.sql`](database/performance_test.sql) dosyasındadır.

| # | Sorgu | JOIN | Alt sorgu / CTE | GROUP BY / HAVING | Pencere fonksiyonu |
|---|---|---|---|---|---|
| 1 | Ekol bazında en çok okunan seriler | reading_logs, series, comic_schools (3 tablo) | – | GROUP BY | – |
| 2 | Genel ortalamanın üstündeki seriler | series, reviews | Skaler alt sorgu (HAVING içinde) | GROUP BY + HAVING | – |
| 3 | Her kullanıcının en çok okuduğu tür | reading_logs, series_genres, genres (3 tablo) | Türetilmiş tablo (FROM alt sorgusu) | GROUP BY | `RANK() OVER (PARTITION BY …)` |
| 4 | En az 100 yorum alan yayınevleri | reviews, series, publishers (3 tablo) | – | GROUP BY + HAVING | – |
| 5 | Aylık okuma trendi ve önceki aya göre değişim | reading_logs | CTE (`WITH monthly`) | GROUP BY | `LAG() OVER (ORDER BY …)` |

**Sorgu 1 – Ekol bazında en çok okuma kaydı olan seriler**
```sql
SELECT s.series_id, s.title, cs.name AS school_name, COUNT(*) AS log_count
FROM reading_logs rl
JOIN series s         ON s.series_id = rl.series_id
JOIN comic_schools cs ON cs.school_id = s.school_id
GROUP BY s.series_id, s.title, cs.name
ORDER BY log_count DESC
LIMIT 10;
```
*Plan yorumu:* `reading_logs` üzerindeki gruplama `idx_rl_series_time` indeksinin ilk sütunu (`series_id`) üzerinden yapılabilir; `series` ve `comic_schools` PK üzerinden eq_ref erişimiyle birleşir.

**Sorgu 2 – Genel ortalamanın üstünde puan alan seriler**
```sql
SELECT s.title, ROUND(AVG(r.rating), 2) AS avg_rating
FROM series s
JOIN reviews r ON r.series_id = s.series_id
GROUP BY s.series_id, s.title
HAVING AVG(r.rating) > (SELECT AVG(r2.rating) FROM reviews r2)
ORDER BY avg_rating DESC;
```
*Plan yorumu:* İlişkisiz (uncorrelated) alt sorgu bir kez hesaplanır; `reviews` ile birleşim `idx_rev_series` üzerinden yapılır.

**Sorgu 3 – Her kullanıcının en çok okuduğu tür (pencere fonksiyonu)**
```sql
SELECT user_id, genre_name, genre_log_count
FROM (
  SELECT rl.user_id, g.name AS genre_name, COUNT(*) AS genre_log_count,
         RANK() OVER (PARTITION BY rl.user_id ORDER BY COUNT(*) DESC) AS ranking
  FROM reading_logs rl
  JOIN series_genres sg ON sg.series_id = rl.series_id
  JOIN genres g         ON g.genre_id  = sg.genre_id
  GROUP BY rl.user_id, g.genre_id, g.name
) ranked
WHERE ranking = 1;
```
*Plan yorumu:* En maliyetli sorgudur; 300.000 okuma kaydı seri başına birden fazla türle çarpıldığından ara sonuç büyür, ardından gruplama ve pencere sıralaması için geçici tablo kullanılır.

**Sorgu 4 – En az 100 yorum alan yayınevleri**
```sql
SELECT p.name, COUNT(*) AS review_count, ROUND(AVG(r.rating), 2) AS avg_rating
FROM reviews r
JOIN series s     ON s.series_id    = r.series_id
JOIN publishers p ON p.publisher_id = s.publisher_id
GROUP BY p.publisher_id, p.name
HAVING COUNT(*) >= 100
ORDER BY avg_rating DESC;
```
*Plan yorumu:* `idx_series_pub` ve `idx_rev_series` sayesinde küçük tablolardan (publishers → series) başlayıp büyük tabloya (reviews) indeksli iç içe döngü ile erişilebilir.

**Sorgu 5 – Aylık okuma trendi (CTE + LAG)**
```sql
WITH monthly AS (
  SELECT DATE_FORMAT(logged_at, '%Y-%m') AS month, COUNT(*) AS log_count
  FROM reading_logs
  GROUP BY DATE_FORMAT(logged_at, '%Y-%m')
)
SELECT month, log_count,
       LAG(log_count) OVER (ORDER BY month)             AS previous_month,
       log_count - LAG(log_count) OVER (ORDER BY month) AS monthly_change
FROM monthly
ORDER BY month;
```
*Plan yorumu:* `logged_at` bir fonksiyon içinde kullanıldığı için indeks kullanılamaz ve tam tablo taraması yapılır; bu sorgu, fonksiyon uygulanmış sütunların indeks kullanımını engellediğini göstermek için de örnek teşkil eder.

Uygulamanın **Analitik** sayfasında ayrıca iki sorgu canlı olarak çalıştırılır (`PaneloService.analytics()` ve `fiveAnalytics()`): ekol bazında okuma sayısı, tekil okuyucu sayısı (`COUNT(DISTINCT)`) ve ortalama puan; ayrıca her ekol içinde serilerin okuma sayısına göre `RANK() OVER (PARTITION BY school_id …)` sıralaması. Her iki sorgu da türetilmiş tablolarla (alt sorgu) 3+ tabloyu birleştirir.

#### İndeks performans karşılaştırması

İndeksin etkisini ölçmek için [`database/index_comparison_safe.sql`](database/index_comparison_safe.sql) betiği aynı sorguyu **indeks varken → indeks kaldırıldıktan sonra → indeks yeniden oluşturulduktan sonra** `EXPLAIN ANALYZE` ile çalıştırır:

```sql
EXPLAIN ANALYZE
SELECT user_id, series_id, logged_at
FROM reading_logs
WHERE user_id BETWEEN 100 AND 5000
ORDER BY logged_at DESC
LIMIT 100;
```

| Durum | Optimizer maliyeti (cost) |
|---|---|
| `idx_benchmark_user (user_id, logged_at)` mevcut | **21.312** |
| İndeks kaldırıldı (`DROP INDEX`) | **22.730** |
| İndeks yeniden oluşturuldu | **21.312** |

İndeks, bu aralık sorgusunda tahmini maliyeti yaklaşık **%6,2** düşürmüştür. Kazancın sınırlı olmasının nedeni sorgunun geniş bir aralık (`user_id` 100–5000, tablonun önemli bir bölümü) taraması ve sıralamanın `user_id` yerine yalnızca `logged_at` üzerinden yapılmasıdır; optimizer bu durumda indeks aralık taramasıyla tam tablo taraması arasındaki farkı küçük görür. Eşitlik koşullu sorgularda (`WHERE user_id = ? ORDER BY logged_at DESC`, README'deki örnek) indeks hem filtrelemeyi hem sıralamayı karşıladığından fark çok daha belirgindir ve demo sırasında bu sorgu üzerinden gösterilecektir.

[`database/index_comparison.sql`](database/index_comparison.sql) betiği aynı karşılaştırmayı şemadaki asıl `idx_rl_user_time` indeksi üzerinde ve `idx_rl_series_time` kullanan seri bazlı sorguyla tekrarlar.

### 5.11 Transaction yönetimi

Birden fazla tabloyu etkileyen işlemler `BEGIN / COMMIT / ROLLBACK` semantiğiyle yürütülür.

**Uygulama katmanında:** `PaneloService` içindeki yazma metotları Spring'in `@Transactional` açıklamasıyla işaretlenmiştir. Spring, metot başında JDBC bağlantısında `autocommit = false` yapar (BEGIN), metot başarıyla biterse **COMMIT**, çalışma zamanı hatası fırlatılırsa **ROLLBACK** uygular. En kritik örnek okuma kaydıdır:

```java
@Transactional
public void saveReadingLog(int userId, int seriesId, Integer chapterId, String logType, String note) {
    // 1) İş kuralı kontrolleri (bölüm bu seriye ait mi?)
    // 2) reading_logs tablosuna kayıt
    jdbc.update("INSERT INTO reading_logs(user_id,series_id,chapter_id,log_type,logged_at,note) VALUES(?,?,?,?,NOW(),?)",
                userId, seriesId, chapterId, logType, note);
    // 3) "finished" ise library_entries tablosunu güncelle
    if ("finished".equals(logType)) {
        jdbc.update("UPDATE library_entries SET list_status='completed' WHERE user_id=? AND series_id=?",
                    userId, seriesId);
    }
}
```
Okuma kaydı eklenip kütüphane güncellemesi başarısız olursa her iki değişiklik de geri alınır; böylece "bitirdim kaydı var ama kütüphanede hâlâ okuyor görünüyor" tutarsızlığı oluşmaz.

**Veritabanı seviyesinde kanıt:** [`database/transaction_test.sql`](database/transaction_test.sql)
```sql
-- Başarılı işlem
START TRANSACTION;
INSERT INTO library_entries(user_id,series_id,list_status,is_favorite,added_at)
VALUES(1,1,'reading',TRUE,CURRENT_TIMESTAMP)
ON DUPLICATE KEY UPDATE list_status='reading', is_favorite=TRUE;
INSERT INTO reading_logs(user_id,series_id,chapter_id,log_type,logged_at,note)
VALUES(1,1,NULL,'started',NOW(),'Transaction success demo');
COMMIT;

-- Geri alınan işlem
START TRANSACTION;
INSERT INTO reading_logs(user_id,series_id,chapter_id,log_type,logged_at,note)
VALUES(1,1,NULL,'started',NOW(),'Rollback demo');
UPDATE library_entries SET list_status='completed' WHERE user_id=1 AND series_id=1;
ROLLBACK;
```
| Adım | Sonuç |
|---|---|
| COMMIT sonrası | 'Transaction success demo' kaydı mevcut, `list_status = 'reading'` |
| ROLLBACK sonrası | 'Rollback demo' kaydı **yok** (0), `list_status` hâlâ `'reading'` (güncelleme geri alındı) |

---

## 6. Uygulama Programı Tanıtımı ve Örnek Kullanım

### 6.1 Kurulum
```bash
mysql -u root -p < database/schema.sql                    # şema, roller, başlangıç verisi
mysql -u root -p < database/anilist_import.sql            # gerçek katalog (500 seri)
mysql -u root -p < database/auth_seed.sql                 # demo hesap parolaları (BCrypt)
python3 database/generate_synthetic_files.py              # sentetik CSV üretimi
mysql --local-infile=1 -u root -p < database/load_synthetic_files.sql   # toplu yükleme
mvn spring-boot:run                                       # uygulama → http://localhost:8080
```

### 6.2 Sayfalar ve menüler
| URL | Sayfa | Erişim | İşlev |
|---|---|---|---|
| `/` | Ana sayfa | Herkes | Öne çıkan seriler |
| `/series?q=&sort=` | Katalog | Herkes | Arama; başlık / puan / en yeni / bölüm sayısına göre sıralama |
| `/series/{id}` | Seri detayı | Herkes (formlar giriş gerektirir) | Kapak, ekol, yayınevi, ortalama puan, bölüm listesi; puan/yorum ve okuma kaydı formları |
| `/library` | Kütüphanem | Okuyucu | Kütüphane listesi, durum ve favori güncelleme |
| `/analytics` | Analitik | Herkes | Ekol bazlı istatistikler ve ekol içi sıralama |
| `/login` | Giriş / Kayıt | Herkes | Oturum açma ve yeni okuyucu hesabı oluşturma |
| `/admin` | Yönetim paneli | Editör, Admin | Seri/bölüm/yayınevi/yaratıcı/tür/ekol ekleme; kullanıcı ve yorum yönetimi |
| `/admin/series/{id}/edit` | Seri düzenleme | Editör, Admin | Seri bilgilerini güncelleme |

### 6.3 Demo hesapları
| Rol | Kullanıcı adı | Parola |
|---|---|---|
| Admin | demo_admin | panelo123 |
| Editör | demo_editor | panelo123 |
| Okuyucu | demo_reader | panelo123 |

### 6.4 Örnek kullanım senaryosu
1. **Kayıt / giriş:** Kullanıcı `/login` sayfasından kayıt olur. Parola BCrypt ile hash'lenir, kullanıcı `reader` rolüyle `users` tablosuna eklenir (`INSERT` – transaction içinde).
2. **Keşif:** `/series` sayfasında "one" araması yapılır ve sonuçlar puana göre sıralanır (`v_series_catalog` view'ı üzerinden parametreli `LIKE` sorgusu).
3. **Kütüphaneye ekleme:** Seri detayından "Okuyorum" durumu ve favori seçilir → `library_entries` tablosuna `INSERT … ON DUPLICATE KEY UPDATE`.
4. **Okuma kaydı:** "Bölüm okudum" seçilip bölüm işaretlenir → uygulama ve trigger bölümün seriye ait olduğunu doğrular, `reading_logs`'a eklenir.
5. **Bitirme:** "Bitirdim" kaydı oluşturulur → aynı transaction içinde `reading_logs` eklenir ve `library_entries.list_status = 'completed'` yapılır.
6. **Puanlama:** 9/10 puan ve yorum verilir → `reviews` tablosuna eklenir; tekrar puanlanırsa `uq_reviews_user_series` sayesinde mevcut kayıt güncellenir. Serinin ortalama puanı view üzerinden anında güncellenir.
7. **Editör işlemleri:** `demo_editor` ile `/admin` sayfasından yeni bir Türk çizgi roman serisi ve bölümü eklenir; seri bilgileri düzenlenir. Editör seri **silemez**.
8. **Admin işlemleri:** `demo_admin` uygunsuz bir yorumu siler, bir kullanıcıyı pasifleştirir (`is_active = FALSE`; kullanıcı artık giriş yapamaz) veya rolünü editöre yükseltir.
9. **Analitik:** `/analytics` sayfasında ekol bazlı okuma sayıları, tekil okuyucu sayıları, ortalama puanlar ve ekol içi seri sıralaması görüntülenir.

> _Ekran görüntüleri: Ana sayfa, katalog, seri detayı, kütüphane, yönetim paneli ve analitik sayfalarının görüntüleri buraya eklenecektir._

---

## 7. Sonuç

Bu projede, farklı çizgi roman ekollerini tek bir katalogda birleştiren **Panelo** platformu için gereksinim analizinden çalışan bir web uygulamasına kadar uçtan uca bir veritabanı sistemi geliştirilmiştir.

**Kazanımlar**
- Gerçek dünya problemi EER modeliyle (zayıf varlıklar, M:N ilişkiler, öz nitelik tanımlı uzmanlaşma) modellenmiş ve BCNF'ye kadar normalize edilmiş 15 tabloluk ilişkisel şemaya dönüştürülmüştür.
- İş kuralları; PK/UNIQUE/CHECK/ENUM kısıtları, iş mantığına uygun `CASCADE / SET NULL / RESTRICT` kuralları ve tablolar arası kontrol için trigger'larla veritabanı seviyesinde güvence altına alınmıştır.
- AniList açık verisinden 500 gerçek seri içe aktarılmış; 300.000 okuma kaydı ve 250.000 yorum `LOAD DATA LOCAL INFILE` ile toplu olarak yüklenmiştir.
- Sorgu desenlerine göre bileşik indeksler tasarlanmış, etkileri `EXPLAIN ANALYZE` ile ölçülmüştür.
- JOIN, alt sorgu, CTE, GROUP BY/HAVING ve pencere fonksiyonları (`RANK`, `LAG`) içeren analitik sorgular yazılmıştır.
- Veritabanı rolleri ve `GRANT/REVOKE` ile en az yetki prensibi, uygulama katmanında da oturum tabanlı rol kontrolü ve BCrypt parola güvenliği sağlanmıştır.
- Üç katmanlı Spring Boot uygulaması JDBC üzerinden veritabanına erişmekte; çok tablolu işlemler `@Transactional` ile atomik olarak yürütülmektedir.

**Karşılaşılan zorluklar**
- Farklı kaynaklardan gelen mükerrer seri başlıkları, ilişkili verileri kaybetmeden birleştirilmek zorunda kalınmıştır (`remove_duplicates.sql`).
- Japonca/Korece başlıkların bozulmadan aktarılması için utf8mb4 ve hex-kodlu metin aktarımı kullanılmıştır.
- Satır satır çalışan saklı yordamla veri üretimi çok yavaş kaldığından CSV + `LOAD DATA` yöntemine geçilmiştir.

**Gelecek çalışmalar**
- Kullanıcının okuma geçmişine dayalı öneri sistemi (benzer kullanıcılar / türler).
- Okuma kayıtlarının tarihe göre bölümlenmesi (`PARTITION BY RANGE`) ile büyük hacimde arşivleme.
- `v_series_catalog` içindeki ilişkili alt sorgular yerine özet tablo / materyalize sonuçlar ile katalog performansının artırılması.
- Mobil istemci ve REST API.

---

## 8. Referanslar

1. Elmasri, R., & Navathe, S. B. *Fundamentals of Database Systems* (7th ed.). Pearson.
2. Oracle. *MySQL 8.0 Reference Manual*. https://dev.mysql.com/doc/refman/8.0/en/
   - CREATE ROLE / GRANT / REVOKE, LOAD DATA, EXPLAIN ANALYZE, Window Functions, CHECK Constraints
3. Oracle. *MySQL Connector/J Developer Guide*. https://dev.mysql.com/doc/connector-j/en/
4. VMware / Broadcom. *Spring Boot Reference Documentation 3.3*. https://docs.spring.io/spring-boot/
5. *Spring Framework – Data Access with JDBC & Transaction Management*. https://docs.spring.io/spring-framework/reference/data-access.html
6. *Thymeleaf Documentation*. https://www.thymeleaf.org/documentation.html
7. *AniList GraphQL API Documentation*. https://docs.anilist.co/
8. *Comic Vine API*. https://comicvine.gamespot.com/api/
9. *MangaDex API Documentation*. https://api.mangadex.org/docs/

---

## 9. Ek: Teslim Edilen Dosyalar

| Dosya | İçerik |
|---|---|
| `EER_Diagram.svg`, `panelo_chen_eer.drawio` | EER diyagramı (Chen notasyonu) |
| `database/EER_DIAGRAM.md`, `database/EER_ER_NOTES.md` | Şema diyagramı ve eşleme notları |
| `database/schema.sql` | Tablolar, kısıtlar, trigger'lar, indeksler, view'lar, roller ve yetkiler |
| `database/anilist_import.sql`, `database/import_anilist.py`, `import_open_data.py`, `extra_series.csv`, `database/custom_series.sql` | Gerçek katalog verisi ve içe aktarma betikleri |
| `database/remove_duplicates.sql` | Mükerrer kayıt temizliği |
| `database/generate_synthetic_files.py`, `database/load_synthetic_files.sql`, `database/batch_loading.sql`, `database/generate_synthetic.sql`, `generate_synthetic_data.py` | Sentetik veri üretimi ve toplu yükleme |
| `database/analytics.sql` | Beş analitik sorgu |
| `database/performance_test.sql`, `database/index_comparison.sql`, `database/index_comparison_safe.sql` | Execution plan ve indeks karşılaştırmaları |
| `database/transaction_test.sql` | COMMIT / ROLLBACK kanıtı |
| `database/auth_seed.sql` | Demo hesaplar için BCrypt parola hash'leri |
| `src/main/java/com/panelo/**` | Spring Boot uygulaması (controller, service, config) |
| `src/main/resources/templates/**`, `static/**` | Thymeleaf arayüzü ve stiller |
| `pom.xml`, `README.md` | Derleme yapılandırması ve kurulum talimatları |
