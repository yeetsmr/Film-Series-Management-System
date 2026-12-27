import secrets
import hmac
from functools import wraps
from flask import Blueprint, abort, g, session, request, redirect, url_for, render_template, flash
from werkzeug.security import check_password_hash
from db import query

bp = Blueprint('auth', __name__)

def csrf_token():
    if '_csrf' not in session:
        session['_csrf'] = secrets.token_hex(32)
    return session['_csrf']

def init_auth(app):
    app.register_blueprint(bp)
    app.jinja_env.globals['csrf_token'] = csrf_token
    @app.before_request
    def load_user():
        g.user = None
        if session.get('user_id'):
            rows = query('SELECT user_id, username, role, is_active FROM users WHERE user_id=%s', (session['user_id'],))
            if rows and rows[0]['is_active']:
                g.user = rows[0]
            else:
                session.clear()
        if request.method == 'POST':
            token = session.get('_csrf', '')
            submitted = request.form.get('_csrf', '')
            if not token or not submitted.isascii() or not hmac.compare_digest(token, submitted):
                abort(400, 'Invalid CSRF token. Reload the page.')
        if request.endpoint not in ('auth.login', 'static', None) and not g.user:
            return redirect(url_for('auth.login'))

def admin_required(fn):
    @wraps(fn)
    def wrapped(*args, **kwargs):
        if not g.user or g.user['role'] != 'admin':
            abort(403)
        return fn(*args, **kwargs)
    return wrapped

@bp.route('/login', methods=['GET', 'POST'])
def login():
    if request.method == 'POST':
        rows = query('SELECT * FROM users WHERE username=%s', (request.form.get('username','').strip(),))
        if rows and rows[0]['is_active'] and check_password_hash(rows[0]['password_hash'], request.form.get('password','')):
            session.clear()
            session['user_id'] = rows[0]['user_id']
            return redirect('/')
        flash('Invalid credentials or inactive account.', 'danger')
    return render_template('login.html')

@bp.post('/logout')
def logout():
    session.clear()
    return redirect(url_for('auth.login'))
