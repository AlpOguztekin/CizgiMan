#!/usr/bin/env python3
"""
Panelo - sentetik kullanıcı / kütüphane / okuma kaydı / yorum üretici (BIL372)

database/schema.sql (ve varsa database/anilist_import.sql) ile oluşturulan
tablolara batch insert (executemany) ile sentetik veri yükler:
  users, library_entries, reading_logs, reviews

Kurulum:   pip install mysql-connector-python
Ortam değişkenleri (opsiyonel): MYSQL_HOST, MYSQL_PORT, MYSQL_USER,
                                MYSQL_PASSWORD, MYSQL_DATABASE (panelo)

Kullanım:
  python generate_synthetic_data.py --password SIFRENIZ
  python generate_synthetic_data.py --users 16000 --password SIFRENIZ
  python generate_synthetic_data.py --reset --password SIFRENIZ

Notlar:
- database/schema.sql içindeki demo_reader, demo_editor, demo_admin hesaplarını korur.
- --reset kullanılırsa bu 3 demo hesap BCrypt parolası (panelo123) ile yeniden eklenir.
- --users verilmezse bölüm yoğunluğuna göre reading_logs >= 250.000 olacak şekilde otomatik seçilir.
"""

import argparse
import itertools
import os
import random
import sys
from datetime import date, datetime, timedelta

import mysql.connector

FIRST = [
    "ahmet", "mehmet", "mustafa", "ali", "huseyin", "hasan", "ibrahim", "ismail",
    "yusuf", "omer", "emre", "burak", "can", "cem", "deniz", "kaan", "efe", "arda",
    "baris", "onur", "ayse", "fatma", "emine", "hatice", "zeynep", "elif", "merve",
    "esra", "busra", "seda", "selin", "ece", "dilara", "irem", "naz", "gizem",
    "sena", "melis", "yagmur", "ceren",
]
WORDS = [
    "okur", "panel", "manga", "cizgi", "kahraman", "kutuphane", "hikaye", "ninja",
    "samuray", "ejder", "gece", "kitap", "anime", "roman", "usta", "gezgin",
]

COMMENTS_HIGH = [
    "Cizimler harika, kesinlikle tavsiye ederim.",
    "Hikaye surukleyici, birakamadim.",
    "Karakter gelisimi cok basarili.",
    "Son bolume kadar heyecanini korudu.",
    "Turunun en iyilerinden biri.",
    "Atmosferi ve kurgusu muhtesem.",
]
COMMENTS_MID = [
    "Fena degil, ara ara temposu dusuyor.",
    "Cizimler guzel ama hikaye ortalama.",
    "Baslangic iyiydi, sonrasi biraz inisli cikisli.",
    "Turu sevenler icin guzel bir vakit gecirme araci.",
]
COMMENTS_LOW = [
    "Beklentimi karsilamadi.",
    "Hikaye cok dagınık, devam edemedim.",
    "Cizimler iyi ama senaryo zayif.",
    "Tempo cok yavas, sikici buldum.",
]
DROP_NOTES = ["Sıkıldım.", "Zamanım yok, sonra devam ederim.", "Hikaye beni sarmadı."]

STATUSES = ["reading", "plan_to_read", "completed", "dropped"]
STATUS_WEIGHTS = [0.25, 0.25, 0.35, 0.15]
REVIEW_PROB = {"completed": 0.55, "dropped": 0.30, "reading": 0.20}


# database/auth_seed.sql içindeki 'panelo123' parolasının BCrypt hash'i
DEMO_PASSWORD_HASH = "$2a$10$qqEXpq3fVPO60K7ZuICLPOaLcsQgd.Uf89DrrThY/nRJ9lXxuCoDG"
DEMO_USERS = [
    ("demo_reader", "reader@panelo.local", DEMO_PASSWORD_HASH, 3, date(2003, 1, 15)),
    ("demo_editor", "editor@panelo.local", DEMO_PASSWORD_HASH, 2, date(1998, 5, 20)),
    ("demo_admin",  "admin@panelo.local",  DEMO_PASSWORD_HASH, 1, date(1995, 11, 2)),
]
DEMO_USERNAMES = {u[0] for u in DEMO_USERS}


def connect(args):
    return mysql.connector.connect(
        host=args.host,
        port=args.port,
        user=args.user,
        password=args.password,
        database=args.database,
        charset="utf8mb4",
    )


class Buffer:
    """Satırları biriktirir, belirli boyuta gelince toplu INSERT (batch) yapar."""

    def __init__(self, cn, sql, size=10000):
        self.cn, self.sql, self.size = cn, sql, size
        self.rows, self.total = [], 0

    def add(self, row):
        self.rows.append(row)
        if len(self.rows) >= self.size:
            self.flush()

    def flush(self):
        if not self.rows:
            return
        cur = self.cn.cursor()
        try:
            cur.executemany(self.sql, self.rows)
            self.cn.commit()
            self.total += len(self.rows)
            self.rows = []
        finally:
            cur.close()


def rand_dt(start, end):
    span = max(int((end - start).total_seconds()), 0)
    return start + timedelta(seconds=random.randint(0, span))


def main():
    ap = argparse.ArgumentParser(description="Panelo sentetik veri üretici")
    ap.add_argument("--users", type=int, default=None,
                    help="okuyucu sayısı (verilmezse reading_logs >= 250.000 olacak şekilde seçilir)")
    ap.add_argument("--max-logs", type=int, default=25,
                    help="bir kütüphane kaydı için en fazla read_chapter kaydı")
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--reset", action="store_true",
                    help="users, library_entries, reading_logs, reviews tablolarını sıfırlayıp demo hesaplarla yeniden üretir")
    ap.add_argument("--host", default=os.getenv("MYSQL_HOST", "localhost"))
    ap.add_argument("--port", type=int, default=int(os.getenv("MYSQL_PORT", "3306")))
    ap.add_argument("--user", default=os.getenv("MYSQL_USER", "root"))
    ap.add_argument("--password", default=os.getenv("MYSQL_PASSWORD", ""))
    ap.add_argument("--database", default=os.getenv("MYSQL_DATABASE", "panelo"))
    args = ap.parse_args()

    random.seed(args.seed)
    now = datetime.now().replace(microsecond=0)

    cn = connect(args)
    cur = cn.cursor()

    # --- Ön kontroller ----------------------------------------------------
    cur.execute("SELECT COUNT(*) FROM roles WHERE role_id IN (1,2,3)")
    if cur.fetchone()[0] != 3:
        sys.exit("roles tablosunda 1,2,3 yok. Önce database/schema.sql dosyasını çalıştır.")

    cur.execute(
        "SELECT COUNT(*) FROM users WHERE username NOT IN ('demo_reader','demo_editor','demo_admin')"
    )
    non_demo_count = cur.fetchone()[0]
    if non_demo_count > 0 and not args.reset:
        sys.exit("users tablosunda zaten sentetik kullanıcılar var. Yeniden üretmek için --reset ekle.")

    if args.reset:
        cur.execute("SET FOREIGN_KEY_CHECKS=0")
        for t in ("reviews", "reading_logs", "library_entries", "users"):
            cur.execute(f"TRUNCATE TABLE {t}")
        cur.execute("SET FOREIGN_KEY_CHECKS=1")
        cur.executemany(
            """INSERT INTO users (username, email, password_hash, role_id, birth_date, is_active)
               VALUES (%s, %s, %s, %s, %s, TRUE)""",
            DEMO_USERS,
        )
        cn.commit()
        print("Eski veri sıfırlandı; demo_reader / demo_editor / demo_admin (panelo123) yeniden eklendi.")

    cur.execute("SELECT series_id FROM series ORDER BY series_id")
    series_ids = [r[0] for r in cur.fetchall()]
    if not series_ids:
        sys.exit("series tablosu boş. Önce database/schema.sql (ve isteğe bağlı database/anilist_import.sql) çalıştır.")

    # Aynı bölüm birden çok dilde olabilir; her seri için tek bir dil seçilir
    # (en çok bölümü olan dil, eşitlikte 'EN' öncelikli) ki aynı bölüm iki kez okunmasın.
    cur.execute("SELECT series_id, language_code, chapter_id FROM chapters "
                "ORDER BY series_id, language_code, chapter_number")
    by_lang, n_all = {}, 0
    for sid, lang, cid in cur.fetchall():
        by_lang.setdefault(sid, {}).setdefault(lang, []).append(cid)
        n_all += 1
    chapters = {}
    for sid, langs in by_lang.items():
        best = max(langs, key=lambda l: (len(langs[l]), l.upper() == "EN"))
        chapters[sid] = langs[best]

    if args.users is None:
        if len(chapters) >= 20:
            args.users = 3000
        elif len(series_ids) >= 20:
            args.users = 16000
        else:
            args.users = 50000
    print(f"{len(series_ids)} seri, {n_all} bölüm kaydı ({len(chapters)} serinin bölümü var). Hedef okuyucu: {args.users}")

    # --- 1) Kullanıcılar -----------------------------------------------------
    cur.execute("SELECT username FROM users")
    used = {r[0] for r in cur.fetchall()}

    def new_username():
        while True:
            u = f"{random.choice(FIRST)}_{random.choice(WORDS)}{random.randint(1, 999)}"
            if u not in used:
                used.add(u)
                return u

    def fake_hash(username):
        return "$demo$" + username  # yer tutucu, sentetik hesaplar giriş için kullanılmaz

    start_all = datetime(2023, 1, 1)
    user_rows = []
    b_start, b_end = date(1970, 1, 1), date(2008, 6, 30)
    b_days = (b_end - b_start).days
    for _ in range(args.users):
        u = new_username()
        created = rand_dt(start_all, now - timedelta(days=14))
        birth = b_start + timedelta(days=random.randint(0, b_days))
        user_rows.append((u, f"{u}@example.com", fake_hash(u), 3, birth, created,
                          random.random() > 0.03))

    users_buf = Buffer(cn, """INSERT INTO users
        (username, email, password_hash, role_id, birth_date, created_at, is_active)
        VALUES (%s,%s,%s,%s,%s,%s,%s)""", size=5000)
    for r in user_rows:
        users_buf.add(r)
    users_buf.flush()
    print(f"users (yeni eklenen): {users_buf.total} satır")

    cur.execute(
        "SELECT user_id, created_at FROM users WHERE role_id = 3 AND username NOT IN ('demo_reader','demo_editor','demo_admin')"
    )
    readers = cur.fetchall()

    # --- 2) Kütüphane, okuma kaydı, yorum ------------------------------------
    le_buf = Buffer(cn, """INSERT INTO library_entries
        (user_id, series_id, list_status, is_favorite, added_at)
        VALUES (%s,%s,%s,%s,%s)""")
    rl_buf = Buffer(cn, """INSERT INTO reading_logs
        (user_id, series_id, chapter_id, log_type, logged_at, note)
        VALUES (%s,%s,%s,%s,%s,%s)""")
    rv_buf = Buffer(cn, """INSERT INTO reviews
        (user_id, series_id, rating, comment, created_at)
        VALUES (%s,%s,%s,%s,%s)""")

    idx_range = range(len(series_ids))
    cum = list(itertools.accumulate(1.0 / ((i + 1) ** 0.7) for i in idx_range))
    series_bias = {}

    def bias(sid):
        if sid not in series_bias:
            series_bias[sid] = random.gauss(0, 0.7)
        return series_bias[sid]

    def pick_series(n):
        chosen = []
        seen = set()
        for i in random.choices(idx_range, cum_weights=cum, k=n * 4):
            if i not in seen:
                seen.add(i)
                chosen.append(series_ids[i])
                if len(chosen) == n:
                    break
        return chosen

    def build_events(status, chs):
        ev = [("started", None)]
        if status == "reading":
            if chs:
                k = min(len(chs), args.max_logs,
                        max(1, int(len(chs) * random.uniform(0.05, 0.8))))
                ev += [("read_chapter", c) for c in chs[:k]]
        elif status == "completed":
            if chs:
                ev += [("read_chapter", c) for c in chs[:args.max_logs]]
            ev.append(("finished", None))
        else:  # dropped
            if chs:
                k = random.randint(1, min(len(chs), max(1, args.max_logs // 3)))
                ev += [("read_chapter", c) for c in chs[:k]]
            ev.append(("dropped", None))
        return ev

    for n_done, (uid, created) in enumerate(readers, 1):
        n_entries = max(3, min(60, int(random.lognormvariate(2.5, 0.6))))
        for sid in pick_series(n_entries):
            status = random.choices(STATUSES, STATUS_WEIGHTS)[0]
            max_off = int(min((now - created).total_seconds(), 400 * 86400))
            added = created + timedelta(seconds=random.randint(0, max(max_off, 0)))
            le_buf.add((uid, sid, status, random.random() < 0.08, added))

            if status == "plan_to_read":
                continue

            events = build_events(status, chapters.get(sid))
            span = max((now - added).total_seconds(), 60)
            window = random.uniform(0.15, 1.0) * span
            offsets = sorted(random.uniform(0, window) for _ in events)
            last_t = added
            for (ltype, cid), off in zip(events, offsets):
                t = min(added + timedelta(seconds=off), now)
                note = None
                if ltype == "dropped" and random.random() < 0.3:
                    note = random.choice(DROP_NOTES)
                rl_buf.add((uid, sid, cid, ltype, t, note))
                last_t = t

            if random.random() < REVIEW_PROB[status]:
                mu = 7.4 + bias(sid) - (1.5 if status == "dropped" else 0.0)
                rating = int(min(10, max(1, round(random.gauss(mu, 1.5)))))
                comment = None
                if random.random() < 0.6:
                    pool = (COMMENTS_HIGH if rating >= 8
                            else COMMENTS_MID if rating >= 5 else COMMENTS_LOW)
                    comment = random.choice(pool)
                r_time = min(now, last_t + timedelta(hours=random.randint(1, 720)))
                rv_buf.add((uid, sid, rating, comment, r_time))

        if n_done % 500 == 0:
            print(f"  {n_done}/{len(readers)} kullanıcı işlendi")

    for b in (le_buf, rl_buf, rv_buf):
        b.flush()

    total = users_buf.total + le_buf.total + rl_buf.total + rv_buf.total
    print("\nÖzet:")
    print(f"  users            {users_buf.total}")
    print(f"  library_entries  {le_buf.total}")
    print(f"  reading_logs     {rl_buf.total}")
    print(f"  reviews          {rv_buf.total}")
    print(f"  TOPLAM           {total}")
    cn.close()


if __name__ == "__main__":
    main()
