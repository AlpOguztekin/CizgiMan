#!/usr/bin/env python3
"""
Panelo - açık veri kaynaklarından katalog yükleyici (BIL372)

Kaynaklar:
  anilist   -> manga / manhwa / manhua serileri, türler, yazar-çizerler   (anahtar gerekmez)
  comicvine -> Amerikan çizgi romanları + yayınevleri                      (ücretsiz API anahtarı gerekir)
  csv       -> Franko-Belçika ve Türk çizgi romanları için elle hazırlanan extra_series.csv
  mangadex  -> bölüm ve cilt METAdata'sı (görsel indirilmez)               (anahtar gerekmez)

Kurulum:
  pip install requests mysql-connector-python

Ortam değişkenleri (hepsi opsiyonel, varsayılanlar parantezde):
  MYSQL_HOST (localhost)  MYSQL_PORT (3306)  MYSQL_USER (root)
  MYSQL_PASSWORD ("")     MYSQL_DATABASE (panelo)
  COMICVINE_API_KEY       -> yalnızca comicvine adımı için

Kullanım (sırayla çalıştırman önerilir):
  python import_open_data.py anilist
  python import_open_data.py comicvine
  python import_open_data.py csv
  python import_open_data.py mangadex --limit 150
  python import_open_data.py all

Script tekrar çalıştırılabilir: aynı (başlık, ekol) çifti varsa seri atlanır.
Ödev/ticari olmayan kullanım içindir. Uygulamada ve raporda kaynakları belirt:
AniList, Comic Vine, MangaDex.
"""

import argparse
import csv
import datetime as dt
import html
import os
import re
import sys
import time

import mysql.connector
import requests

UA = {"User-Agent": "PaneloStudentProject/1.0 (BIL372 coursework, non-commercial)"}

ANILIST_URL = "https://graphql.anilist.co"
COMICVINE_URL = "https://comicvine.gamespot.com/api/search/"
MANGADEX_URL = "https://api.mangadex.org"

# AniList'te ülke koduna göre ekol (comic_schools.school_id)
SCHOOL_BY_COUNTRY = {"JP": 1, "KR": 2, "CN": 3}
# Her ülkeden kaç seri çekilecek (popülerliğe göre)
ANILIST_TARGETS = {"JP": 400, "KR": 150, "CN": 100}

GENRE_TR = {
    "Action": "Aksiyon", "Adventure": "Macera", "Comedy": "Komedi",
    "Drama": "Drama", "Fantasy": "Fantastik", "Sci-Fi": "Bilim Kurgu",
    "Romance": "Romantik", "Horror": "Korku", "Thriller": "Gerilim",
    "Slice of Life": "Günlük Yaşam", "Sports": "Spor",
}

STATUS_MAP = {
    "FINISHED": "completed", "RELEASING": "ongoing",
    "CANCELLED": "cancelled", "HIATUS": "hiatus",
}

# Comic Vine'dan çekilecek başlıklar (istediğin gibi düzenle)
CV_TITLES = [
    "Batman", "Superman", "Wonder Woman", "Amazing Spider-Man", "X-Men",
    "Daredevil", "Saga", "The Walking Dead", "Watchmen", "The Sandman",
    "Fables", "Y: The Last Man", "Hellboy", "Invincible", "Spawn",
]


# ---------------------------------------------------------------------
# Yardımcılar
# ---------------------------------------------------------------------
def connect():
    return mysql.connector.connect(
        host=os.getenv("MYSQL_HOST", "localhost"),
        port=int(os.getenv("MYSQL_PORT", "3306")),
        user=os.getenv("MYSQL_USER", "root"),
        password=os.getenv("MYSQL_PASSWORD", ""),
        database=os.getenv("MYSQL_DATABASE", "panelo"),
        charset="utf8mb4",
    )


def http(method, url, retries=5, **kwargs):
    """Basit GET/POST; 429 ve geçici hatalarda bekleyip tekrar dener."""
    headers = {**UA, **kwargs.pop("headers", {})}
    for attempt in range(retries):
        try:
            r = requests.request(method, url, headers=headers, timeout=30, **kwargs)
        except requests.RequestException as exc:
            print(f"  ! ağ hatası ({exc}); tekrar deneniyor...")
            time.sleep(3 * (attempt + 1))
            continue
        if r.status_code == 429:
            wait = int(r.headers.get("Retry-After", "0") or 0)
            wait = wait if 0 < wait < 120 else 10 * (attempt + 1)
            print(f"  ! 429 rate limit, {wait} sn bekleniyor")
            time.sleep(wait)
            continue
        if r.status_code >= 500:
            time.sleep(3 * (attempt + 1))
            continue
        r.raise_for_status()
        return r.json()
    raise RuntimeError(f"İstek başarısız: {url}")


def clean_text(raw):
    if not raw:
        return None
    text = re.sub(r"<br\s*/?>", "\n", raw, flags=re.I)
    text = re.sub(r"<[^>]+>", " ", text)
    text = html.unescape(text)
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n\s*\n+", "\n\n", text).strip()
    return text or None


def staff_credit(role):
    """AniList rol metnini series_creators.credit_role değerine çevirir."""
    r = (role or "").lower()
    story = "story" in r or "original creator" in r
    art = re.search(r"\bart\b", r) is not None
    if story and art:
        return "writer_artist"
    if story:
        return "writer"
    if art:
        return "artist"
    return None


def safe_date(d):
    if not d or not all(d.get(k) for k in ("year", "month", "day")):
        return None
    try:
        return dt.date(d["year"], d["month"], d["day"])
    except ValueError:
        return None


def norm(s):
    return re.sub(r"[^a-z0-9]+", "", (s or "").lower())


# ---------------------------------------------------------------------
# Katalog önbelleği ve ekleme fonksiyonları
# ---------------------------------------------------------------------
class Catalog:
    def __init__(self, cn):
        self.cn = cn
        self.cur = cn.cursor()
        c = self.cur
        c.execute("SELECT school_id, name, default_reading_direction FROM comic_schools")
        rows = c.fetchall()
        self.school_dir = {r[0]: r[2] for r in rows}
        self.school_by_name = {r[1].lower(): r[0] for r in rows}
        c.execute("SELECT iso_code, country_id FROM countries")
        self.country_by_iso = {r[0]: r[1] for r in c.fetchall()}
        c.execute("SELECT name, genre_id FROM genres")
        self.genres = dict(c.fetchall())
        c.execute("SELECT full_name, MIN(creator_id) FROM creators GROUP BY full_name")
        self.creators = dict(c.fetchall())
        c.execute("SELECT name, publisher_id FROM publishers")
        self.publishers = dict(c.fetchall())
        c.execute("SELECT title, school_id FROM series")
        self.series_keys = {(t.lower(), s) for t, s in c.fetchall()}

    def genre_id(self, name):
        name = GENRE_TR.get(name, name)
        if name not in self.genres:
            new_id = (max(self.genres.values()) + 1) if self.genres else 1
            self.cur.execute("INSERT INTO genres (genre_id, name) VALUES (%s, %s)", (new_id, name))
            self.genres[name] = new_id
        return self.genres[name]

    def creator_id(self, full_name, birth_date=None):
        full_name = full_name[:120]
        if full_name not in self.creators:
            self.cur.execute(
                "INSERT INTO creators (full_name, birth_date) VALUES (%s, %s)",
                (full_name, birth_date),
            )
            self.creators[full_name] = self.cur.lastrowid
        return self.creators[full_name]

    def publisher_id(self, name, country_iso=None):
        if not name:
            return None
        name = name[:120]
        if name not in self.publishers:
            self.cur.execute(
                "INSERT INTO publishers (name, country_id) VALUES (%s, %s)",
                (name, self.country_by_iso.get(country_iso)),
            )
            self.publishers[name] = self.cur.lastrowid
        return self.publishers[name]

    def series_exists(self, title, school_id):
        return (title.lower(), school_id) in self.series_keys

    def add_series(self, title, original_title, description, school_id, publisher_id,
                   status, start_year, end_year, age_rating, cover_path):
        title = title[:200]
        self.cur.execute(
            """INSERT INTO series (title, original_title, description, school_id,
                                   publisher_id, status, start_year, end_year,
                                   reading_direction, age_rating, cover_path)
               VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)""",
            (title, (original_title or None) and original_title[:200], description,
             school_id, publisher_id, status, start_year, end_year,
             self.school_dir[school_id], age_rating,
             (cover_path or None) and cover_path[:500]),
        )
        self.series_keys.add((title.lower(), school_id))
        return self.cur.lastrowid

    def link_genre(self, series_id, genre_name):
        self.cur.execute(
            "INSERT IGNORE INTO series_genres (series_id, genre_id) VALUES (%s, %s)",
            (series_id, self.genre_id(genre_name)),
        )

    def link_creator(self, series_id, creator_id, credit_role):
        self.cur.execute(
            "INSERT IGNORE INTO series_creators (series_id, creator_id, credit_role) VALUES (%s,%s,%s)",
            (series_id, creator_id, credit_role),
        )


# ---------------------------------------------------------------------
# 1) AniList  (manga / manhwa / manhua)
# ---------------------------------------------------------------------
ANILIST_QUERY = """
query ($page: Int, $perPage: Int, $country: CountryCode) {
  Page(page: $page, perPage: $perPage) {
    pageInfo { hasNextPage }
    media(type: MANGA, countryOfOrigin: $country, format_in: [MANGA, ONE_SHOT],
          isAdult: false, sort: POPULARITY_DESC) {
      id
      title { romaji english native }
      description(asHtml: false)
      status
      startDate { year }
      endDate { year }
      genres
      coverImage { large }
      staff(perPage: 8, sort: RELEVANCE) {
        edges { role node { name { full } dateOfBirth { year month day } } }
      }
    }
  }
}
"""


def import_anilist(cat):
    total = 0
    for country, target in ANILIST_TARGETS.items():
        school_id = SCHOOL_BY_COUNTRY[country]
        got, page = 0, 1
        print(f"[AniList] {country}: hedef {target} seri")
        while got < target:
            data = http("POST", ANILIST_URL,
                        json={"query": ANILIST_QUERY,
                              "variables": {"page": page, "perPage": 25, "country": country}})
            if "errors" in data:
                raise RuntimeError(data["errors"])
            block = data["data"]["Page"]
            for m in block["media"]:
                if got >= target:
                    break
                t = m["title"]
                title = t.get("english") or t.get("romaji") or t.get("native")
                status = STATUS_MAP.get(m.get("status"))
                if not title or not status:
                    continue  # yayınlanmamış ya da başlıksız kayıtları atla
                got += 1
                if cat.series_exists(title, school_id):
                    continue
                start = (m.get("startDate") or {}).get("year")
                end = (m.get("endDate") or {}).get("year")
                if start and end and end < start:
                    end = None
                genres = m.get("genres") or []
                # Basit sezgi: bu türler 'mature', diğerleri 'teen' (istersen değiştir)
                age = "mature" if set(genres) & {"Ecchi", "Horror", "Psychological"} else "teen"
                sid = cat.add_series(
                    title, t.get("native"), clean_text(m.get("description")), school_id, None,
                    status, start, end, age, (m.get("coverImage") or {}).get("large"),
                )
                for g in genres:
                    cat.link_genre(sid, g)
                for edge in (m.get("staff") or {}).get("edges", []):
                    credit = staff_credit(edge.get("role"))
                    name = ((edge.get("node") or {}).get("name") or {}).get("full")
                    if not credit or not name:
                        continue
                    cid = cat.creator_id(name, safe_date(edge["node"].get("dateOfBirth")))
                    cat.link_creator(sid, cid, credit)
                total += 1
            cat.cn.commit()
            print(f"  sayfa {page}: toplam eklenen {total}")
            if not block["pageInfo"]["hasNextPage"]:
                break
            page += 1
            time.sleep(1.0)  # ~60 istek/dk, limitin altında
    print(f"[AniList] bitti: {total} yeni seri")


# ---------------------------------------------------------------------
# 2) Comic Vine  (Amerikan çizgi romanları + yayınevleri)
# ---------------------------------------------------------------------
def import_comicvine(cat):
    key = os.getenv("COMICVINE_API_KEY")
    if not key:
        sys.exit("COMICVINE_API_KEY tanımlı değil. https://comicvine.gamespot.com/api/ adresinden ücretsiz alabilirsin.")
    school_id = cat.school_by_name["amerikan"]
    added = 0
    for query in CV_TITLES:
        data = http("GET", COMICVINE_URL, params={
            "api_key": key, "format": "json", "resources": "volume", "query": query,
            "limit": 25,
            "field_list": "id,name,publisher,start_year,count_of_issues,deck,description,image",
        })
        cands = [r for r in data.get("results", [])
                 if (r.get("name") or "").lower() == query.lower() and r.get("publisher")]
        if not cands:
            print(f"  - '{query}' için uygun sonuç yok")
            continue
        v = max(cands, key=lambda r: r.get("count_of_issues") or 0)
        title = v["name"]
        if cat.series_exists(title, school_id):
            continue
        start = int(v["start_year"]) if str(v.get("start_year") or "").isdigit() else None
        pub_id = cat.publisher_id(v["publisher"]["name"])
        # Comic Vine bitiş/durum bilgisi vermez; 'ongoing' varsayımdır, gerekirse elle düzelt.
        cat.add_series(
            title, None, clean_text(v.get("deck")) or clean_text(v.get("description")),
            school_id, pub_id, "ongoing", start, None, "teen",
            (v.get("image") or {}).get("medium_url"),
        )
        added += 1
        time.sleep(1.0)
    cat.cn.commit()
    print(f"[Comic Vine] bitti: {added} yeni seri")


# ---------------------------------------------------------------------
# 3) CSV  (Franko-Belçika, Türk ve elle eklemek istediklerin)
# ---------------------------------------------------------------------
def import_csv(cat, path="extra_series.csv"):
    if not os.path.exists(path):
        sys.exit(f"{path} bulunamadı.")
    added = 0
    with open(path, newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            school_id = cat.school_by_name.get(row["school"].strip().lower())
            if not school_id:
                print(f"  - bilinmeyen ekol: {row['school']}")
                continue
            title = row["title"].strip()
            if cat.series_exists(title, school_id):
                continue
            pub_id = cat.publisher_id(row["publisher"].strip() or None,
                                      row["publisher_country_iso"].strip() or None)
            start = int(row["start_year"]) if row["start_year"].strip() else None
            end = int(row["end_year"]) if row["end_year"].strip() else None
            sid = cat.add_series(
                title, row["original_title"].strip() or None, row["description"].strip() or None,
                school_id, pub_id, row["status"].strip(), start, end,
                row["age_rating"].strip() or "all", row["cover_url"].strip() or None,
            )
            for g in filter(None, (x.strip() for x in row["genres"].split("|"))):
                cat.link_genre(sid, g)
            for item in filter(None, (x.strip() for x in row["creators"].split("|"))):
                name, _, role = item.rpartition(":")
                cid = cat.creator_id(name.strip())
                cat.link_creator(sid, cid, role.strip())
            added += 1
    cat.cn.commit()
    print(f"[CSV] bitti: {added} yeni seri")


# ---------------------------------------------------------------------
# 4) MangaDex  (yalnızca bölüm/cilt metadata'sı)
# ---------------------------------------------------------------------
MAX_CHAPTERS_PER_SERIES = 2000


def find_mangadex_id(title, original_title):
    data = http("GET", f"{MANGADEX_URL}/manga", params=[
        ("title", title), ("limit", 5), ("order[relevance]", "desc"),
        ("contentRating[]", "safe"), ("contentRating[]", "suggestive"),
    ])
    wanted = {norm(title), norm(original_title)} - {""}
    for item in data.get("data", []):
        a = item["attributes"]
        names = list(a.get("title", {}).values())
        for alt in a.get("altTitles", []):
            names.extend(alt.values())
        if wanted & {norm(n) for n in names}:
            return item["id"]
    return None  # emin değilsek yanlış seriye bağlamayız


def import_mangadex(cat, limit):
    cur = cat.cur
    cur.execute(
        """SELECT series_id, title, original_title FROM series
           WHERE school_id IN (1,2,3)
             AND series_id NOT IN (SELECT DISTINCT series_id FROM chapters)
           ORDER BY series_id LIMIT %s""", (limit,))
    todo = cur.fetchall()
    print(f"[MangaDex] {len(todo)} seri için bölüm metadata'sı aranıyor")
    done = 0
    for series_id, title, original in todo:
        md_id = find_mangadex_id(title, original)
        time.sleep(0.3)
        if not md_id:
            continue
        seen, vol_ids, offset, n = set(), {}, 0, 0
        while n < MAX_CHAPTERS_PER_SERIES:
            feed = http("GET", f"{MANGADEX_URL}/manga/{md_id}/feed", params=[
                ("translatedLanguage[]", "en"), ("limit", 500), ("offset", offset),
                ("order[chapter]", "asc"),
                ("contentRating[]", "safe"), ("contentRating[]", "suggestive"),
            ])
            time.sleep(0.3)
            for ch in feed.get("data", []):
                a = ch["attributes"]
                try:
                    num = round(float(a.get("chapter")), 1)
                except (TypeError, ValueError):
                    continue
                if num < 0 or num >= 100000 or num in seen:
                    continue
                seen.add(num)
                vol_id = None
                vol = a.get("volume")
                if vol and str(vol).isdigit() and int(vol) < 32000:
                    v = int(vol)
                    if v not in vol_ids:
                        cur.execute("INSERT IGNORE INTO volumes (series_id, volume_number) VALUES (%s,%s)",
                                    (series_id, v))
                        cur.execute("SELECT volume_id FROM volumes WHERE series_id=%s AND volume_number=%s",
                                    (series_id, v))
                        vol_ids[v] = cur.fetchone()[0]
                    vol_id = vol_ids[v]
                pages = a.get("pages") or None
                released = (a.get("publishAt") or "")[:10] or None
                cur.execute(
                    """INSERT IGNORE INTO chapters (series_id, volume_id, chapter_number,
                                                    language_code, title, release_date, page_count)
                       VALUES (%s,%s,%s,'en',%s,%s,%s)""",
                    (series_id, vol_id, num, (a.get("title") or None) and a["title"][:200],
                     released, pages if pages and pages > 0 else None),
                )
                n += 1
                if n >= MAX_CHAPTERS_PER_SERIES:
                    break
            offset += 500
            if offset >= feed.get("total", 0):
                break
        cat.cn.commit()
        done += 1
        print(f"  {title}: {n} bölüm")
    print(f"[MangaDex] bitti: {done} seri için bölüm yüklendi")


# ---------------------------------------------------------------------
def main():
    ap = argparse.ArgumentParser(description="Panelo açık veri yükleyici")
    ap.add_argument("step", choices=["anilist", "comicvine", "csv", "mangadex", "all"])
    ap.add_argument("--limit", type=int, default=150,
                    help="mangadex adımında bölümü çekilecek seri sayısı")
    ap.add_argument("--csv", default="extra_series.csv")
    args = ap.parse_args()

    cn = connect()
    try:
        cat = Catalog(cn)
        if args.step in ("anilist", "all"):
            import_anilist(cat)
        if args.step in ("comicvine", "all"):
            import_comicvine(cat)
        if args.step in ("csv", "all"):
            import_csv(cat, args.csv)
        if args.step in ("mangadex", "all"):
            import_mangadex(cat, args.limit)
    finally:
        cn.close()


if __name__ == "__main__":
    main()
