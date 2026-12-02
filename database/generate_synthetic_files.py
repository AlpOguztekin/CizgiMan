from pathlib import Path
import csv

out = Path('/tmp/panelo_load')
out.mkdir(parents=True, exist_ok=True)

with (out/'users.csv').open('w', newline='', encoding='utf-8') as f:
    w = csv.writer(f)
    for i in range(1, 62501):
        w.writerow([f'synthetic_{i}', f'synthetic_{i}@load.local', 'not-used', 3, '2000-01-01', 1])

with (out/'logs.csv').open('w', newline='', encoding='utf-8') as f:
    w = csv.writer(f)
    for i in range(1, 300001):
        series_id = 1 + ((i - 1) % 4)
        log_type = ['started', 'read_chapter', 'finished', 'dropped'][i % 4]
        chapter_id = None
        if log_type == 'read_chapter':
            chapter_id = {1: 1 + (i % 2), 2: 3, 3: 4, 4: 5}[series_id]
        user_id = 4 + ((i - 1) % 62500)
        day = i % 365
        logged_at = f'2026-{1 + (i % 12):02d}-{1 + (day % 28):02d} {i % 24:02d}:{i % 60:02d}:00'
        w.writerow([user_id, series_id, '' if chapter_id is None else chapter_id, log_type, logged_at, 'Sentetik veri'])

with (out/'reviews.csv').open('w', newline='', encoding='utf-8') as f:
    w = csv.writer(f)
    for i in range(1, 62501):
        user_id = 4 + ((i - 1) % 62500)
        w.writerow([user_id, 1, 1 + (i % 10), 'Sentetik puan', '2026-01-01 12:00:00'])
        w.writerow([user_id, 2, 1 + ((i + 2) % 10), 'Sentetik puan', '2026-01-02 12:00:00'])
        w.writerow([user_id, 3, 1 + ((i + 4) % 10), 'Sentetik puan', '2026-01-03 12:00:00'])
        w.writerow([user_id, 4, 1 + ((i + 6) % 10), 'Sentetik puan', '2026-01-04 12:00:00'])

print('Generated 62500 users, 300000 logs, 250000 reviews CSV rows')
