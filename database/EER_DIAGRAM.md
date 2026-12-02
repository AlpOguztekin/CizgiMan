# Panelo EER Diagram

```mermaid
erDiagram
    ROLES ||--o{ USERS : assigns
    COUNTRIES ||--o{ PUBLISHERS : hosts
    COUNTRIES ||--o{ CREATORS : originates
    COMIC_SCHOOLS ||--o{ SERIES : categorizes
    PUBLISHERS o|--o{ SERIES : publishes
    SERIES ||--o{ VOLUMES : contains
    SERIES ||--o{ CHAPTERS : contains
    VOLUMES o|--o{ CHAPTERS : groups
    USERS ||--o{ LIBRARY_ENTRIES : maintains
    SERIES ||--o{ LIBRARY_ENTRIES : is-listed-in
    USERS ||--o{ REVIEWS : writes
    SERIES ||--o{ REVIEWS : receives
    USERS ||--o{ READING_LOGS : creates
    SERIES ||--o{ READING_LOGS : tracks
    CHAPTERS o|--o{ READING_LOGS : optionally-links
    SERIES ||--o{ SERIES_GENRES : tagged-with
    GENRES ||--o{ SERIES_GENRES : describes
    SERIES ||--o{ SERIES_CREATORS : credited-in
    CREATORS ||--o{ SERIES_CREATORS : contributes

    USERS {
        int user_id PK
        varchar username UK
        varchar email UK
        varchar password_hash
        tinyint role_id FK
    }
    SERIES {
        int series_id PK
        varchar title UK
        tinyint school_id FK
        int publisher_id FK
        enum status
    }
    CHAPTERS {
        int chapter_id PK
        int series_id FK
        int volume_id FK
        decimal chapter_number
    }
    READING_LOGS {
        bigint log_id PK
        int user_id FK
        int series_id FK
        int chapter_id FK
        datetime logged_at
    }
```
