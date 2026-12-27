# Film and Series Management System

A database-driven web application for managing and exploring movies and TV series.

**Gazi University · CENG454 Database Applications · 2026–2027 Fall Semester**

## About the Project

The Film and Series Management System is a web-based application that allows users to browse, search, and filter a catalog of movies and TV series.

Users can filter content based on country, genre, release year, age certification, and Netflix date added. The application also provides detailed content information and statistics.

An administrator panel provides additional functionality for managing catalog entries and user accounts, while an audit logging mechanism records administrative operations.

## Team Members

| Team Member | Student ID | Responsibilities |
|---|---|---|
| İlayda Ayaz | 22118080765 | Database design, DDL, and data import |
| Şevval Özik | 23118080036 | User interface and form validation |
| Hüseyin Yiğit Sümer | 22118080016 | Flask development, SQL queries, and authorization |

## Technologies Used

- **Backend:** Python, Flask
- **Database:** MySQL 8.0.16+
- **Database Connectivity:** MySQL Connector/Python
- **Frontend:** HTML, CSS, and Flask templates
- **Security:** Session-based authentication, role-based authorization, CSRF protection
- **Testing:** Python unittest

## Features

### User Features
- Browse movies and TV series.
- Search the content catalog.
- Filter content by country, genre, release year, age certification, and Netflix date added.
- View detailed information about individual titles.
- Access catalog statistics.

### Administrator Features
- Add, update, and delete catalog entries.
- Manage user accounts.
- Create normal user accounts.
- Access audit logs containing the latest 200 administrative operations.
- Manage content through protected administration pages.

### Security and Authorization
- Session-based user authentication.
- Role-based access control for administrative operations.
- CSRF protection for form submissions.
- Password-protected user accounts.
- Audit logging for administrative activities.

## Installation and Setup

### Requirements

Make sure the following software is installed:

- Python 3.10 or later
- MySQL Server 8.0.16 or later
- MySQL Workbench (recommended)

Extract the project ZIP file and open a PowerShell terminal in the directory containing `app.py`.

### 1. Create a Virtual Environment

```powershell
py -m venv .venv
```

Install the required dependencies:

```powershell
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```

### 2. Configure Environment Variables

Create your local environment configuration file:

```powershell
if (!(Test-Path .env)) { Copy-Item .env.example .env }
```

Generate a secure secret key:

```powershell
.\.venv\Scripts\python.exe -c "import secrets; print(secrets.token_hex(32))"
```

Copy the generated value into the `SECRET_KEY` field in `.env`.

Configure your MySQL connection using the following variables:

- `DB_USER`: MySQL username
- `DB_PASSWORD`: MySQL password
- `SECRET_KEY`: Application secret key

The default database name is `film_series`.

**Important:** Never upload your `.env` file or expose actual database credentials and secret keys.

## Database Setup

The project supports both existing database installations and fresh installations.

### Existing Database

If your catalog data is already imported, execute the following SQL script in MySQL Workbench:

```sql
db/admin_migration.sql
```

This migration creates the missing user and audit log tables.

If an administrator account already exists, proceed directly to the application startup section.

### Fresh Database Installation

There are two available installation methods.

**Option A — Import Data from CSV**

1. Open MySQL Workbench.
2. Execute `db/schema.sql`.
3. Run the following command from the project directory:

```powershell
.\.venv\Scripts\python.exe db/import_netflix.py netflix_titles.csv
```

**Option B — Use the Prepared Database Dump**

Alternatively, execute:

```sql
db/dump.sql
```

The prepared database dump was created using MariaDB 10.4. Do not import the CSV file again when using this method.

**Important:** Both fresh installation methods recreate the existing catalog tables. Back up important data before proceeding.

### Administrator Account Setup

After either fresh installation method, execute the migration script:

```sql
db/admin_migration.sql
```

Then create the first administrator account:

```powershell
.\.venv\Scripts\python.exe create_admin.py
```

Follow the terminal instructions to configure the administrator credentials. Password characters are not displayed while typing.

## Running the Application

First, initialize or check the database:

```powershell
.\.venv\Scripts\python.exe db.py
```

Start the Flask application:

```powershell
.\.venv\Scripts\python.exe app.py
```

Open the application in your browser:

**http://127.0.0.1:500
