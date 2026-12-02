import json
import sys
import time
import urllib.request

ENDPOINT = "https://graphql.anilist.co"
OUTPUT = "database/anilist_import.sql"
TARGET_COUNT = 500

QUERY = """
query ($page: Int, $perPage: Int) {
  Page(page: $page, perPage: $perPage) {
    pageInfo { hasNextPage }
    media(type: MANGA, sort: POPULARITY_DESC) {
      id
      title { romaji english native }
      description(asHtml: false)
      countryOfOrigin
      status
      startDate { year }
      endDate { year }
      isAdult
      genres
      format
      averageScore
      chapters
      volumes
      coverImage { extraLarge large }
    }
  }
}
"""


def sql_text(value):
    if value is None:
        return "NULL"
    text = str(value).replace("\n", " ").replace("\r", " ")[:1000]
    return "CONVERT(X'" + text.encode("utf-8").hex().upper() + "' USING utf8mb4)"


def fetch_page(page, per_page=50):
    payload = json.dumps({"query": QUERY, "variables": {"page": page, "perPage": per_page}}).encode("utf-8")
    request = urllib.request.Request(ENDPOINT, data=payload, headers={"Content-Type": "application/json", "Accept": "application/json", "User-Agent": "PaneloDatabaseProject/1.0"})
    for attempt in range(5):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                result = json.loads(response.read().decode("utf-8"))
            if "errors" in result:
                raise RuntimeError(result["errors"])
            return result["data"]["Page"]
        except Exception as error:
            if attempt == 4:
                raise
            time.sleep(2 ** attempt)


def school_id(country, media_format):
    if country == "KR" or media_format == "MANHWA":
        return 2
    if country == "CN" or media_format == "MANHUA":
        return 3
    if country == "JP":
        return 1
    if media_format == "COMIC":
        return 4
    return 1


def status_value(status):
    mapping = {"RELEASING": "ongoing", "FINISHED": "completed", "HIATUS": "hiatus", "CANCELLED": "cancelled", "NOT_YET_RELEASED": "ongoing"}
    return mapping.get(status, "ongoing")


def main():
    media_items = []
    page = 1
    while len(media_items) < TARGET_COUNT:
        page_data = fetch_page(page)
        media_items.extend(page_data["media"])
        if not page_data["pageInfo"]["hasNextPage"]:
            break
        page += 1
        time.sleep(0.8)
    media_items = media_items[:TARGET_COUNT]

    statements = ["USE panelo;", "SET NAMES utf8mb4;"]
    seen_titles = set()

    for media in media_items:
        titles = media["title"]
        title = titles["english"] or titles["romaji"] or titles["native"]
        if not title or title in seen_titles:
            continue
        seen_titles.add(title)
        original = titles["native"] or titles["romaji"] or title
        description = media["description"]
        if description:
            import re
            description = re.sub(r"<[^>]+>", " ", description)
        school = school_id(media["countryOfOrigin"], media["format"])
        start_year = media["startDate"]["year"]
        end_year = media["endDate"]["year"]
        direction = "VERTICAL" if school in (2, 3) else "RTL" if school == 1 else "LTR"
        age_rating = "mature" if media["isAdult"] else "teen"
        cover = (media["coverImage"] or {}).get("extraLarge") or (media["coverImage"] or {}).get("large")

        anilist_id = media["id"]
        average_score = media["averageScore"]
        chapter_count = media["chapters"]
        volume_count = media["volumes"]

        statements.append(
            "INSERT INTO series(title,original_title,description,school_id,publisher_id,status,start_year,end_year,reading_direction,age_rating,cover_path,anilist_id,average_score,chapter_count,volume_count) "
            "VALUES(" + ",".join([
                sql_text(title), sql_text(original), sql_text(description), str(school), "NULL",
                sql_text(status_value(media["status"])), "NULL" if not start_year else str(start_year),
                "NULL" if not end_year else str(end_year), sql_text(direction), sql_text(age_rating), sql_text(cover),
                str(anilist_id), "NULL" if average_score is None else str(round(average_score / 10, 2)),
                "NULL" if chapter_count is None else str(chapter_count),
                "NULL" if volume_count is None else str(volume_count)
            ]) + ") "
            "ON DUPLICATE KEY UPDATE original_title=VALUES(original_title),description=VALUES(description),"
            "school_id=VALUES(school_id),status=VALUES(status),start_year=VALUES(start_year),"
            "end_year=VALUES(end_year),reading_direction=VALUES(reading_direction),"
            "age_rating=VALUES(age_rating),cover_path=VALUES(cover_path),anilist_id=VALUES(anilist_id),"
            "average_score=VALUES(average_score),chapter_count=VALUES(chapter_count),volume_count=VALUES(volume_count);"
        )

        for genre_name in media["genres"]:
            statements.append(
                "INSERT IGNORE INTO genres(genre_id,name) VALUES((SELECT COALESCE(MAX(g.genre_id),0)+1 FROM genres g),"
                + sql_text(genre_name) + ");"
            )
            statements.append(
                "INSERT IGNORE INTO series_genres(series_id,genre_id) "
                "SELECT s.series_id,g.genre_id FROM series s JOIN genres g ON g.name=" + sql_text(genre_name)
                + " WHERE s.title=" + sql_text(title) + ";"
            )

    with open(OUTPUT, "w", encoding="utf-8") as output:
        output.write("\n".join(statements) + "\n")
    print(f"Generated {OUTPUT} with {len(seen_titles)} series")


if __name__ == "__main__":
    main()
