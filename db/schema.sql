-- Film and Series Management System - database schema (DDL)
-- Usage: mysql -u root -p < db/schema.sql
-- WARNING: existing tables are dropped, so running this resets the data.

CREATE DATABASE IF NOT EXISTS film_series
    CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE film_series;

-- Children first, so that no foreign key blocks the drop
DROP TABLE IF EXISTS episode;
DROP TABLE IF EXISTS season;
DROP TABLE IF EXISTS title_platform;
DROP TABLE IF EXISTS title_director;
DROP TABLE IF EXISTS title_cast;
DROP TABLE IF EXISTS title_country;
DROP TABLE IF EXISTS title_genre;
DROP TABLE IF EXISTS title;
DROP TABLE IF EXISTS platform;
DROP TABLE IF EXISTS person;
DROP TABLE IF EXISTS country;
DROP TABLE IF EXISTS genre;
DROP TABLE IF EXISTS rating;

-- ------------------------------------------------------------
-- Lookup tables
-- ------------------------------------------------------------

CREATE TABLE rating (
    rating_id INT AUTO_INCREMENT,
    code      VARCHAR(20) NOT NULL,
    CONSTRAINT pk_rating PRIMARY KEY (rating_id),
    CONSTRAINT uq_rating_code UNIQUE (code)
) ENGINE=InnoDB;

CREATE TABLE genre (
    genre_id INT AUTO_INCREMENT,
    name     VARCHAR(100) NOT NULL,
    CONSTRAINT pk_genre PRIMARY KEY (genre_id),
    CONSTRAINT uq_genre_name UNIQUE (name)
) ENGINE=InnoDB;

CREATE TABLE country (
    country_id INT AUTO_INCREMENT,
    name       VARCHAR(100) NOT NULL,
    CONSTRAINT pk_country PRIMARY KEY (country_id),
    CONSTRAINT uq_country_name UNIQUE (name)
) ENGINE=InnoDB;

-- Binary collation: with a general collation UNIQUE would treat names that
-- differ only in accents as the same person.
CREATE TABLE person (
    person_id INT AUTO_INCREMENT,
    full_name VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
    CONSTRAINT pk_person PRIMARY KEY (person_id),
    CONSTRAINT uq_person_full_name UNIQUE (full_name)
) ENGINE=InnoDB;

CREATE TABLE platform (
    platform_id INT AUTO_INCREMENT,
    name        VARCHAR(100) NOT NULL,
    CONSTRAINT pk_platform PRIMARY KEY (platform_id),
    CONSTRAINT uq_platform_name UNIQUE (name)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Main table
-- ------------------------------------------------------------

CREATE TABLE title (
    title_id     INT AUTO_INCREMENT,
    show_id      VARCHAR(16) NOT NULL,
    type         ENUM('Movie', 'TV Show') NOT NULL,
    name         VARCHAR(255) NOT NULL,
    release_year SMALLINT NOT NULL,
    rating_id    INT NULL,
    description  VARCHAR(1000) NULL,
    duration_min SMALLINT NULL,
    CONSTRAINT pk_title PRIMARY KEY (title_id),
    CONSTRAINT uq_title_show_id UNIQUE (show_id),
    -- No CASCADE here: a rating that is still in use cannot be deleted
    CONSTRAINT fk_title_rating FOREIGN KEY (rating_id)
        REFERENCES rating (rating_id),
    CONSTRAINT chk_title_release_year CHECK (release_year >= 1900),
    -- A movie must have a duration, a TV show must not (it has seasons)
    CONSTRAINT chk_title_duration CHECK (
        (type = 'Movie' AND duration_min IS NOT NULL AND duration_min > 0)
        OR (type = 'TV Show' AND duration_min IS NULL)
    ),
    INDEX idx_title_name (name),
    INDEX idx_title_release_year (release_year)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- M:N junction tables
-- Deleting a title removes its links. A lookup row (genre, person, ...)
-- cannot be deleted while a title still uses it.
-- ------------------------------------------------------------

CREATE TABLE title_genre (
    title_id INT NOT NULL,
    genre_id INT NOT NULL,
    CONSTRAINT pk_title_genre PRIMARY KEY (title_id, genre_id),
    CONSTRAINT fk_title_genre_title FOREIGN KEY (title_id)
        REFERENCES title (title_id) ON DELETE CASCADE,
    CONSTRAINT fk_title_genre_genre FOREIGN KEY (genre_id)
        REFERENCES genre (genre_id)
) ENGINE=InnoDB;

CREATE TABLE title_country (
    title_id   INT NOT NULL,
    country_id INT NOT NULL,
    CONSTRAINT pk_title_country PRIMARY KEY (title_id, country_id),
    CONSTRAINT fk_title_country_title FOREIGN KEY (title_id)
        REFERENCES title (title_id) ON DELETE CASCADE,
    CONSTRAINT fk_title_country_country FOREIGN KEY (country_id)
        REFERENCES country (country_id)
) ENGINE=InnoDB;

CREATE TABLE title_cast (
    title_id      INT NOT NULL,
    person_id     INT NOT NULL,
    billing_order SMALLINT NOT NULL,
    CONSTRAINT pk_title_cast PRIMARY KEY (title_id, person_id),
    CONSTRAINT fk_title_cast_title FOREIGN KEY (title_id)
        REFERENCES title (title_id) ON DELETE CASCADE,
    CONSTRAINT fk_title_cast_person FOREIGN KEY (person_id)
        REFERENCES person (person_id),
    CONSTRAINT chk_title_cast_order CHECK (billing_order > 0)
) ENGINE=InnoDB;

CREATE TABLE title_director (
    title_id  INT NOT NULL,
    person_id INT NOT NULL,
    CONSTRAINT pk_title_director PRIMARY KEY (title_id, person_id),
    CONSTRAINT fk_title_director_title FOREIGN KEY (title_id)
        REFERENCES title (title_id) ON DELETE CASCADE,
    CONSTRAINT fk_title_director_person FOREIGN KEY (person_id)
        REFERENCES person (person_id)
) ENGINE=InnoDB;

CREATE TABLE title_platform (
    title_id    INT NOT NULL,
    platform_id INT NOT NULL,
    date_added  DATE NULL,
    CONSTRAINT pk_title_platform PRIMARY KEY (title_id, platform_id),
    CONSTRAINT fk_title_platform_title FOREIGN KEY (title_id)
        REFERENCES title (title_id) ON DELETE CASCADE,
    CONSTRAINT fk_title_platform_platform FOREIGN KEY (platform_id)
        REFERENCES platform (platform_id),
    INDEX idx_title_platform_date (date_added)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- TV show structure: title -> season -> episode
-- ------------------------------------------------------------

CREATE TABLE season (
    season_id     INT AUTO_INCREMENT,
    title_id      INT NOT NULL,
    season_number SMALLINT NOT NULL,
    CONSTRAINT pk_season PRIMARY KEY (season_id),
    CONSTRAINT uq_season_number UNIQUE (title_id, season_number),
    CONSTRAINT fk_season_title FOREIGN KEY (title_id)
        REFERENCES title (title_id) ON DELETE CASCADE,
    CONSTRAINT chk_season_number CHECK (season_number > 0)
) ENGINE=InnoDB;

CREATE TABLE episode (
    episode_id     INT AUTO_INCREMENT,
    season_id      INT NOT NULL,
    episode_number SMALLINT NOT NULL,
    name           VARCHAR(255) NULL,
    duration_min   SMALLINT NULL,
    CONSTRAINT pk_episode PRIMARY KEY (episode_id),
    CONSTRAINT uq_episode_number UNIQUE (season_id, episode_number),
    CONSTRAINT fk_episode_season FOREIGN KEY (season_id)
        REFERENCES season (season_id) ON DELETE CASCADE,
    CONSTRAINT chk_episode_number CHECK (episode_number > 0),
    CONSTRAINT chk_episode_duration CHECK (duration_min > 0)
) ENGINE=InnoDB;
