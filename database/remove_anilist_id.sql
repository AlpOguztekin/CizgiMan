USE panelo;

-- One-time migration for databases created before anilist_id was removed.
ALTER TABLE series DROP INDEX uq_series_anilist_id;
ALTER TABLE series DROP COLUMN anilist_id;
