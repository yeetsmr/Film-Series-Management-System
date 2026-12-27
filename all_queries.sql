-- CENG454 | Film and Series Management System
-- Sections 1-10 document SQL from the application. They are comments.
-- %s parameters are supplied by MySQL Connector/Python.
-- Only the read-only queries in section 11 run in Workbench.
-- For installation follow README.md.

-- ======================================================================
-- 1. SCHEMA (DDL) - db/schema.sql and db/admin_migration.sql
-- ======================================================================

-- Film and Series Management System - database schema (DDL)
-- Usage: mysql -u root -p < db/schema.sql
-- WARNING: existing tables are dropped, so running this resets the data.

-- CREATE DATABASE IF NOT EXISTS film_series
--     CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
-- USE film_series;

-- Children first, so that no foreign key blocks the drop
-- DROP TABLE IF EXISTS episode;
-- DROP TABLE IF EXISTS season;
-- DROP TABLE IF EXISTS title_platform;
-- DROP TABLE IF EXISTS title_director;
-- DROP TABLE IF EXISTS title_cast;
-- DROP TABLE IF EXISTS title_country;
-- DROP TABLE IF EXISTS title_genre;
-- DROP TABLE IF EXISTS title;
-- DROP TABLE IF EXISTS platform;
-- DROP TABLE IF EXISTS person;
-- DROP TABLE IF EXISTS country;
-- DROP TABLE IF EXISTS genre;
-- DROP TABLE IF EXISTS rating;

-- ------------------------------------------------------------
-- Lookup tables
-- ------------------------------------------------------------

-- CREATE TABLE rating (
--     rating_id INT AUTO_INCREMENT,
--     code      VARCHAR(20) NOT NULL,
--     CONSTRAINT pk_rating PRIMARY KEY (rating_id),
--     CONSTRAINT uq_rating_code UNIQUE (code)
-- ) ENGINE=InnoDB;

-- CREATE TABLE genre (
--     genre_id INT AUTO_INCREMENT,
--     name     VARCHAR(100) NOT NULL,
--     CONSTRAINT pk_genre PRIMARY KEY (genre_id),
--     CONSTRAINT uq_genre_name UNIQUE (name)
-- ) ENGINE=InnoDB;

-- CREATE TABLE country (
--     country_id INT AUTO_INCREMENT,
--     name       VARCHAR(100) NOT NULL,
--     CONSTRAINT pk_country PRIMARY KEY (country_id),
--     CONSTRAINT uq_country_name UNIQUE (name)
-- ) ENGINE=InnoDB;

-- Binary collation: with a general collation UNIQUE would treat names that
-- differ only in accents as the same person.
-- CREATE TABLE person (
--     person_id INT AUTO_INCREMENT,
--     full_name VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
--     CONSTRAINT pk_person PRIMARY KEY (person_id),
--     CONSTRAINT uq_person_full_name UNIQUE (full_name)
-- ) ENGINE=InnoDB;

-- CREATE TABLE platform (
--     platform_id INT AUTO_INCREMENT,
--     name        VARCHAR(100) NOT NULL,
--     CONSTRAINT pk_platform PRIMARY KEY (platform_id),
--     CONSTRAINT uq_platform_name UNIQUE (name)
-- ) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Main table
-- ------------------------------------------------------------

-- CREATE TABLE title (
--     title_id     INT AUTO_INCREMENT,
--     show_id      VARCHAR(16) NOT NULL,
--     type         ENUM('Movie', 'TV Show') NOT NULL,
--     name         VARCHAR(255) NOT NULL,
--     release_year SMALLINT NOT NULL,
--     rating_id    INT NULL,
--     description  VARCHAR(1000) NULL,
--     duration_min SMALLINT NULL,
--     CONSTRAINT pk_title PRIMARY KEY (title_id),
--     CONSTRAINT uq_title_show_id UNIQUE (show_id),
--     -- No CASCADE here: a rating that is still in use cannot be deleted
--     CONSTRAINT fk_title_rating FOREIGN KEY (rating_id)
--         REFERENCES rating (rating_id),
--     CONSTRAINT chk_title_release_year CHECK (release_year >= 1900),
--     -- A movie must have a duration, a TV show must not (it has seasons)
--     CONSTRAINT chk_title_duration CHECK (
--         (type = 'Movie' AND duration_min IS NOT NULL AND duration_min > 0)
--         OR (type = 'TV Show' AND duration_min IS NULL)
--     ),
--     INDEX idx_title_name (name),
--     INDEX idx_title_release_year (release_year)
-- ) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- M:N junction tables
-- Deleting a title removes its links. A lookup row (genre, person, ...)
-- cannot be deleted while a title still uses it.
-- ------------------------------------------------------------

-- CREATE TABLE title_genre (
--     title_id INT NOT NULL,
--     genre_id INT NOT NULL,
--     CONSTRAINT pk_title_genre PRIMARY KEY (title_id, genre_id),
--     CONSTRAINT fk_title_genre_title FOREIGN KEY (title_id)
--         REFERENCES title (title_id) ON DELETE CASCADE,
--     CONSTRAINT fk_title_genre_genre FOREIGN KEY (genre_id)
--         REFERENCES genre (genre_id)
-- ) ENGINE=InnoDB;

-- CREATE TABLE title_country (
--     title_id   INT NOT NULL,
--     country_id INT NOT NULL,
--     CONSTRAINT pk_title_country PRIMARY KEY (title_id, country_id),
--     CONSTRAINT fk_title_country_title FOREIGN KEY (title_id)
--         REFERENCES title (title_id) ON DELETE CASCADE,
--     CONSTRAINT fk_title_country_country FOREIGN KEY (country_id)
--         REFERENCES country (country_id)
-- ) ENGINE=InnoDB;

-- CREATE TABLE title_cast (
--     title_id      INT NOT NULL,
--     person_id     INT NOT NULL,
--     billing_order SMALLINT NOT NULL,
--     CONSTRAINT pk_title_cast PRIMARY KEY (title_id, person_id),
--     CONSTRAINT fk_title_cast_title FOREIGN KEY (title_id)
--         REFERENCES title (title_id) ON DELETE CASCADE,
--     CONSTRAINT fk_title_cast_person FOREIGN KEY (person_id)
--         REFERENCES person (person_id),
--     CONSTRAINT chk_title_cast_order CHECK (billing_order > 0)
-- ) ENGINE=InnoDB;

-- CREATE TABLE title_director (
--     title_id  INT NOT NULL,
--     person_id INT NOT NULL,
--     CONSTRAINT pk_title_director PRIMARY KEY (title_id, person_id),
--     CONSTRAINT fk_title_director_title FOREIGN KEY (title_id)
--         REFERENCES title (title_id) ON DELETE CASCADE,
--     CONSTRAINT fk_title_director_person FOREIGN KEY (person_id)
--         REFERENCES person (person_id)
-- ) ENGINE=InnoDB;

-- CREATE TABLE title_platform (
--     title_id    INT NOT NULL,
--     platform_id INT NOT NULL,
--     date_added  DATE NULL,
--     CONSTRAINT pk_title_platform PRIMARY KEY (title_id, platform_id),
--     CONSTRAINT fk_title_platform_title FOREIGN KEY (title_id)
--         REFERENCES title (title_id) ON DELETE CASCADE,
--     CONSTRAINT fk_title_platform_platform FOREIGN KEY (platform_id)
--         REFERENCES platform (platform_id),
--     INDEX idx_title_platform_date (date_added)
-- ) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- TV show structure: title -> season -> episode
-- ------------------------------------------------------------

-- CREATE TABLE season (
--     season_id     INT AUTO_INCREMENT,
--     title_id      INT NOT NULL,
--     season_number SMALLINT NOT NULL,
--     CONSTRAINT pk_season PRIMARY KEY (season_id),
--     CONSTRAINT uq_season_number UNIQUE (title_id, season_number),
--     CONSTRAINT fk_season_title FOREIGN KEY (title_id)
--         REFERENCES title (title_id) ON DELETE CASCADE,
--     CONSTRAINT chk_season_number CHECK (season_number > 0)
-- ) ENGINE=InnoDB;

-- CREATE TABLE episode (
--     episode_id     INT AUTO_INCREMENT,
--     season_id      INT NOT NULL,
--     episode_number SMALLINT NOT NULL,
--     name           VARCHAR(255) NULL,
--     duration_min   SMALLINT NULL,
--     CONSTRAINT pk_episode PRIMARY KEY (episode_id),
--     CONSTRAINT uq_episode_number UNIQUE (season_id, episode_number),
--     CONSTRAINT fk_episode_season FOREIGN KEY (season_id)
--         REFERENCES season (season_id) ON DELETE CASCADE,
--     CONSTRAINT chk_episode_number CHECK (episode_number > 0),
--     CONSTRAINT chk_episode_duration CHECK (duration_min > 0)
-- ) ENGINE=InnoDB;

-- Admin panel tables (db/admin_migration.sql)
-- USE film_series;
-- CREATE TABLE IF NOT EXISTS users (
--  user_id INT AUTO_INCREMENT PRIMARY KEY,
--  username VARCHAR(50) NOT NULL UNIQUE,
--  email VARCHAR(255) NOT NULL UNIQUE,
--  password_hash VARCHAR(255) NOT NULL,
--  role ENUM('admin','user') NOT NULL DEFAULT 'user',
--  is_active BOOLEAN NOT NULL DEFAULT TRUE,
--  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
-- ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- CREATE TABLE IF NOT EXISTS audit_log (
--  log_id BIGINT AUTO_INCREMENT PRIMARY KEY,
--  actor VARCHAR(50) NOT NULL,
--  action VARCHAR(100) NOT NULL,
--  target VARCHAR(255) NOT NULL,
--  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
-- ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ======================================================================
-- 2. IMPORTING THE NETFLIX CSV (DML) - db/import_netflix.py
-- ======================================================================

-- With --reset, all rows are deleted first (children before parents):
-- DELETE FROM episode;
-- DELETE FROM season;
-- DELETE FROM title_platform;
-- DELETE FROM title_director;
-- DELETE FROM title_cast;
-- DELETE FROM title_country;
-- DELETE FROM title_genre;
-- DELETE FROM title;
-- DELETE FROM platform;
-- DELETE FROM person;
-- DELETE FROM country;
-- DELETE FROM genre;
-- DELETE FROM rating;

-- Without --reset, the import stops if the database already has data:
-- SELECT (SELECT COUNT(*) FROM title) + (SELECT COUNT(*) FROM person) + (SELECT COUNT(*) FROM platform);

-- One INSERT per table, sent in batches with executemany, then one COMMIT
-- (ROLLBACK if anything fails):
-- INSERT INTO rating (rating_id, code) VALUES (%s, %s);
-- INSERT INTO genre (genre_id, name) VALUES (%s, %s);
-- INSERT INTO country (country_id, name) VALUES (%s, %s);
-- INSERT INTO person (person_id, full_name) VALUES (%s, %s);
-- INSERT INTO platform (platform_id, name) VALUES (%s, %s);
-- INSERT INTO title (title_id, show_id, type, name, release_year, rating_id, description, duration_min) VALUES (%s, %s, %s, %s, %s, %s, %s, %s);
-- INSERT INTO title_genre (title_id, genre_id) VALUES (%s, %s);
-- INSERT INTO title_country (title_id, country_id) VALUES (%s, %s);
-- INSERT INTO title_cast (title_id, person_id, billing_order) VALUES (%s, %s, %s);
-- INSERT INTO title_director (title_id, person_id) VALUES (%s, %s);
-- INSERT INTO title_platform (title_id, platform_id, date_added) VALUES (%s, %s, %s);
-- INSERT INTO season (title_id, season_number) VALUES (%s, %s);

-- ======================================================================
-- 3. CATALOG PAGE (DQL)
-- ======================================================================

-- queries.py : get_filter_options()
-- Values for the filter dropdowns on the catalog page.
-- SELECT name
-- FROM genre
-- ORDER BY name ASC;
-- SELECT name
-- FROM country
-- ORDER BY name ASC;
-- SELECT code
-- FROM rating
-- ORDER BY code ASC;
-- SELECT DISTINCT release_year
-- FROM title
-- ORDER BY release_year DESC;

-- queries.py : get_titles()
-- Catalog list. Each filter adds one condition to the WHERE clause, only when
-- the user selected it: name search, type, genre, country, release year,
-- rating and date added. Shown here with every filter selected.
-- First the number of matching titles, for the pagination:
-- SELECT COUNT(*) AS total_count
-- FROM title t
-- LEFT JOIN rating r
--     ON t.rating_id = r.rating_id
-- WHERE t.name LIKE %s
--   AND t.type = %s
--   AND EXISTS (
--         SELECT 1
--         FROM title_genre tg
--         JOIN genre g ON tg.genre_id = g.genre_id
--         WHERE tg.title_id = t.title_id
--         AND g.name = %s
--       )
--   AND EXISTS (
--         SELECT 1
--         FROM title_country tc
--         JOIN country c ON tc.country_id = c.country_id
--         WHERE tc.title_id = t.title_id
--         AND c.name = %s
--       )
--   AND t.release_year = %s
--   AND r.code = %s
--   AND EXISTS (
--         SELECT 1
--         FROM title_platform tp
--         WHERE tp.title_id = t.title_id
--         AND tp.date_added >= %s AND tp.date_added <= %s
--       );

-- Then one page of titles (20 per page) with their genres in one column:
-- SELECT
--     t.title_id,
--     t.name,
--     t.type,
--     t.release_year,
--     r.code AS rating,
--     (
--         SELECT GROUP_CONCAT(
--             DISTINCT g.name
--             ORDER BY g.name
--             SEPARATOR ', '
--         )
--         FROM title_genre tg
--         JOIN genre g
--             ON tg.genre_id = g.genre_id
--         WHERE tg.title_id = t.title_id
--     ) AS genres
-- FROM title t
-- LEFT JOIN rating r
--     ON t.rating_id = r.rating_id
-- WHERE t.name LIKE %s
--   AND t.type = %s
--   AND EXISTS (
--         SELECT 1
--         FROM title_genre tg
--         JOIN genre g ON tg.genre_id = g.genre_id
--         WHERE tg.title_id = t.title_id
--         AND g.name = %s
--       )
--   AND EXISTS (
--         SELECT 1
--         FROM title_country tc
--         JOIN country c ON tc.country_id = c.country_id
--         WHERE tc.title_id = t.title_id
--         AND c.name = %s
--       )
--   AND t.release_year = %s
--   AND r.code = %s
--   AND EXISTS (
--         SELECT 1
--         FROM title_platform tp
--         WHERE tp.title_id = t.title_id
--         AND tp.date_added >= %s AND tp.date_added <= %s
--       )
-- ORDER BY t.name ASC, t.title_id ASC
-- LIMIT %s OFFSET %s;


-- ======================================================================
-- 4. TITLE DETAIL PAGE (DQL)
-- ======================================================================

-- queries.py : get_title_detail()
-- Detail page: one title with its rating, date added, genres, countries, cast, directors, seasons and episodes.
-- SELECT
--     t.title_id,
--     t.show_id,
--     t.type,
--     t.name,
--     t.release_year,
--     r.code AS rating,
--     t.description,
--     t.duration_min,
--     (
--         SELECT MIN(tp.date_added)
--         FROM title_platform tp
--         WHERE tp.title_id = t.title_id
--     ) AS date_added
-- FROM title t
-- LEFT JOIN rating r
--     ON t.rating_id = r.rating_id
-- WHERE t.title_id = %s;
-- SELECT g.name
-- FROM genre g
-- INNER JOIN title_genre tg
--     ON g.genre_id = tg.genre_id
-- WHERE tg.title_id = %s
-- ORDER BY g.name;
-- SELECT c.name
-- FROM country c
-- INNER JOIN title_country tc
--     ON c.country_id = tc.country_id
-- WHERE tc.title_id = %s
-- ORDER BY c.name;
-- SELECT p.full_name
-- FROM person p
-- INNER JOIN title_cast tc
--     ON p.person_id = tc.person_id
-- WHERE tc.title_id = %s
-- ORDER BY tc.billing_order, p.person_id;
-- SELECT p.full_name
-- FROM person p
-- INNER JOIN title_director td
--     ON p.person_id = td.person_id
-- WHERE td.title_id = %s
-- ORDER BY p.full_name;
-- SELECT
--     season_id,
--     season_number
-- FROM season
-- WHERE title_id = %s
-- ORDER BY season_number;
-- SELECT
--     e.season_id,
--     e.episode_number,
--     e.name,
--     e.duration_min
-- FROM episode e
-- INNER JOIN season s
--     ON e.season_id = s.season_id
-- WHERE s.title_id = %s
-- ORDER BY
--     s.season_number,
--     e.episode_number;

-- queries.py : get_title_for_edit()
-- Edit form: the number of seasons is counted from the season table.
-- SELECT COUNT(*) AS season_count FROM season WHERE title_id = %s;


-- ======================================================================
-- 5. ADD A TITLE (DML, one transaction)
-- ======================================================================

-- queries.py : get_or_create()
-- Finds the id of a rating, genre, country, person or platform, and creates
-- it if it does not exist yet (the name column is UNIQUE). Shown for genre;
-- the same query is used for the other lookup tables.
-- INSERT INTO genre (name)
-- VALUES (%s)
-- ON DUPLICATE KEY UPDATE
--     genre_id = LAST_INSERT_ID(genre_id);

-- queries.py : create_title()
-- Add title: the main row, then one row per season for a TV show.
-- INSERT INTO title (
--     show_id,
--     type,
--     name,
--     release_year,
--     rating_id,
--     description,
--     duration_min
-- )
-- VALUES (%s, %s, %s, %s, %s, %s, %s);
-- INSERT INTO season (
--     title_id,
--     season_number
-- )
-- VALUES (%s, %s);

-- queries.py : insert_title_relations()
-- Links a title to its genres, countries, cast and directors (many-to-many link tables).
-- INSERT INTO title_genre (
--     title_id,
--     genre_id
-- )
-- VALUES (%s, %s);
-- INSERT INTO title_country (
--     title_id,
--     country_id
-- )
-- VALUES (%s, %s);
-- INSERT INTO title_cast (
--     title_id,
--     person_id,
--     billing_order
-- )
-- VALUES (%s, %s, %s);
-- INSERT INTO title_director (
--     title_id,
--     person_id
-- )
-- VALUES (%s, %s);

-- queries.py : update_title_platform()
-- Saves the date the title was added to the platform.
-- INSERT INTO title_platform (
--     title_id,
--     platform_id,
--     date_added
-- )
-- VALUES (%s, %s, %s)
-- ON DUPLICATE KEY UPDATE
--     date_added = %s;


-- ======================================================================
-- 6. EDIT A TITLE (DML, one transaction)
-- ======================================================================

-- After deleting the old links, the new ones are inserted with the same
-- INSERT statements as in section 5 (insert_title_relations).

-- queries.py : update_title()
-- Edit title: locks the row, then updates it.
-- SELECT type FROM title
-- WHERE title_id = %s FOR UPDATE;
-- UPDATE title
-- SET type = %s, name = %s, release_year = %s,
--     rating_id = %s, description = %s, duration_min = %s
-- WHERE title_id = %s;

-- queries.py : delete_title_relations()
-- Edit title: removes the old links before the new ones are inserted.
-- DELETE FROM title_genre
-- WHERE title_id = %s;
-- DELETE FROM title_country
-- WHERE title_id = %s;
-- DELETE FROM title_cast
-- WHERE title_id = %s;
-- DELETE FROM title_director
-- WHERE title_id = %s;

-- queries.py : update_seasons()
-- Edit title: adds or removes seasons when the number of seasons changes. A season that has episodes is not removed.
-- SELECT season_id, season_number
-- FROM season
-- WHERE title_id = %s
-- ORDER BY season_number
-- FOR UPDATE;
-- INSERT INTO season (
--     title_id,
--     season_number
-- )
-- VALUES (%s, %s);
-- SELECT COUNT(*)
-- FROM episode
-- WHERE season_id = %s;
-- DELETE FROM season
-- WHERE season_id = %s;


-- ======================================================================
-- 7. DELETE A TITLE (DML)
-- ======================================================================

-- queries.py : delete_title()
-- Delete title. ON DELETE CASCADE removes its links, seasons and episodes.
-- DELETE FROM title WHERE title_id = %s;


-- ======================================================================
-- 8. SEASONS AND EPISODES (DML)
-- ======================================================================

-- queries.py : add_season()
-- Add a season to a TV show: checks the type and that the season number is free.
-- SELECT type FROM title WHERE title_id = %s FOR UPDATE;
-- SELECT season_id FROM season WHERE title_id = %s AND season_number = %s;
-- INSERT INTO season (title_id, season_number) VALUES (%s, %s);

-- app.py : episode()
-- Finds the title and season number of a season (used to redirect after adding an episode).
-- SELECT title_id, season_number FROM season WHERE season_id = %s;

-- queries.py : add_episode()
-- Add an episode to a season: checks that the episode number is free.
-- SELECT s.title_id, s.season_number FROM season s
--                 JOIN title t ON t.title_id = s.title_id
--                 WHERE s.season_id = %s AND t.type = 'TV Show' FOR UPDATE;
-- SELECT episode_id FROM episode WHERE season_id = %s AND episode_number = %s;
-- INSERT INTO episode (season_id, episode_number, name, duration_min)
--                 VALUES (%s, %s, %s, %s);


-- ======================================================================
-- 9. STATISTICS PAGE (DQL)
-- ======================================================================

-- queries.py : get_statistics()
-- Statistics page: titles per genre, per country, per release year and per type.
-- SELECT g.name AS label, COUNT(DISTINCT tg.title_id) AS count
--             FROM genre g JOIN title_genre tg ON g.genre_id = tg.genre_id
--             GROUP BY g.genre_id, g.name ORDER BY count DESC, label;
-- SELECT c.name AS label, COUNT(DISTINCT tc.title_id) AS count
--             FROM country c JOIN title_country tc ON c.country_id = tc.country_id
--             GROUP BY c.country_id, c.name ORDER BY count DESC, label;
-- SELECT release_year AS label, COUNT(*) AS count
--             FROM title GROUP BY release_year ORDER BY release_year DESC;
-- SELECT type AS label, COUNT(*) AS count
--             FROM title GROUP BY type ORDER BY count DESC, label;


-- ======================================================================
-- 10. LOGIN, USERS AND AUDIT LOG
-- ======================================================================

-- auth.py : load_user()
-- Loads the logged-in user on every request.
-- SELECT user_id, username, role, is_active FROM users WHERE user_id=%s;

-- auth.py : login()
-- Login: finds the user by username (the password hash is checked in Python).
-- SELECT * FROM users WHERE username=%s;

-- create_admin.py : <module>()
-- create_admin.py: creates the first administrator.
-- INSERT INTO users(username,email,password_hash,role) VALUES (%s,%s,%s,%s);

-- admin.py : audit()
-- Writes one row to the audit log.
-- INSERT INTO audit_log(actor,action,target) VALUES (%s,%s,%s);

-- admin.py : dashboard()
-- Admin dashboard counters.
-- SELECT COUNT(*) AS users, COALESCE(SUM(role='admin' AND is_active=1),0) AS admins FROM users;
-- SELECT COUNT(*) AS titles FROM title;

-- admin.py : users()
-- Admin: list of users.
-- SELECT user_id,username,email,role,is_active FROM users ORDER BY user_id;

-- admin.py : new_user()
-- Admin: create a user and log it, in one transaction.
-- INSERT INTO users(username,email,password_hash,role) VALUES (%s,%s,%s,%s);
-- INSERT INTO audit_log(actor,action,target) VALUES (%s,%s,%s);

-- admin.py : change_user()
-- Admin: change a user's role, activate or deactivate, or delete, and log it, in one transaction.
-- SELECT user_id,username,role,is_active FROM users ORDER BY user_id FOR UPDATE;
-- UPDATE users SET role=%s WHERE user_id=%s;
-- UPDATE users SET is_active=NOT is_active WHERE user_id=%s;
-- DELETE FROM users WHERE user_id=%s;
-- INSERT INTO audit_log(actor,action,target) VALUES (%s,%s,%s);

-- admin.py : logs()
-- Admin: the latest 200 audit log entries.
-- SELECT * FROM audit_log ORDER BY log_id DESC LIMIT 200;


-- ======================================================================
-- 11. SAMPLE QUERIES FOR THE DEMO - db/sample_queries.sql
-- ======================================================================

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

-- Account summary after db/admin_migration.sql
SELECT role, is_active, COUNT(*) AS accounts FROM users GROUP BY role, is_active;
SELECT created_at, actor, action, target FROM audit_log ORDER BY log_id DESC LIMIT 20;
