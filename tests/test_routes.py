"""Flask route checks with in-memory test data. No live database required."""
import unittest
from secrets import token_urlsafe
from unittest.mock import patch

from werkzeug.security import generate_password_hash

from app import app


class RouteTests(unittest.TestCase):
    def setUp(self):
        app.config['TESTING'] = True
        self.client = app.test_client()
        self.user = dict(user_id=1, username="demo", role="user", is_active=True)
        self.mock("auth.query", [self.user])
        self.mock("queries.get_filter_options", dict(genres=[], countries=[], ratings=[], years=[]))

    def mock(self, name, result):
        p = patch(name, return_value=result)
        self.addCleanup(p.stop)
        return p.start()

    def sign_in(self, role):
        self.user["role"] = role
        with self.client.session_transaction() as session:
            session["user_id"] = 1
            session["_csrf"] = "test-token"

    def test_login_and_logout(self):
        self.assertEqual(self.client.get("/").location, "/login")
        self.assertEqual(self.client.get("/login").status_code, 200)
        password = token_urlsafe()
        self.user["password_hash"] = generate_password_hash(password)
        with self.client.session_transaction() as session:
            token = session["_csrf"]
        data = dict(username="demo", password=password, _csrf=token)
        self.assertEqual(self.client.post("/login", data=data).location, "/")
        self.assertEqual(self.client.post("/logout", data=data).status_code, 400)
        self.sign_in("user")
        self.assertEqual(self.client.post("/logout", data={"_csrf":"test-token"}).location, "/login")

    def test_user_permissions(self):
        self.sign_in("user")
        for path in ("/admin/", "/admin/users", "/title/new", "/title/1/edit"):
            self.assertEqual(self.client.get(path).status_code, 403)
        for path in ("/title/1/delete", "/title/1/season", "/season/2/episode", "/admin/users/2/role"):
            self.assertEqual(self.client.post(path, data={"_csrf":"test-token"}).status_code, 403)
        self.user["is_active"] = False
        self.assertEqual(self.client.get("/").location, "/login")

    def test_catalog(self):
        self.mock("queries.get_titles", dict(titles=[], page=1, total_pages=1, total_count=0))
        self.mock("queries.get_statistics", dict(by_type=[], by_genre=[], by_country=[], by_year=[]))
        self.mock("queries.get_title_detail", dict(
            title=dict(title_id=1, name="Demo", type="TV Show", release_year=2020),
            genres=[], countries=[], cast=[], directors=[],
            seasons=[dict(season_id=2, season_number=1, episodes=[])]))
        for role in ("user", "admin"):
            self.sign_in(role)
            self.assertEqual(self.client.get("/stats").status_code, 200)
            self.assertEqual(b"Add title" in self.client.get("/").data, role=="admin")
            self.assertEqual(b"Add episode" in self.client.get("/title/1").data, role=="admin")

    def test_admin_views(self):
        self.sign_in("admin")
        q = self.mock("admin.query", [dict(users=1, admins=1, titles=0)])
        self.assertEqual(self.client.get("/admin/").status_code, 200)
        q.return_value = [self.user]
        for path in ("/admin/users", "/admin/users/new", "/admin/logs", "/title/new"):
            self.assertEqual(self.client.get(path).status_code, 200)
        self.assertEqual(self.client.post("/admin/users/1/delete", data={"_csrf":"test-token"}).status_code, 400)

    def test_save(self):
        self.sign_in("admin")
        create = self.mock("queries.create_title", 42)
        audit = self.mock("app.audit", None)
        data = dict(type="Movie", name="Demo", duration_min="90", release_year="2020", rating="PG")
        self.assertEqual(self.client.post("/title/new", data=data).status_code, 400)
        create.assert_not_called()
        data["_csrf"] = "test-token"
        self.assertEqual(self.client.post("/title/new", data=data).location, "/title/42")
        audit.assert_called_once_with("title.create", 42)
