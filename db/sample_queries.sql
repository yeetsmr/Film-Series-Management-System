-- Read-only catalog demo. DDL and cascade examples are comments.
-- Only try the commented examples on a disposable test database.
USE film_series;
SHOW TABLES;
SHOW CREATE TABLE title;
SELECT title_id, name, release_year, duration_min FROM title
WHERE type = 'Movie' ORDER BY title_id LIMIT 10;

-- ============================================================
-- 1. Row counts after the import
-- ============================================================

SELECT type, COUNT(*) AS title_count FROM title GROUP BY type;

SELECT (SELECT COUNT(*) FROM title)   AS titles,
       (SELECT COUNT(*) FROM person)  AS people,
       (SELECT COUNT(*) FROM genre)   AS genres,
       (SELECT COUNT(*) FROM country) AS countries,
       (SELECT COUNT(*) FROM rating)  AS ratings,
       (SELECT COUNT(*) FROM season)  AS seasons;

-- The 3 movies whose duration was in the rating column of the CSV
SELECT show_id, name, duration_min, rating_id
FROM title
WHERE show_id IN ('s5542', 's5795', 's5814');

-- ============================================================
-- 2. DDL "modify": ALTER TABLE
-- ============================================================

-- Add a column, then a constraint on it
-- ALTER TABLE title ADD COLUMN imdb_score DECIMAL(3,1) NULL AFTER duration_min;
-- ALTER TABLE title ADD CONSTRAINT chk_title_imdb_score
--     CHECK (imdb_score BETWEEN 0 AND 10);

-- Change the type of an existing column
-- ALTER TABLE title MODIFY COLUMN imdb_score DECIMAL(4,2) NULL;

-- SHOW COLUMNS FROM title;

-- Put the table back to the agreed schema (CONTRACT.md)
-- ALTER TABLE title DROP CONSTRAINT chk_title_imdb_score;
-- ALTER TABLE title DROP COLUMN imdb_score;

-- ============================================================
-- 3. Constraints at work
-- Each statement below FAILS on purpose. Remove the "-- " and run them
-- one at a time to show the error.
-- ============================================================

-- CHECK: a movie without a duration
-- INSERT INTO title (show_id, type, name, release_year) VALUES ('x1', 'Movie', 'No duration', 2020);

-- CHECK: a TV show with a duration
-- INSERT INTO title (show_id, type, name, release_year, duration_min) VALUES ('x2', 'TV Show', 'Has duration', 2020, 90);

-- UNIQUE: show_id already exists
-- INSERT INTO title (show_id, type, name, release_year, duration_min) VALUES ('s1', 'Movie', 'Duplicate', 2020, 90);

-- FOREIGN KEY: there is no such title
-- INSERT INTO season (title_id, season_number) VALUES (999999, 1);

-- FOREIGN KEY without CASCADE: the genre is still in use
-- DELETE FROM genre WHERE name = 'Dramas';

-- ============================================================
-- 4. Joins
-- ============================================================

-- One title with its genres and countries put back together
SELECT t.name, t.release_year, r.code AS rating,
       GROUP_CONCAT(DISTINCT g.name ORDER BY g.name SEPARATOR ', ') AS genres,
       GROUP_CONCAT(DISTINCT c.name ORDER BY c.name SEPARATOR ', ') AS countries
FROM title t
LEFT JOIN rating r         ON r.rating_id = t.rating_id
LEFT JOIN title_genre tg   ON tg.title_id = t.title_id
LEFT JOIN genre g          ON g.genre_id = tg.genre_id
LEFT JOIN title_country tc ON tc.title_id = t.title_id
LEFT JOIN country c        ON c.country_id = tc.country_id
WHERE t.show_id = 's2'
GROUP BY t.title_id, t.name, t.release_year, r.code;

-- People who both directed and acted in the same title
SELECT p.full_name, COUNT(*) AS title_count
FROM title_director td
JOIN title_cast tc ON tc.title_id = td.title_id AND tc.person_id = td.person_id
JOIN person p      ON p.person_id = td.person_id
GROUP BY p.person_id, p.full_name
ORDER BY title_count DESC, p.full_name
LIMIT 10;

-- ============================================================
-- 5. Summaries: GROUP BY / HAVING
-- ============================================================

-- Top 10 genres
SELECT g.name, COUNT(*) AS title_count
FROM genre g
JOIN title_genre tg ON tg.genre_id = g.genre_id
GROUP BY g.genre_id, g.name
ORDER BY title_count DESC, g.name
LIMIT 10;

-- Countries with at least 100 titles, and their average movie duration
-- (AVG skips TV shows because their duration is NULL)
SELECT c.name, COUNT(*) AS title_count,
       ROUND(AVG(t.duration_min)) AS avg_movie_min
FROM country c
JOIN title_country tc ON tc.country_id = c.country_id
JOIN title t          ON t.title_id = tc.title_id
GROUP BY c.country_id, c.name
HAVING COUNT(*) >= 100
ORDER BY title_count DESC, c.name;

-- TV shows with the most seasons
SELECT t.name, COUNT(*) AS season_count
FROM title t
JOIN season s ON s.title_id = t.title_id
GROUP BY t.title_id, t.name
ORDER BY season_count DESC, t.name
LIMIT 10;

-- Titles added per year
SELECT YEAR(date_added) AS year_added, COUNT(*) AS title_count
FROM title_platform
WHERE date_added IS NOT NULL
GROUP BY YEAR(date_added)
ORDER BY year_added;

-- ============================================================
-- 6. ON DELETE CASCADE
-- Deleting one title removes its seasons, episodes and links.
-- ROLLBACK brings everything back.
-- ============================================================

-- START TRANSACTION;

-- SET @id = (SELECT title_id FROM title WHERE show_id = 's2');
-- INSERT INTO episode (season_id, episode_number, name, duration_min)
-- SELECT season_id, 100, 'Cascade test', 45 FROM season WHERE title_id = @id;

-- SELECT 'before' AS step,
--        (SELECT COUNT(*) FROM season WHERE title_id = @id)      AS seasons,
--        (SELECT COUNT(*) FROM episode WHERE name = 'Cascade test') AS episodes,
--        (SELECT COUNT(*) FROM title_cast WHERE title_id = @id)  AS cast_rows,
--        (SELECT COUNT(*) FROM title_genre WHERE title_id = @id) AS genre_rows;

-- DELETE FROM title WHERE title_id = @id;

-- SELECT 'after' AS step,
--        (SELECT COUNT(*) FROM season WHERE title_id = @id)      AS seasons,
--        (SELECT COUNT(*) FROM episode WHERE name = 'Cascade test') AS episodes,
--        (SELECT COUNT(*) FROM title_cast WHERE title_id = @id)  AS cast_rows,
--        (SELECT COUNT(*) FROM title_genre WHERE title_id = @id) AS genre_rows;

-- ROLLBACK;
