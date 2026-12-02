# Panelo EER and Logical Mapping

## Entities
- Role 1:N User
- Country 1:N Publisher
- Country 1:N Creator
- Comic School 1:N Series
- Publisher 1:N Series
- Series 1:N Volume
- Series 1:N Chapter
- Volume 1:N Chapter
- User-Series: Library Entry (M:N attributes: status/favorite)
- User-Series: Review (M:N, 1 per pair)
- User-Series-Chapter: Reading Log (1:N with optional chapter)
- Series-Creator: relationship with credit role
- Series-Genre: M:N

## Normalization
- 1NF: atomic scalar columns; no repeated values.
- 2NF: junction-key attributes depend on complete composite keys.
- 3NF: names/countries/schools/roles published in separate entities without transitive lookup duplication.
- BCNF: functional dependencies are represented by primary and foreign keys, with relationship tables for M:N entities.
