"""Loads netflix_titles.csv into the normalized film_series tables.

Usage: python db/import_netflix.py path/to/netflix_titles.csv [--reset]

Run db/schema.sql first. The import only works on an empty database;
--reset deletes ALL existing rows (including ones added from the form) first.
Everything is loaded in one transaction, so an error leaves nothing half done.
"""
import argparse
import csv
import os
import re
import sys
from datetime import datetime

import mysql.connector
from dotenv import load_dotenv

BATCH_SIZE = 5000
PLATFORM_ID = 1  # the CSV only contains Netflix

# Children first, because of the foreign keys
TABLES = (
    "episode", "season", "title_platform", "title_director", "title_cast",
    "title_country", "title_genre", "title",
    "platform", "person", "country", "genre", "rating",
)

DURATION = re.compile(r"(\d+) (min|Seasons?)")


class Lookup:
    """Gives every distinct value an id: {value: id}.

    ignore_case must match the column's collation, otherwise two spellings
    would get two ids here but break the UNIQUE constraint in MySQL.
    """

    def __init__(self, ignore_case=True):
        self.ignore_case = ignore_case
        self.ids = {}
        self.rows = []

    def get(self, value):
        key = value.casefold() if self.ignore_case else value
        if key not in self.ids:
            self.ids[key] = len(self.ids) + 1
            self.rows.append((self.ids[key], value))
        return self.ids[key]


def split_list(text):
    """'A, B,, A ' -> ['A', 'B'] (trimmed, no blanks, no repeats, same order)"""
    names = (" ".join(part.split()) for part in text.split(","))
    return list(dict.fromkeys(name for name in names if name))


def parse_date(text):
    """' August 4, 2017' -> date(2017, 8, 4), blank -> None"""
    text = text.strip()
    if not text:
        return None
    # Netflix dates use English month names regardless of the local OS language.
    months = "January February March April May June July August September October November December".split()
    month, day, year = text.split()
    return datetime(int(year), months.index(month) + 1, int(day.rstrip(","))).date()


def clean_rating_and_duration(rating, duration):
    """In 3 rows the duration was typed into the rating column; move it back."""
    rating, duration = rating.strip(), duration.strip()
    if not duration and DURATION.fullmatch(rating):
        rating, duration = "", rating
    return rating or None, duration


def parse_duration(title_type, text):
    """Returns (duration_min, season_count); only one of them is filled."""
    match = DURATION.fullmatch(text)
    if not match or (match[2] == "min") != (title_type == "Movie"):
        raise ValueError(f"unexpected duration {text!r} for {title_type}")
    number = int(match[1])
    return (number, 0) if title_type == "Movie" else (None, number)


def build_rows(csv_path):
    """Reads the CSV and returns {table: rows ready to insert}."""
    ratings, genres, countries = Lookup(), Lookup(), Lookup()
    people = Lookup(ignore_case=False)
    rows = {table: [] for table in TABLES}

    with open(csv_path, encoding="utf-8-sig", newline="") as file:
        for title_id, record in enumerate(csv.DictReader(file), start=1):
            try:
                title_type = record["type"].strip()
                rating, duration = clean_rating_and_duration(
                    record["rating"], record["duration"])
                duration_min, season_count = parse_duration(title_type, duration)
                date_added = parse_date(record["date_added"])
                release_year = int(record["release_year"])
            except ValueError as error:
                raise ValueError(f"{record['show_id']}: {error}") from error

            rows["title"].append((
                title_id, record["show_id"].strip(), title_type,
                record["title"].strip(), release_year,
                ratings.get(rating) if rating else None,
                record["description"].strip() or None, duration_min,
            ))
            rows["title_platform"].append((title_id, PLATFORM_ID, date_added))

            # Sets/dicts of ids: two spellings may point to the same row
            genre_ids = {genres.get(g) for g in split_list(record["listed_in"])}
            rows["title_genre"] += [(title_id, i) for i in sorted(genre_ids)]

            country_ids = {countries.get(c) for c in split_list(record["country"])}
            rows["title_country"] += [(title_id, i) for i in sorted(country_ids)]

            rows["title_director"] += [
                (title_id, people.get(name))
                for name in split_list(record["director"])]
            rows["title_cast"] += [
                (title_id, people.get(name), order)
                for order, name in enumerate(split_list(record["cast"]), start=1)]
            rows["season"] += [
                (title_id, number) for number in range(1, season_count + 1)]

    rows["rating"] = ratings.rows
    rows["genre"] = genres.rows
    rows["country"] = countries.rows
    rows["person"] = people.rows
    rows["platform"] = [(PLATFORM_ID, "Netflix")]
    return rows


INSERTS = {
    "rating": "INSERT INTO rating (rating_id, code) VALUES (%s, %s)",
    "genre": "INSERT INTO genre (genre_id, name) VALUES (%s, %s)",
    "country": "INSERT INTO country (country_id, name) VALUES (%s, %s)",
    "person": "INSERT INTO person (person_id, full_name) VALUES (%s, %s)",
    "platform": "INSERT INTO platform (platform_id, name) VALUES (%s, %s)",
    "title": "INSERT INTO title (title_id, show_id, type, name, release_year,"
             " rating_id, description, duration_min)"
             " VALUES (%s, %s, %s, %s, %s, %s, %s, %s)",
    "title_genre": "INSERT INTO title_genre (title_id, genre_id) VALUES (%s, %s)",
    "title_country": "INSERT INTO title_country (title_id, country_id) VALUES (%s, %s)",
    "title_cast": "INSERT INTO title_cast (title_id, person_id, billing_order)"
                  " VALUES (%s, %s, %s)",
    "title_director": "INSERT INTO title_director (title_id, person_id) VALUES (%s, %s)",
    "title_platform": "INSERT INTO title_platform (title_id, platform_id, date_added)"
                      " VALUES (%s, %s, %s)",
    "season": "INSERT INTO season (title_id, season_number) VALUES (%s, %s)",
}


def load(conn, rows, reset=False):
    cursor = conn.cursor()
    try:
        if reset:
            for table in TABLES:
                cursor.execute(f"DELETE FROM {table}")
        else:
            cursor.execute("SELECT (SELECT COUNT(*) FROM title)"
                           " + (SELECT COUNT(*) FROM person)"
                           " + (SELECT COUNT(*) FROM platform)")
            if cursor.fetchone()[0]:
                sys.exit("The database is not empty. Use --reset to delete"
                         " all rows and import again.")

        for table, sql in INSERTS.items():
            data = rows[table]
            for start in range(0, len(data), BATCH_SIZE):
                cursor.executemany(sql, data[start:start + BATCH_SIZE])
            print(f"{table:<15} {len(data):>6} rows")
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        cursor.close()


def main():
    parser = argparse.ArgumentParser(description="Import netflix_titles.csv")
    parser.add_argument("csv_path")
    parser.add_argument("--reset", action="store_true",
                        help="delete all existing rows before importing")
    args = parser.parse_args()

    rows = build_rows(args.csv_path)

    load_dotenv()
    conn = mysql.connector.connect(
        host=os.getenv("DB_HOST", "localhost"),
        port=int(os.getenv("DB_PORT", "3306")),
        user=os.getenv("DB_USER", "root"),
        password=os.getenv("DB_PASSWORD"),
        database=os.getenv("DB_NAME", "film_series"),
        charset="utf8mb4",
        # The connector's C extension failed to connect on one of our machines
        use_pure=True,
    )
    try:
        load(conn, rows, reset=args.reset)
    finally:
        conn.close()
    print("Import finished.")


if __name__ == "__main__":
    main()
