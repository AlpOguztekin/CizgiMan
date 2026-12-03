# Normalization Analysis (1NF, 2NF, 3NF, and BCNF)

## EER Structural Summary (from `EER_Diagram.svg`)

- **Strong entities**: `COUNTRY`, `PUBLISHER`, `CREATOR`, `COMIC_SCHOOL`, `GENRE`, `SERIES`, `ROLE`, `USER`, `READING_LOG`
- **Weak entities**:
  - `VOLUME` — identifying relationship `HAS_VOLUME` with `SERIES` (1:N total); partial key `volume_id` → composite PK `(series_id, volume_id)`
  - `CHAPTER` — identifying relationship `HAS_CHAPTER` with `SERIES` (1:N total); partial key `chapter_id` → composite PK `(series_id, chapter_id)`
- **Multivalued attribute**: `credit_role` (double ellipse) on `CREATED_BY` (`SERIES` M:N `CREATOR`)
- **Derived attributes**: `avg_rating`, `review_count` (dashed ellipses) on `SERIES` *(regular stored attributes on `SERIES` also include `chapter_count` and `volume_count`)*
- **Disjoint, total specializations (`d`, double line)**:
  - `USER` → `ADMIN` (`'admin'`) | `EDITOR` (`'editor'`) | `READER` (`'reader'`) on `role_id` *(no subclass-specific attributes or relationships; mapped directly via `USER.role_id` FK)*
  - `READING_LOG` → `CHAPTER_READ_LOG` (`'read_chapter'`, with total N:1 relationship `READS_CHAPTER` → `CHAPTER`) | `SERIES_EVENT_LOG` (`'started' | 'finished' | 'dropped'`)

---

## 1. First Normal Form (1NF) — [`1NF.svg`](1NF.svg)

**Rule:** Every column holds only atomic values, there are no repeating groups or multivalued attributes, and every table has a Primary Key.

**Transformations applied (UNF → 1NF):**
- Flattened the **multivalued attribute `credit_role`** on `CREATED_BY` into atomic rows with composite PK `(series_id, creator_id, credit_role)`.
- Flattened repeating M:N and 1:N groups (`HAS_GENRE`, `HAS_VOLUME`, `HAS_CHAPTER`, `LIBRARY_ENTRY`, `REVIEWS`, `READING_LOG`) into atomic relations, forming weak-entity composite PKs `(series_id, volume_id)` and `(series_id, chapter_id)`.

| Table (1NF) | Primary Key (PK) | Foreign Keys (FK) | Other Attributes | Remaining Violations |
| :--- | :--- | :--- | :--- | :--- |
| **`SERIES_1NF`** | `series_id` | — | `title`, `original_title`, `description`, `status`, `start_year`, `end_year`, `reading_direction`, `age_rating`, `cover_path`, `chapter_count`, `volume_count`, `avg_rating` *(derived)*, `review_count` *(derived)*, `school_id`, `school_name`, `default_reading_direction`, `publisher_id`, `publisher_name`, `founded_year`, `website`, `pub_country_id`, `pub_country_name`, `pub_country_iso` | Transitive FDs (3NF) + derived attributes |
| **`SERIES_GENRE_1NF`** | `(series_id, genre_id)` | `series_id → SERIES_1NF.series_id` | `genre_name` | Partial FD: `genre_id → genre_name` (2NF) |
| **`SERIES_CREATOR_1NF`** | `(series_id, creator_id, credit_role)` | `series_id → SERIES_1NF.series_id` | `full_name`, `birth_date`, `bio`, `country_id`, `country_name`, `iso_code` | Partial FD on `creator_id` (2NF) + Transitive FD via `country_id` (3NF) |
| **`VOLUME_1NF`** | `(series_id, volume_id)` | `series_id → SERIES_1NF.series_id` | `volume_number`, `title`, `release_date`, `isbn` | Already satisfies 2NF–BCNF |
| **`CHAPTER_1NF`** | `(series_id, chapter_id)` | `series_id → SERIES_1NF.series_id`, `(series_id, volume_id) → VOLUME_1NF(series_id, volume_id)` (nullable) | `chapter_number`, `language_code`, `title`, `release_date`, `page_count` | Already satisfies 2NF–BCNF |
| **`USER_1NF`** | `user_id` | — | `username`, `email`, `password_hash`, `birth_date`, `created_at`, `is_active`, `role_id`, `role_name` | Transitive FD: `user_id → role_id → role_name` (3NF) |
| **`LIBRARY_ENTRY_1NF`** | `(user_id, series_id)` | `user_id → USER_1NF.user_id`, `series_id → SERIES_1NF.series_id` | `list_status`, `is_favorite`, `added_at` | Already satisfies 2NF–BCNF |
| **`REVIEW_1NF`** | `review_id` | `user_id → USER_1NF.user_id`, `series_id → SERIES_1NF.series_id` | `rating`, `comment`, `created_at` | Already satisfies 2NF–BCNF |
| **`READING_LOG_1NF`** | `log_id` | `user_id → USER_1NF.user_id`, `series_id → SERIES_1NF.series_id`, `(series_id, chapter_id) → CHAPTER_1NF(series_id, chapter_id)` (nullable) | `log_type`, `logged_at`, `note` | Subtype dependency (`chapter_id` only applies when `log_type = 'read_chapter'`) |

---

## 2. Second Normal Form (2NF) — [`2NF.svg`](2NF.svg)

**Rule:** Must be in 1NF, and no non-prime attribute may be **partially dependent** on any proper subset of a candidate key.

**Transformations applied (1NF → 2NF):**
1. **`SERIES_GENRE_1NF`**: Removed partial FD `genre_id → genre_name` → decomposed into **`GENRE`** and **`SERIES_GENRE`**.
2. **`SERIES_CREATOR_1NF`**: Removed partial FD `creator_id → full_name, birth_date, bio, country_id, country_name, iso_code` → decomposed into **`CREATOR_2NF`** and **`SERIES_CREATOR`**.
3. Verified full functional dependency on all remaining composite keys (`VOLUME`, `CHAPTER`, `LIBRARY_ENTRY`).

| Table (2NF) | Primary Key (PK) | Foreign Keys (FK) | Other Attributes | Status |
| :--- | :--- | :--- | :--- | :--- |
| **`SERIES_2NF`** | `series_id` | — | `title`, `original_title`, `description`, `status`, `start_year`, `end_year`, `reading_direction`, `age_rating`, `cover_path`, `chapter_count`, `volume_count`, `avg_rating` *(derived)*, `review_count` *(derived)*, `school_id`, `school_name`, `default_reading_direction`, `publisher_id`, `publisher_name`, `founded_year`, `website`, `pub_country_id`, `pub_country_name`, `pub_country_iso` | Needs 3NF |
| **`GENRE`** *(new)* | `genre_id` | — | `name` | BCNF ✓ |
| **`SERIES_GENRE`** *(new)* | `(series_id, genre_id)` | `series_id → SERIES_2NF.series_id`, `genre_id → GENRE.genre_id` | *(none — all-key)* | BCNF ✓ |
| **`CREATOR_2NF`** *(new)* | `creator_id` | — | `full_name`, `birth_date`, `bio`, `country_id`, `country_name`, `iso_code` | Needs 3NF |
| **`SERIES_CREATOR`** *(new)* | `(series_id, creator_id, credit_role)` | `series_id → SERIES_2NF.series_id`, `creator_id → CREATOR_2NF.creator_id` | *(none — all-key)* | BCNF ✓ |
| **`VOLUME`** | `(series_id, volume_id)` | `series_id → SERIES_2NF.series_id` | `volume_number`, `title`, `release_date`, `isbn` | BCNF ✓ |
| **`CHAPTER`** | `(series_id, chapter_id)` | `series_id → SERIES_2NF.series_id`, `(series_id, volume_id) → VOLUME(series_id, volume_id)` (nullable) | `chapter_number`, `language_code`, `title`, `release_date`, `page_count` | BCNF ✓ |
| **`USER_2NF`** | `user_id` | — | `username`, `email`, `password_hash`, `birth_date`, `created_at`, `is_active`, `role_id`, `role_name` | Needs 3NF |
| **`LIBRARY_ENTRY`** | `(user_id, series_id)` | `user_id → USER_2NF.user_id`, `series_id → SERIES_2NF.series_id` | `list_status`, `is_favorite`, `added_at` | BCNF ✓ |
| **`REVIEW`** | `review_id` | `user_id → USER_2NF.user_id`, `series_id → SERIES_2NF.series_id` | `rating`, `comment`, `created_at` | BCNF ✓ |
| **`READING_LOG_2NF`** | `log_id` | `user_id → USER_2NF.user_id`, `series_id → SERIES_2NF.series_id`, `(series_id, chapter_id) → CHAPTER(series_id, chapter_id)` (nullable) | `log_type`, `logged_at`, `note` | Specialize in 3NF |

---

## 3. Third Normal Form (3NF) — [`3NF.svg`](3NF.svg)

**Rule:** Must be in 2NF, with no transitive dependencies on non-prime attributes (`X → Y` requires `X` to be a superkey or `Y` to be prime). Derived attributes are excluded from base tables.

**Transformations applied (2NF → 3NF):**
1. **`USER_2NF`**: Removed `user_id → role_id → role_name` → created **`ROLE`** and **`USER`**.
2. **`SERIES_2NF`**:
   - Removed `series_id → school_id → school_name, default_reading_direction` → created **`COMIC_SCHOOL`**. *(Note: `SERIES.reading_direction` remains in `SERIES` because a series may override its school's default reading direction.)*
   - Removed `series_id → publisher_id → publisher_name, founded_year, website, pub_country_id` → created **`PUBLISHER`**.
   - Removed `pub_country_id → pub_country_name, pub_country_iso` → created **`COUNTRY`**.
   - Removed derived attributes `avg_rating` and `review_count` (computed dynamically from `REVIEW`). `chapter_count` and `volume_count` are regular attributes in `EER_Diagram.svg` and remain on `SERIES`.
3. **`CREATOR_2NF`**: Removed `creator_id → country_id → country_name, iso_code` → linked **`CREATOR.country_id`** to **`COUNTRY`**.
4. **`READING_LOG_2NF`**: Applied the disjoint total specialization (`d`, double line on `log_type`) into **`READING_LOG`**, **`SERIES_EVENT_LOG`**, and **`CHAPTER_READ_LOG`**. Because the specialization is disjoint and total, every log belongs to a `SERIES` without duplicating `series_id` across superclass and subclass: `SERIES_EVENT_LOG` references `SERIES(series_id)` directly and `CHAPTER_READ_LOG` references `CHAPTER(series_id, chapter_id)` via composite FK.

| Table (3NF) | Primary Key (PK) | Foreign Keys (FK) | Other Attributes |
| :--- | :--- | :--- | :--- |
| **`COUNTRY`** | `country_id` | — | `name`, `iso_code` |
| **`ROLE`** | `role_id` | — | `role_name` |
| **`COMIC_SCHOOL`** | `school_id` | — | `name`, `default_reading_direction` |
| **`GENRE`** | `genre_id` | — | `name` |
| **`PUBLISHER`** | `publisher_id` | `country_id → COUNTRY.country_id` (nullable) | `name`, `founded_year`, `website` |
| **`CREATOR`** | `creator_id` | `country_id → COUNTRY.country_id` (nullable) | `full_name`, `birth_date`, `bio` |
| **`SERIES`** | `series_id` | `school_id → COMIC_SCHOOL.school_id`, `publisher_id → PUBLISHER.publisher_id` (nullable) | `title`, `original_title`, `description`, `status`, `start_year`, `end_year`, `reading_direction`, `age_rating`, `cover_path`, `chapter_count`, `volume_count` |
| **`SERIES_GENRE`** | `(series_id, genre_id)` | `series_id → SERIES.series_id`, `genre_id → GENRE.genre_id` | *(none)* |
| **`SERIES_CREATOR`** | `(series_id, creator_id, credit_role)` | `series_id → SERIES.series_id`, `creator_id → CREATOR.creator_id` | *(none)* |
| **`VOLUME`** | `(series_id, volume_id)` | `series_id → SERIES.series_id` | `volume_number`, `title`, `release_date`, `isbn` |
| **`CHAPTER`** | `(series_id, chapter_id)` | `series_id → SERIES.series_id`, `(series_id, volume_id) → VOLUME(series_id, volume_id)` (nullable) | `chapter_number`, `language_code`, `title`, `release_date`, `page_count` |
| **`USER`** | `user_id` | `role_id → ROLE.role_id` | `username`, `email`, `password_hash`, `birth_date`, `created_at`, `is_active` |
| **`LIBRARY_ENTRY`** | `(user_id, series_id)` | `user_id → USER.user_id`, `series_id → SERIES.series_id` | `list_status`, `is_favorite`, `added_at` |
| **`REVIEW`** | `review_id` | `user_id → USER.user_id`, `series_id → SERIES.series_id` | `rating`, `comment`, `created_at` |
| **`READING_LOG`** | `log_id` | `user_id → USER.user_id` | `log_type`, `logged_at`, `note` |
| **`SERIES_EVENT_LOG`** | `log_id` | `log_id → READING_LOG.log_id`, `series_id → SERIES.series_id` | *(none)* |
| **`CHAPTER_READ_LOG`** | `log_id` | `log_id → READING_LOG.log_id`, `(series_id, chapter_id) → CHAPTER(series_id, chapter_id)` | *(none)* |

---

## 4. Boyce-Codd Normal Form (BCNF) — [`BCNF.svg`](BCNF.svg)

**Rule:** For **every** non-trivial functional dependency `X → Y`, determinant `X` must be a **superkey** (even when `Y` is a prime attribute).

**BCNF Verification (3NF → BCNF):**
- In [`EER_Diagram.svg`](EER_Diagram.svg), `VOLUME` and `CHAPTER` are modeled as weak entities with partial keys `volume_id` and `chapter_id`, yielding composite Primary Keys `(series_id, volume_id)` and `(series_id, chapter_id)`.
- Because `volume_id` is scoped per `series_id` (not an independent global determinant of `series_id`), `CHAPTER`'s composite FK `(series_id, volume_id) → VOLUME(series_id, volume_id)` introduces **no** non-superkey functional dependency.
- Checking all 17 relations from 3NF confirms that **every non-trivial determinant is already a superkey**, so all **17 tables strictly satisfy BCNF** with no further decomposition required.

| # | Table (BCNF) | Primary Key (PK) | Foreign Keys (FK) | Other Attributes | Verified Functional Dependencies (Determinant = Superkey) |
| :-: | :--- | :--- | :--- | :--- | :--- |
| 1 | **`COUNTRY`** | `country_id` | — | `name`, `iso_code` | `country_id → name, iso_code` |
| 2 | **`ROLE`** | `role_id` | — | `role_name` | `role_id → role_name` |
| 3 | **`COMIC_SCHOOL`** | `school_id` | — | `name`, `default_reading_direction` | `school_id → name, default_reading_direction` |
| 4 | **`GENRE`** | `genre_id` | — | `name` | `genre_id → name` |
| 5 | **`PUBLISHER`** | `publisher_id` | `country_id → COUNTRY.country_id` | `name`, `founded_year`, `website` | `publisher_id → name, country_id, founded_year, website` |
| 6 | **`CREATOR`** | `creator_id` | `country_id → COUNTRY.country_id` | `full_name`, `birth_date`, `bio` | `creator_id → full_name, birth_date, country_id, bio` |
| 7 | **`SERIES`** | `series_id` | `school_id → COMIC_SCHOOL.school_id`, `publisher_id → PUBLISHER.publisher_id` | `title`, `original_title`, `description`, `status`, `start_year`, `end_year`, `reading_direction`, `age_rating`, `cover_path`, `chapter_count`, `volume_count` | `series_id → all` |
| 8 | **`SERIES_GENRE`** | `(series_id, genre_id)` | `series_id → SERIES.series_id`, `genre_id → GENRE.genre_id` | *(none)* | Trivial (all-key) |
| 9 | **`SERIES_CREATOR`** | `(series_id, creator_id, credit_role)` | `series_id → SERIES.series_id`, `creator_id → CREATOR.creator_id` | *(none)* | Trivial (all-key) |
| 10 | **`VOLUME`** | `(series_id, volume_id)` | `series_id → SERIES.series_id` | `volume_number`, `title`, `release_date`, `isbn` | `(series_id, volume_id) → volume_number, title, release_date, isbn` |
| 11 | **`CHAPTER`** | `(series_id, chapter_id)` | `series_id → SERIES.series_id`, `(series_id, volume_id) → VOLUME(series_id, volume_id)` | `chapter_number`, `language_code`, `title`, `release_date`, `page_count` | `(series_id, chapter_id) → volume_id, chapter_number, language_code, title, release_date, page_count` |
| 12 | **`USER`** | `user_id` | `role_id → ROLE.role_id` | `username`, `email`, `password_hash`, `birth_date`, `created_at`, `is_active` | `user_id → all` |
| 13 | **`LIBRARY_ENTRY`** | `(user_id, series_id)` | `user_id → USER.user_id`, `series_id → SERIES.series_id` | `list_status`, `is_favorite`, `added_at` | `(user_id, series_id) → list_status, is_favorite, added_at` |
| 14 | **`REVIEW`** | `review_id` | `user_id → USER.user_id`, `series_id → SERIES.series_id` | `rating`, `comment`, `created_at` | `review_id → user_id, series_id, rating, comment, created_at` |
| 15 | **`READING_LOG`** | `log_id` | `user_id → USER.user_id` | `log_type`, `logged_at`, `note` | `log_id → user_id, log_type, logged_at, note` |
| 16 | **`SERIES_EVENT_LOG`** | `log_id` | `log_id → READING_LOG.log_id`, `series_id → SERIES.series_id` | *(none)* | `log_id → series_id` |
| 17 | **`CHAPTER_READ_LOG`** | `log_id` | `log_id → READING_LOG.log_id`, `(series_id, chapter_id) → CHAPTER(series_id, chapter_id)` | *(none)* | `log_id → series_id, chapter_id` |

---

## Physical Implementation Note

The physical MySQL implementation ([`../panelo_schema.sql`](../panelo_schema.sql) / [`../database/schema.sql`](../database/schema.sql)) adapts the logical schema for runtime convenience by using single-column auto-increment surrogate keys (`volume_id`, `chapter_id`) and merging `READING_LOG` with its subclasses into a single `reading_logs` table guarded by `trg_reading_logs_bi` / `trg_reading_logs_bu` triggers.
