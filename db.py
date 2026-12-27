import os
import mysql.connector
from dotenv import load_dotenv
from contextlib import contextmanager

load_dotenv()


# MySQL database connection
def get_connection():
    return mysql.connector.connect(
        host=os.getenv("DB_HOST", "localhost"),
        port=int(os.getenv("DB_PORT", "3306")),
        user=os.getenv("DB_USER", "root"),
        password=os.getenv("DB_PASSWORD"),
        database=os.getenv("DB_NAME", "film_series"),
        charset="utf8mb4",
        autocommit=False
    )


def query(sql, params=None):
    conn = get_connection()

    try:
        cursor = conn.cursor(dictionary=True)

        try:
            cursor.execute(sql, params or ())
            return cursor.fetchall()
        finally:
            cursor.close()

    finally:
        conn.close()


def execute(sql, params=None):
    conn = get_connection()

    try:
        cursor = conn.cursor()

        try:
            cursor.execute(sql, params or ())

            result = {
                "lastrowid": cursor.lastrowid,
                "rowcount": cursor.rowcount
            }

            conn.commit()

            return result

        except Exception:
            conn.rollback()
            raise

        finally:
            cursor.close()

    finally:
        conn.close()


@contextmanager
def transaction():
    conn = get_connection()

    try:
        conn.start_transaction()
        yield conn
        conn.commit()

    except Exception:
        conn.rollback()
        raise

    finally:
        conn.close()


if __name__ == "__main__":
    try:
        result = query("SELECT DATABASE() AS db_name, VERSION() AS version")

        print("Database connection successful!")
        print(result)

    except mysql.connector.Error as error:
        print("Database connection failed!")
        print(error)