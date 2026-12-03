# Panelo Database Evidence and Reproduction

## Synthetic data

`generate_synthetic_files.py` produces CSV files for 62,500 synthetic users, 300,000 reading logs and 250,000 reviews. Load them using `load_synthetic_files.sql`, then use its final `COUNT(*)` queries to record the actual counts. The CSVs are generated under `/tmp/panelo_load`; they are not source deliverables and must be regenerated before loading on another machine.

## Analytical queries

`analytics.sql` contains five queries. Each joins at least three tables and includes grouping, a subquery, or a window function. Execute with:

```bash
mysql -u root -p < database/analytics.sql
```

For optimizer plans, run each query with `EXPLAIN ANALYZE` on the same loaded data and preserve the terminal output alongside the observed row counts.

## Index comparison

`index_comparison_safe.sql` measures one query with the benchmark index present, absent, and restored. Reproduce and save the plans with:

```bash
mysql -u root -p < database/index_comparison_safe.sql > index_comparison_output.txt
```

An earlier draft recorded optimizer cost estimates of 21312 with the index and 22730 without it. The original output was not present in the current project copy, so those values are historical and have not been independently verified here. Re-run the script and report the new plans, data volume, MySQL server version and elapsed-time details before treating the measurements as final evidence.

## Transaction evidence

`transaction_test.sql` demonstrates both successful `COMMIT` and `ROLLBACK` behavior for the library and reading-log changes.

## Bulk load

Synthetic CSV files are loaded with `LOAD DATA LOCAL INFILE` in `load_synthetic_files.sql`. The SQL script prints resulting counts; capture those results with the report submission.
