# Normalization Analysis (1NF, 2NF, 3NF, and BCNF)

This document derives the **1NF, 2NF, 3NF, and BCNF** relational tables directly from [`EER_Diagram.drawio`](EER_Diagram.drawio).

---

## EER Structural Summary

Key elements from `EER_Diagram.drawio` that drive normalization:

- **Strong entities**: `COUNTRY`, `PUBLISHER`, `CREATOR`, `COMIC_SCHOOL`, `GENRE`, `SERIES`, `ROLE`, `USER`, `READING_LOG`
- **Weak entities**:
  - `VOLUME` — identifying relationship `HAS_VOLUME` with `SERIES`; partial key `volume_number`, surrogate PK `volume_id`
  - `CHAPTER` — identifying relationship `HAS_CHAPTER` with `SERIES`; partial keys `(chapter_number, language_code)`, surrogate PK `chapter_id`
- **Multivalued attribute**: `credit_role` (double ellipse) on the `CREATED_BY` relationship (`SERIES` M:N `CREATOR`)
- **Derived attributes**: `avg_rating`, `review_count` (dashed ellipses) on `SERIES`
- **Disjoint, total specializations (`d`, double line)**:
  - `USER` → `ADMIN` | `EDITOR` | `READER` on `role_id` *(no subclass-specific attributes or relationships; maps cleanly via `role_id` FK on `USERS`)*
  - `READING_LOG` → `CHAPTER_READ_LOG` (`'read_chapter'`, with total N:1 relationship `READS_CHAPTER` → `CHAPTER`) | `SERIES_EVENT_LOG` (`'started' | 'finished' | 'dropped'`)

---

## 1. First Normal Form (1NF)

**Rule:** Every column holds only atomic (indivisible) values, there are no repeating groups or multivalued attributes, and every table has a Primary Key.

**Transformations applied (UNF → 1NF):**
- Flattened the **multivalued attribute `credit_role`** on `CREATED_BY` (e.g., a creator acting as both `'writer'` and `'artist'` on the same series) into one atomic value per row with composite PK `(series_id, creator_id, credit_role)`.
- Flattened all repeating M:N and 1:N groups (`HAS_GENRE`, `HAS_VOLUME`, `HAS_CHAPTER`, `LIBRARY_ENTRY`, `REVIEWS`, `READING_LOG`) into flat atomic tables.
- *(Partial dependencies, transitive dependencies, and derived attributes remain at 1NF and are eliminated in subsequent stages.)*

| Table (1NF) | Primary Key (PK) | Attributes | Remaining Violations |
| :--- | :--- | :--- | :--- |
| **`SERIES_1NF`** | `series_id` | `title`, `original_title`, `description`, `status`, `start_year`, `end_year`, `reading_direction`, `age_rating`, `cover_path`, `avg_rating` *(derived)*, `review_count` *(derived)*, `school_id`, `school_name`, `default_reading_direction`, `publisher_id`, `publisher_name`, `founded_year`, `website`, `pub_country_id`, `pub_country_name`, `pub_country_iso` | Transitive FDs (3NF) + derived attributes |
| **`SERIES_GENRE_1NF`** | `(series_id, genre_id)` | `genre_name` | Partial FD: `genre_id → genre_name` (2NF) |
| **`SERIES_CREATOR_1NF`** | `(series_id, creator_id, credit_role)` | `full_name`, `birth_date`, `bio`, `country_id`, `country_name`, `iso_code` | Partial FD on `creator_id` (2NF) + Transitive FD via `country_id` (3NF) |
| **`VOLUME_1NF`** | `volume_id` *(CK: `(series_id, volume_number)`, `isbn`)* | `series_id`, `volume_number`, `title`, `release_date`, `isbn` | Already satisfies 2NF–BCNF |
| **`CHAPTER_1NF`** | `chapter_id` *(CK: `(series_id, chapter_number, language_code)`)* | `series_id`, `volume_id`, `chapter_number`, `language_code`, `title`, `release_date`, `page_count` | Non-superkey FD: `volume_id → series_id` (BCNF) |
| **`USER_1NF`** | `user_id` *(CK: `username`, `email`)* | `username`, `email`, `password_hash`, `birth_date`, `created_at`, `is_active`, `role_id`, `role_name` | Transitive FD: `user_id → role_id → role_name` (3NF) |
| **`LIBRARY_ENTRY_1NF`** | `(user_id, series_id)` | `list_status`, `is_favorite`, `added_at` | Already satisfies 2NF–BCNF |
| **`REVIEW_1NF`** | `review_id` *(CK: `(user_id, series_id)`)* | `user_id`, `series_id`, `rating`, `comment`, `created_at` | Already satisfies 2NF–BCNF |
| **`READING_LOG_1NF`** | `log_id` | `user_id`, `series_id`, `chapter_id`, `log_type`, `logged_at`, `note` | Transitive FD: `log_id → chapter_id → series_id` (3NF/BCNF) |

---

## 2. Second Normal Form (2NF)

**Rule:** Must be in 1NF, and no non-prime attribute may be **partially dependent** on any proper subset of a candidate key.

**Transformations applied (1NF → 2NF):**
1. **`SERIES_GENRE_1NF`** — Removed partial FD `genre_id → genre_name`:
   - Decomposed into **`GENRES`** and **`SERIES_GENRES`**.
2. **`SERIES_CREATOR_1NF`** — Removed partial FD `creator_id → full_name, birth_date, bio, country_id, country_name, iso_code`:
   - Decomposed into **`CREATORS_2NF`** and **`SERIES_CREATORS`**.
3. **Verified full functional dependencies** on all remaining composite candidate keys:
   - `LIBRARY_ENTRIES`: `(user_id, series_id) → list_status, is_favorite, added_at`
   - `VOLUMES`: `(series_id, volume_number) → volume_id, title, release_date, isbn`
   - `CHAPTERS`: `(series_id, chapter_number, language_code) → chapter_id, volume_id, title, release_date, page_count`
   - `REVIEWS`: `(user_id, series_id) → review_id, rating, comment, created_at`

| Table (2NF) | Primary Key (PK) | Foreign Keys (FK) | Non-Key Attributes | Status |
| :--- | :--- | :--- | :--- | :--- |
| **`SERIES_2NF`** | `series_id` | — | `title`, `original_title`, `description`, `status`, `start_year`, `end_year`, `reading_direction`, `age_rating`, `cover_path`, `avg_rating`, `review_count`, `school_id`, `school_name`, `default_reading_direction`, `publisher_id`, `publisher_name`, `founded_year`, `website`, `pub_country_id`, `pub_country_name`, `pub_country_iso` | Needs 3NF |
| **`GENRES`** *(new)* | `genre_id` | — | `name` | BCNF ✓ |
| **`SERIES_GENRES`** *(new)* | `(series_id, genre_id)` | `series_id → SERIES_2NF`, `genre_id → GENRES` | *(none — all-key)* | BCNF ✓ |
| **`CREATORS_2NF`** *(new)* | `creator_id` | — | `full_name`, `birth_date`, `bio`, `country_id`, `country_name`, `iso_code` | Needs 3NF |
| **`SERIES_CREATORS`** *(new)* | `(series_id, creator_id, credit_role)` | `series_id → SERIES_2NF`, `creator_id → CREATORS_2NF` | *(none — all-key)* | BCNF ✓ |
| **`VOLUMES`** | `volume_id` | `series_id → SERIES_2NF` | `volume_number`, `title`, `release_date`, `isbn` | BCNF ✓ |
| **`CHAPTERS`** | `chapter_id` | `series_id → SERIES_2NF`, `volume_id → VOLUMES` | `chapter_number`, `language_code`, `title`, `release_date`, `page_count` | Needs BCNF |
| **`USER_2NF`** | `user_id` | — | `username`, `email`, `password_hash`, `birth_date`, `created_at`, `is_active`, `role_id`, `role_name` | Needs 3NF |
| **`LIBRARY_ENTRIES`** | `(user_id, series_id)` | `user_id → USER_2NF`, `series_id → SERIES_2NF` | `list_status`, `is_favorite`, `added_at` | BCNF ✓ |
| **`REVIEWS`** | `review_id` | `user_id → USER_2NF`, `series_id → SERIES_2NF` | `rating`, `comment`, `created_at` | BCNF ✓ |
| **`READING_LOG_2NF`** | `log_id` | `user_id → USER_2NF`, `series_id → SERIES_2NF`, `chapter_id → CHAPTERS` | `log_type`, `logged_at`, `note` | Needs 3NF |

---

## 3. Third Normal Form (3NF)

**Rule:** Must be in 2NF, and no non-prime attribute may be **transitively dependent** on a candidate key (for every non-trivial FD `X → Y`, either `X` is a superkey or `Y` is a prime attribute). Derived attributes are also excluded from base tables to avoid update anomalies.

**Transformations applied (2NF → 3NF):**
1. **`USER_2NF`**: Removed `user_id → role_id → role_name` → created **`ROLES`** and **`USERS`**.
2. **`SERIES_2NF`**:
   - Removed `series_id → school_id → school_name, default_reading_direction` → created **`COMIC_SCHOOLS`**. *(Note: `SERIES.reading_direction` stays in `SERIES` because a series may override its school's default reading direction; `school_id` does not functionally determine `SERIES.reading_direction`.)*
   - Removed `series_id → publisher_id → publisher_name, founded_year, website, pub_country_id` → created **`PUBLISHERS`**.
   - Removed `pub_country_id → pub_country_name, pub_country_iso` → created **`COUNTRIES`**.
   - Removed derived attributes `avg_rating` and `review_count` (computed dynamically from `REVIEWS`).
3. **`CREATORS_2NF`**: Removed `creator_id → country_id → country_name, iso_code` → linked **`CREATORS.country_id`** to the shared **`COUNTRIES`** table.
4. **`READING_LOG_2NF`**: Removed the transitive dependency `log_id → chapter_id → series_id` (where `series_id` is non-prime when `chapter_id IS NOT NULL`) by applying the EER disjoint total specialization into:
   - **`READING_LOGS`** (superclass)
   - **`CHAPTER_READ_LOGS`** (`'read_chapter'`; `series_id` is obtained via `chapter_id → CHAPTERS.series_id`, eliminating redundancy and NULLs)
   - **`SERIES_EVENT_LOGS`** (`'started' | 'finished' | 'dropped'`; references `series_id` directly)
5. **Why `CHAPTERS` satisfies 3NF (but not BCNF):**
   - In `CHAPTERS`, `volume_id → series_id` holds whenever `volume_id IS NOT NULL` (each volume belongs to one series).
   - Although `volume_id` is **not** a superkey, `series_id` is a **prime attribute** (part of candidate key `(series_id, chapter_number, language_code)`), which is permitted in 3NF.

| Table (3NF) | Primary Key (PK) | Candidate Keys (CK) | Foreign Keys (FK) | Non-Key Attributes |
| :--- | :--- | :--- | :--- | :--- |
| **`COUNTRIES`** | `country_id` | `country_id`, `name`, `iso_code` | — | `name`, `iso_code` |
| **`ROLES`** | `role_id` | `role_id`, `role_name` | — | `role_name` |
| **`COMIC_SCHOOLS`** | `school_id` | `school_id`, `name` | — | `name`, `default_reading_direction` |
| **`GENRES`** | `genre_id` | `genre_id`, `name` | — | `name` |
| **`PUBLISHERS`** | `publisher_id` | `publisher_id`, `name` | `country_id → COUNTRIES` (nullable) | `name`, `founded_year`, `website` |
| **`CREATORS`** | `creator_id` | `creator_id` | `country_id → COUNTRIES` (nullable) | `full_name`, `birth_date`, `bio` |
| **`SERIES`** | `series_id` | `series_id` *(+ `title` if unique)* | `school_id → COMIC_SCHOOLS` (NOT NULL), `publisher_id → PUBLISHERS` (nullable) | `title`, `original_title`, `description`, `status`, `start_year`, `end_year`, `reading_direction`, `age_rating`, `cover_path` |
| **`SERIES_GENRES`** | `(series_id, genre_id)` | `(series_id, genre_id)` | `series_id → SERIES`, `genre_id → GENRES` | *(none)* |
| **`SERIES_CREATORS`** | `(series_id, creator_id, credit_role)` | `(series_id, creator_id, credit_role)` | `series_id → SERIES`, `creator_id → CREATORS` | *(none)* |
| **`VOLUMES`** | `volume_id` | `volume_id`, `(series_id, volume_number)`, `isbn` | `series_id → SERIES` (NOT NULL) | `volume_number`, `title`, `release_date`, `isbn` |
| **`CHAPTERS`** *(3NF ✓, BCNF ✗)* | `chapter_id` | `chapter_id`, `(series_id, chapter_number, language_code)` | `series_id → SERIES` (NOT NULL), `volume_id → VOLUMES` (nullable) | `chapter_number`, `language_code`, `title`, `release_date`, `page_count` |
| **`USERS`** | `user_id` | `user_id`, `username`, `email` | `role_id → ROLES` (NOT NULL) | `username`, `email`, `password_hash`, `birth_date`, `created_at`, `is_active` |
| **`LIBRARY_ENTRIES`** | `(user_id, series_id)` | `(user_id, series_id)` | `user_id → USERS`, `series_id → SERIES` | `list_status`, `is_favorite`, `added_at` |
| **`REVIEWS`** | `review_id` | `review_id`, `(user_id, series_id)` | `user_id → USERS`, `series_id → SERIES` | `rating`, `comment`, `created_at` |
| **`READING_LOGS`** | `log_id` | `log_id` | `user_id → USERS` (NOT NULL) | `log_type`, `logged_at`, `note` |
| **`CHAPTER_READ_LOGS`** | `log_id` | `log_id` | `log_id → READING_LOGS`, `chapter_id → CHAPTERS` (NOT NULL) | *(none)* |
| **`SERIES_EVENT_LOGS`** | `log_id` | `log_id` | `log_id → READING_LOGS`, `series_id → SERIES` (NOT NULL) | *(none)* |

---

## 4. Boyce-Codd Normal Form (BCNF)

**Rule:** For **every** non-trivial functional dependency `X → Y`, `X` must be a **superkey** (even if `Y` is a prime attribute).

**Transformation applied (3NF → BCNF):**
- In 3NF **`CHAPTERS`**, `volume_id → series_id` (when `volume_id IS NOT NULL`) violates BCNF because `volume_id` is **not** a superkey of `CHAPTERS` (a single volume contains multiple chapters).
- **Lossless BCNF decomposition** (separating the optional `INCLUDED_IN` relationship):
  - **`CHAPTERS`**(`chapter_id`, `series_id`, `chapter_number`, `language_code`, `title`, `release_date`, `page_count`)
  - **`CHAPTER_VOLUMES`**(`chapter_id`, `volume_id`) — stores only chapters that belong to a volume (also eliminating NULL `volume_id` values).
  - *Lossless-join proof:* `CHAPTERS ∩ CHAPTER_VOLUMES = {chapter_id}`, which is the Primary Key (superkey) of both relations.
  - *Cross-table constraint note:* `volume_id → series_id` is already preserved in `VOLUMES`; ensuring a chapter's volume belongs to the same series (`CHAPTERS.series_id = VOLUMES.series_id`) is enforced via trigger/application check.

### Final BCNF Schema (18 Tables)

| # | Table (BCNF) | Primary Key (PK) | Other Candidate Keys | Foreign Keys (FK) | Non-Key Attributes | Functional Dependencies (All Determinants = Superkeys) |
| :-: | :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | **`COUNTRIES`** | `country_id` | `name`, `iso_code` | — | `name`, `iso_code` | `country_id ↔ name ↔ iso_code` |
| 2 | **`ROLES`** | `role_id` | `role_name` | — | `role_name` | `role_id ↔ role_name` |
| 3 | **`COMIC_SCHOOLS`** | `school_id` | `name` | — | `name`, `default_reading_direction` | `school_id → name, default_reading_direction`; `name → school_id, default_reading_direction` |
| 4 | **`GENRES`** | `genre_id` | `name` | — | `name` | `genre_id ↔ name` |
| 5 | **`PUBLISHERS`** | `publisher_id` | `name` | `country_id → COUNTRIES` | `name`, `founded_year`, `website` | `publisher_id → all`; `name → all` |
| 6 | **`CREATORS`** | `creator_id` | — | `country_id → COUNTRIES` | `full_name`, `birth_date`, `bio` | `creator_id → full_name, birth_date, country_id, bio` |
| 7 | **`SERIES`** | `series_id` | `title` *(if unique)* | `school_id → COMIC_SCHOOLS`, `publisher_id → PUBLISHERS` | `title`, `original_title`, `description`, `status`, `start_year`, `end_year`, `reading_direction`, `age_rating`, `cover_path` | `series_id → all` |
| 8 | **`SERIES_GENRES`** | `(series_id, genre_id)` | — | `series_id → SERIES`, `genre_id → GENRES` | *(none)* | Trivial (all-key) |
| 9 | **`SERIES_CREATORS`** | `(series_id, creator_id, credit_role)` | — | `series_id → SERIES`, `creator_id → CREATORS` | *(none)* | Trivial (all-key) |
| 10 | **`VOLUMES`** | `volume_id` | `(series_id, volume_number)`, `isbn` | `series_id → SERIES` | `volume_number`, `title`, `release_date`, `isbn` | `volume_id → all`; `(series_id, volume_number) → all`; `isbn → all` *(when non-null)* |
| 11 | **`CHAPTERS`** | `chapter_id` | `(series_id, chapter_number, language_code)` | `series_id → SERIES` | `chapter_number`, `language_code`, `title`, `release_date`, `page_count` | `chapter_id → all`; `(series_id, chapter_number, language_code) → all` |
| 12 | **`CHAPTER_VOLUMES`** | `chapter_id` | — | `chapter_id → CHAPTERS`, `volume_id → VOLUMES` | *(none)* | `chapter_id → volume_id` |
| 13 | **`USERS`** | `user_id` | `username`, `email` | `role_id → ROLES` | `username`, `email`, `password_hash`, `birth_date`, `created_at`, `is_active` | `user_id → all`; `username → all`; `email → all` |
| 14 | **`LIBRARY_ENTRIES`** | `(user_id, series_id)` | — | `user_id → USERS`, `series_id → SERIES` | `list_status`, `is_favorite`, `added_at` | `(user_id, series_id) → list_status, is_favorite, added_at` |
| 15 | **`REVIEWS`** | `review_id` | `(user_id, series_id)` | `user_id → USERS`, `series_id → SERIES` | `rating`, `comment`, `created_at` | `review_id → all`; `(user_id, series_id) → all` |
| 16 | **`READING_LOGS`** | `log_id` | — | `user_id → USERS` | `log_type`, `logged_at`, `note` | `log_id → user_id, log_type, logged_at, note` |
| 17 | **`CHAPTER_READ_LOGS`** | `log_id` | — | `log_id → READING_LOGS`, `chapter_id → CHAPTERS` | *(none)* | `log_id → chapter_id` |
| 18 | **`SERIES_EVENT_LOGS`** | `log_id` | — | `log_id → READING_LOGS`, `series_id → SERIES` | *(none)* | `log_id → series_id` |

---

## Physical Implementation Note

In the implemented MySQL schema ([`panelo_schema.sql`](panelo_schema.sql) / [`database/schema.sql`](database/schema.sql)), `CHAPTER_VOLUMES` is kept merged inside `chapters` (3NF) and `READING_LOGS` plus its two subclasses (`CHAPTER_READ_LOGS`, `SERIES_EVENT_LOGS`) are mapped as a single `reading_logs` table guarded by `trg_reading_logs_bi` and `trg_reading_logs_bu` triggers. This is a deliberate physical-design optimization to reduce join overhead while preserving the same integrity guarantees.
