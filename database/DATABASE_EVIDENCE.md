# Panelo Database Evidence

## Data volume
- Reading logs: 300,000
- Reviews: 250,002
- Series: 501
- Users: includes 62,500 synthetic users

## Five analytical queries
The complete result set is available in `database/analytics.sql`. The run output is captured as `/tmp/panelo_analytics.txt` in the implementation environment.

## Index comparison
The benchmark result is `/tmp/panelo_index_comparison.txt`.

Observed MySQL `EXPLAIN ANALYZE` cost:
- Benchmark index present: cost 21312
- Benchmark index removed: cost 22730
- Benchmark index restored: cost 21312

## Transaction evidence
`database/transaction_test.sql` demonstrates:
- COMMIT: library status and reading log remain.
- ROLLBACK: reading log and library changes are removed.

## Bulk load
Synthetic files were generated with `database/generate_synthetic_files.py` and loaded using `LOAD DATA LOCAL INFILE` in `database/load_synthetic_files.sql`.
