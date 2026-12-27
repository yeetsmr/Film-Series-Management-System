from db import query, execute, transaction
from uuid import uuid4

PAGE_SIZE = 20


def get_titles(filters=None, page=1):

    filters = filters or {}
    try:
        page = max(1, int(page))
    except (TypeError, ValueError):
        page = 1

    conditions = []
    params = []

    # Search by title name
    if filters.get("q"):
        conditions.append("t.name LIKE %s")
        params.append(f"%{filters['q']}%")

    # Filter by Movie or TV Show
    if filters.get("type"):
        conditions.append("t.type = %s")
        params.append(filters["type"])

    # Filter by genre
    if filters.get("genre"):
        conditions.append("""
            EXISTS (
                SELECT 1
                FROM title_genre tg
                JOIN genre g ON tg.genre_id = g.genre_id
                WHERE tg.title_id = t.title_id
                AND g.name = %s
            )
        """)
        params.append(filters["genre"])

    # Filter by country
    if filters.get("country"):
        conditions.append("""
            EXISTS (
                SELECT 1
                FROM title_country tc
                JOIN country c ON tc.country_id = c.country_id
                WHERE tc.title_id = t.title_id
                AND c.name = %s
            )
        """)
        params.append(filters["country"])

    # Filter by release year
    if filters.get("year"):
        conditions.append("t.release_year = %s")
        params.append(filters["year"])

    # Filter by age rating
    if filters.get("rating"):
        conditions.append("r.code = %s")
        params.append(filters["rating"])

    # Filter by platform addition date
    date_conditions = []

    if filters.get("added_from"):
        date_conditions.append("tp.date_added >= %s")
        params.append(filters["added_from"])

    if filters.get("added_to"):
        date_conditions.append("tp.date_added <= %s")
        params.append(filters["added_to"])

    if date_conditions:
        conditions.append("""
            EXISTS (
                SELECT 1
                FROM title_platform tp
                WHERE tp.title_id = t.title_id
                AND """ + " AND ".join(date_conditions) + """
            )
        """)

    # Build WHERE clause
    where_clause = ""

    if conditions:
        where_clause = "WHERE " + " AND ".join(conditions)

    # Count matching titles
    count_sql = f"""
        SELECT COUNT(*) AS total_count
        FROM title t
        LEFT JOIN rating r
            ON t.rating_id = r.rating_id
        {where_clause}
    """

    count_result = query(count_sql, tuple(params))

    total_count = count_result[0]["total_count"]

    # Calculate total pages
    total_pages = max(
        1, (total_count + PAGE_SIZE - 1) // PAGE_SIZE
    )

    page = min(page, total_pages)

    offset = (page - 1) * PAGE_SIZE

    # Retrieve matching titles
    sql = f"""
        SELECT
            t.title_id,
            t.name,
            t.type,
            t.release_year,
            r.code AS rating,

            (
                SELECT GROUP_CONCAT(
                    DISTINCT g.name
                    ORDER BY g.name
                    SEPARATOR ', '
                )
                FROM title_genre tg
                JOIN genre g
                    ON tg.genre_id = g.genre_id
                WHERE tg.title_id = t.title_id
            ) AS genres

        FROM title t

        LEFT JOIN rating r
            ON t.rating_id = r.rating_id

        {where_clause}

        ORDER BY t.name ASC, t.title_id ASC

        LIMIT %s OFFSET %s
    """

    titles = query(
        sql,
        tuple(params + [PAGE_SIZE, offset])
    )

    return {
        "titles": titles,
        "page": page,
        "total_pages": total_pages,
        "total_count": total_count
    }


# ==========================================
# 2. FILTER OPTIONS
# ==========================================

def get_filter_options():

    genres = query("""
        SELECT name
        FROM genre
        ORDER BY name ASC
    """)

    countries = query("""
        SELECT name
        FROM country
        ORDER BY name ASC
    """)

    ratings = query("""
        SELECT code
        FROM rating
        ORDER BY code ASC
    """)

    years = query("""
        SELECT DISTINCT release_year
        FROM title
        ORDER BY release_year DESC
    """)

    return {
        "genres": [row["name"] for row in genres],
        "countries": [row["name"] for row in countries],
        "ratings": [row["code"] for row in ratings],
        "years": [row["release_year"] for row in years]
    }
# ==========================================
# 3. TITLE DETAILS AND RELATED RECORDS
# ==========================================

def get_title_detail(title_id):

    # Get basic title information
    result = query("""
        SELECT
            t.title_id,
            t.show_id,
            t.type,
            t.name,
            t.release_year,
            r.code AS rating,
            t.description,
            t.duration_min,

            (
                SELECT MIN(tp.date_added)
                FROM title_platform tp
                WHERE tp.title_id = t.title_id
            ) AS date_added

        FROM title t

        LEFT JOIN rating r
            ON t.rating_id = r.rating_id

        WHERE t.title_id = %s
    """, (title_id,))

    # Return None if the title does not exist
    if not result:
        return None

    title = result[0]

    # Get genres
    genres = query("""
        SELECT g.name
        FROM genre g

        INNER JOIN title_genre tg
            ON g.genre_id = tg.genre_id

        WHERE tg.title_id = %s

        ORDER BY g.name
    """, (title_id,))

    # Get countries
    countries = query("""
        SELECT c.name
        FROM country c

        INNER JOIN title_country tc
            ON c.country_id = tc.country_id

        WHERE tc.title_id = %s

        ORDER BY c.name
    """, (title_id,))

    # Get cast members
    cast = query("""
        SELECT p.full_name
        FROM person p

        INNER JOIN title_cast tc
            ON p.person_id = tc.person_id

        WHERE tc.title_id = %s

        ORDER BY tc.billing_order, p.person_id
    """, (title_id,))

    # Get directors
    directors = query("""
        SELECT p.full_name
        FROM person p

        INNER JOIN title_director td
            ON p.person_id = td.person_id

        WHERE td.title_id = %s

        ORDER BY p.full_name
    """, (title_id,))

    # Get seasons and episodes for TV shows
    seasons = []

    if title["type"] == "TV Show":

        seasons = query("""
            SELECT
                season_id,
                season_number

            FROM season

            WHERE title_id = %s

            ORDER BY season_number
        """, (title_id,))

        episodes = query("""
            SELECT
                e.season_id,
                e.episode_number,
                e.name,
                e.duration_min

            FROM episode e

            INNER JOIN season s
                ON e.season_id = s.season_id

            WHERE s.title_id = %s

            ORDER BY
                s.season_number,
                e.episode_number
        """, (title_id,))

        # Group episodes by season ID
        episodes_by_season = {}

        for episode in episodes:

            season_id = episode["season_id"]

            episodes_by_season.setdefault(
                season_id, []
            ).append({
                "episode_number": episode["episode_number"],
                "name": episode["name"],
                "duration_min": episode["duration_min"]
            })

        # Attach episodes to their corresponding seasons
        for season in seasons:

            season["episodes"] = episodes_by_season.get(
                season["season_id"], []
            )

    return {
        "title": title,
        "genres": [row["name"] for row in genres],
        "countries": [row["name"] for row in countries],
        "cast": [row["full_name"] for row in cast],
        "directors": [row["full_name"] for row in directors],
        "seasons": seasons
    }


# ==========================================
# 4. TITLE DATA FOR EDIT FORM
# ==========================================

def get_title_for_edit(title_id):

    detail = get_title_detail(title_id)

    if detail is None:
        return None

    title = detail["title"].copy()

    title["genres"] = detail["genres"]
    title["countries"] = detail["countries"]
    title["cast"] = detail["cast"]
    title["directors"] = detail["directors"]
    title["season_count"] = query(
        "SELECT COUNT(*) AS season_count FROM season WHERE title_id = %s",
        (title_id,)
    )[0]["season_count"]

    return title
# ==========================================
# 5. HELPER FUNCTIONS FOR DML OPERATIONS
# ==========================================

LOOKUP_TABLES = {
    "rating": ("rating_id", "code"),
    "genre": ("genre_id", "name"),
    "country": ("country_id", "name"),
    "person": ("person_id", "full_name"),
    "platform": ("platform_id", "name")
}


def get_or_create(cursor, table, value):

    value = str(value or "").strip()

    if not value:
        return None

    if table not in LOOKUP_TABLES:
        raise ValueError("Invalid lookup table")

    id_column, value_column = LOOKUP_TABLES[table]

    sql = f"""
        INSERT INTO {table} ({value_column})
        VALUES (%s)

        ON DUPLICATE KEY UPDATE
            {id_column} = LAST_INSERT_ID({id_column})
    """

    cursor.execute(sql, (value,))

    return cursor.lastrowid


def generate_show_id():

    return "u" + uuid4().hex[:15]


def clean_list(values):

    result = []
    seen = set()

    for value in values or []:

        value = value.strip()
        key = value.casefold()

        if value and key not in seen:

            result.append(value)
            seen.add(key)

    return result
def insert_title_relations(cursor, title_id, data):

    # Insert genre relationships
    for genre in clean_list(data.get("genres")):

        genre_id = get_or_create(
            cursor, "genre", genre
        )

        cursor.execute("""
            INSERT INTO title_genre (
                title_id,
                genre_id
            )
            VALUES (%s, %s)
        """, (title_id, genre_id))


    # Insert country relationships
    for country in clean_list(data.get("countries")):

        country_id = get_or_create(
            cursor, "country", country
        )

        cursor.execute("""
            INSERT INTO title_country (
                title_id,
                country_id
            )
            VALUES (%s, %s)
        """, (title_id, country_id))


    # Insert cast relationships
    for order, actor in enumerate(
        clean_list(data.get("cast")), start=1
    ):

        person_id = get_or_create(
            cursor, "person", actor
        )

        cursor.execute("""
            INSERT INTO title_cast (
                title_id,
                person_id,
                billing_order
            )
            VALUES (%s, %s, %s)
        """, (title_id, person_id, order))


    # Insert director relationships
    for director in clean_list(data.get("directors")):

        person_id = get_or_create(
            cursor, "person", director
        )

        cursor.execute("""
            INSERT INTO title_director (
                title_id,
                person_id
            )
            VALUES (%s, %s)
        """, (title_id, person_id))


    # Insert platform relationship
    update_title_platform(cursor, title_id, data)


# ==========================================
# 6. CREATE TITLE
# ==========================================

def create_title(data):

    title_type = data["type"]

    if title_type not in ("Movie", "TV Show"):
        raise ValueError("Invalid title type")

    duration_min = None
    season_count = 0

    # Movie-specific information
    if title_type == "Movie":

        duration_min = int(data["duration_min"])

        if duration_min <= 0:
            raise ValueError("Duration must be positive")

    # TV Show-specific information
    else:

        season_count = int(data["season_count"])

        if not 1 <= season_count <= 32767:
            raise ValueError("Season count must be between 1 and 32767")


    with transaction() as conn:

        cursor = conn.cursor()

        try:

            # Get or create rating
            rating_id = get_or_create(
                cursor,
                "rating",
                data.get("rating")
            )

            # Generate unique show ID
            show_id = generate_show_id()

            # Insert main title record
            cursor.execute("""
                INSERT INTO title (
                    show_id,
                    type,
                    name,
                    release_year,
                    rating_id,
                    description,
                    duration_min
                )
                VALUES (%s, %s, %s, %s, %s, %s, %s)
            """, (
                show_id,
                title_type,
                data["name"].strip(),
                int(data["release_year"]),
                rating_id,
                data.get("description") or None,
                duration_min
            ))

            # Get newly inserted title ID
            title_id = cursor.lastrowid

            # Insert related records
            insert_title_relations(
                cursor,
                title_id,
                data
            )

            # Create seasons for TV shows
            if title_type == "TV Show":

                season_records = [
                    (title_id, season_number)
                    for season_number in range(
                        1, season_count + 1
                    )
                ]

                cursor.executemany("""
                    INSERT INTO season (
                        title_id,
                        season_number
                    )
                    VALUES (%s, %s)
                """, season_records)

        finally:

            cursor.close()

    return title_id
# ==========================================
# 7. UPDATE HELPER FUNCTIONS
# ==========================================

def delete_title_relations(cursor, title_id):

    cursor.execute("""
        DELETE FROM title_genre
        WHERE title_id = %s
    """, (title_id,))

    cursor.execute("""
        DELETE FROM title_country
        WHERE title_id = %s
    """, (title_id,))

    cursor.execute("""
        DELETE FROM title_cast
        WHERE title_id = %s
    """, (title_id,))

    cursor.execute("""
        DELETE FROM title_director
        WHERE title_id = %s
    """, (title_id,))


def update_title_platform(cursor, title_id, data):

    platform_name = data.get("platform") or "Netflix"

    platform_id = get_or_create(
        cursor, "platform", platform_name
    )

    cursor.execute("""
        INSERT INTO title_platform (
            title_id,
            platform_id,
            date_added
        )
        VALUES (%s, %s, %s)

        ON DUPLICATE KEY UPDATE
            date_added = %s
    """, (
        title_id,
        platform_id,
        data.get("date_added") or None,
        data.get("date_added") or None
    ))


# ==========================================
# 8. UPDATE SEASONS
# ==========================================

def update_seasons(cursor, title_id, season_count):

    # Get existing seasons
    cursor.execute("""
        SELECT season_id, season_number
        FROM season
        WHERE title_id = %s
        ORDER BY season_number
        FOR UPDATE
    """, (title_id,))

    existing_seasons = cursor.fetchall()

    current_count = len(existing_seasons)

    # Add new seasons
    if season_count > current_count:

        existing_numbers = [
            row[1] for row in existing_seasons
        ]

        max_number = max(existing_numbers, default=0)

        difference = season_count - current_count

        new_seasons = [
            (title_id, max_number + i)
            for i in range(1, difference + 1)
        ]

        cursor.executemany("""
            INSERT INTO season (
                title_id,
                season_number
            )
            VALUES (%s, %s)
        """, new_seasons)

    # Remove unnecessary seasons
    elif season_count < current_count:

        seasons_to_remove = existing_seasons[season_count:]

        for season_id, season_number in seasons_to_remove:

            # Check whether the season has episodes
            cursor.execute("""
                SELECT COUNT(*)
                FROM episode
                WHERE season_id = %s
            """, (season_id,))

            episode_count = cursor.fetchone()[0]

            if episode_count > 0:

                raise ValueError(
                    f"Season {season_number} contains episodes "
                    "and cannot be removed."
                )

            cursor.execute("""
                DELETE FROM season
                WHERE season_id = %s
            """, (season_id,))

# ==========================================
# 9. UPDATE TITLE
# ==========================================

def update_title(title_id, data):
    title_type = data["type"]
    if title_type not in ("Movie", "TV Show"):
        raise ValueError("Invalid title type")

    duration_min = None
    season_count = 0
    if title_type == "Movie":
        duration_min = int(data["duration_min"])
        if duration_min <= 0:
            raise ValueError("Duration must be positive")
    else:
        season_count = int(data["season_count"])
        if not 1 <= season_count <= 32767:
            raise ValueError("Season count must be between 1 and 32767")

    with transaction() as conn:
        cursor = conn.cursor()
        try:
            cursor.execute("""
                SELECT type FROM title
                WHERE title_id = %s FOR UPDATE
            """, (title_id,))
            existing_title = cursor.fetchone()
            if existing_title is None:
                raise ValueError("Title not found")

            rating_id = get_or_create(cursor, "rating", data.get("rating"))
            if existing_title[0] == "TV Show" and title_type == "Movie":
                update_seasons(cursor, title_id, 0)

            cursor.execute("""
                UPDATE title
                SET type = %s, name = %s, release_year = %s,
                    rating_id = %s, description = %s, duration_min = %s
                WHERE title_id = %s
            """, (
                title_type, data["name"].strip(), int(data["release_year"]),
                rating_id, data.get("description") or None, duration_min, title_id
            ))
            delete_title_relations(cursor, title_id)
            insert_title_relations(cursor, title_id, data)
            if title_type == "TV Show":
                update_seasons(cursor, title_id, season_count)
        finally:
            cursor.close()
    return title_id


# ==========================================
# 10. DELETE TITLE
# ==========================================

def delete_title(title_id):
    result = execute("""
        DELETE FROM title WHERE title_id = %s
    """, (title_id,))
    return result["rowcount"] > 0


# ==========================================
# 11. ADD SEASON AND EPISODE
# ==========================================

def add_season(title_id, season_number):
    season_number = int(season_number)
    if season_number <= 0:
        raise ValueError('Season number must be positive.')

    with transaction() as conn:
        cursor = conn.cursor()
        try:
            cursor.execute('SELECT type FROM title WHERE title_id = %s FOR UPDATE', (title_id,))
            row = cursor.fetchone()
            if not row or row[0] != 'TV Show':
                raise ValueError('TV show not found.')
            cursor.execute('SELECT season_id FROM season WHERE title_id = %s AND season_number = %s', (title_id, season_number))
            if cursor.fetchone():
                raise ValueError('Season already exists.')
            cursor.execute('INSERT INTO season (title_id, season_number) VALUES (%s, %s)', (title_id, season_number))
        finally:
            cursor.close()
    return season_number


def add_episode(season_id, episode_number, name=None, duration_min=None):
    episode_number = int(episode_number)
    duration_min = int(duration_min) if duration_min not in (None, '') else None
    if episode_number <= 0 or (duration_min is not None and duration_min <= 0):
        raise ValueError('Episode number and duration must be positive.')

    with transaction() as conn:
        cursor = conn.cursor()
        try:
            cursor.execute('''SELECT s.title_id, s.season_number FROM season s
                JOIN title t ON t.title_id = s.title_id
                WHERE s.season_id = %s AND t.type = 'TV Show' FOR UPDATE''', (season_id,))
            row = cursor.fetchone()
            if not row:
                raise ValueError('Season not found.')
            title_id, season_number = row
            cursor.execute('SELECT episode_id FROM episode WHERE season_id = %s AND episode_number = %s', (season_id, episode_number))
            if cursor.fetchone():
                raise ValueError('Episode already exists.')
            cursor.execute('''INSERT INTO episode (season_id, episode_number, name, duration_min)
                VALUES (%s, %s, %s, %s)''', (season_id, episode_number, (name or '').strip() or None, duration_min))
        finally:
            cursor.close()
    return title_id, season_number


# ==========================================
# 12. CATALOG STATISTICS
# ==========================================

def get_statistics():
    return {
        'by_genre': query('''SELECT g.name AS label, COUNT(DISTINCT tg.title_id) AS count
            FROM genre g JOIN title_genre tg ON g.genre_id = tg.genre_id
            GROUP BY g.genre_id, g.name ORDER BY count DESC, label'''),
        'by_country': query('''SELECT c.name AS label, COUNT(DISTINCT tc.title_id) AS count
            FROM country c JOIN title_country tc ON c.country_id = tc.country_id
            GROUP BY c.country_id, c.name ORDER BY count DESC, label'''),
        'by_year': query('''SELECT release_year AS label, COUNT(*) AS count
            FROM title GROUP BY release_year ORDER BY release_year DESC'''),
        'by_type': query('''SELECT type AS label, COUNT(*) AS count
            FROM title GROUP BY type ORDER BY count DESC, label''')
    }
