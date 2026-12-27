from flask import current_app, Blueprint, g, request, render_template, redirect, flash, abort
from werkzeug.security import generate_password_hash
from mysql.connector import Error
from db import query, execute, transaction
from auth import admin_required

bp = Blueprint('admin', __name__, url_prefix='/admin')

def audit(action, target):
    try:
        execute('INSERT INTO audit_log(actor,action,target) VALUES (%s,%s,%s)',
                (g.user['username'], action, str(target)))
    except Error:
        # The catalog transaction already committed. Do not ask for a retry.
        current_app.logger.exception('Audit write failed for %s', action)
        flash('Change saved, but the audit entry could not be recorded.', 'warning')

@bp.get('/')
@admin_required
def dashboard():
    counts = query("SELECT COUNT(*) AS users, COALESCE(SUM(role='admin' AND is_active=1),0) AS admins FROM users")[0]
    counts.update(query('SELECT COUNT(*) AS titles FROM title')[0])
    return render_template('admin/dashboard.html', counts=counts)

@bp.get('/users')
@admin_required
def users():
    return render_template('admin/users.html', users=query('SELECT user_id,username,email,role,is_active FROM users ORDER BY user_id'))

@bp.route('/users/new', methods=['GET','POST'])
@admin_required
def new_user():
    if request.method == 'POST':
        username = request.form.get('username','').strip()
        email = request.form.get('email','').strip()
        password = request.form.get('password','')
        role = request.form.get('role','user')
        if not (1 <= len(username) <= 50 and 3 <= len(email) <= 255 and '@' in email and 8 <= len(password) <= 128 and role in ('admin','user')):
            flash('Invalid fields; password must be 8–128 characters.', 'danger')
        else:
            try:
                with transaction() as conn:
                    cur = conn.cursor()
                    cur.execute('INSERT INTO users(username,email,password_hash,role) VALUES (%s,%s,%s,%s)', (username,email,generate_password_hash(password),role))
                    cur.execute('INSERT INTO audit_log(actor,action,target) VALUES (%s,%s,%s)', (g.user['username'],'user.create',username))
                    cur.close()
                return redirect('/admin/users')
            except Error:
                flash('Could not create user (check duplicate username/email).','danger')
    return render_template('admin/user_form.html')

@bp.post('/users/<int:id>/<action>')
@admin_required
def change_user(id, action):
    if id == g.user['user_id']:
        abort(400, 'You cannot modify or delete your own account.')
    if action not in ('role','toggle','delete'):
        abort(404)
    with transaction() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute('SELECT user_id,username,role,is_active FROM users ORDER BY user_id FOR UPDATE')
        rows = cur.fetchall()
        target = next((u for u in rows if u['user_id']==id), None)
        actor = next((u for u in rows if u['user_id']==g.user['user_id']), None)
        if not actor or actor['role']!='admin' or not actor['is_active']:
            abort(403)
        if not target:
            abort(404)
        if action == 'role':
            role = request.form.get('role')
            if role not in ('admin','user'): abort(400)
            cur.execute('UPDATE users SET role=%s WHERE user_id=%s',(role,id))
        elif action == 'toggle':
            cur.execute('UPDATE users SET is_active=NOT is_active WHERE user_id=%s',(id,))
        else:
            cur.execute('DELETE FROM users WHERE user_id=%s',(id,))
        cur.execute('INSERT INTO audit_log(actor,action,target) VALUES (%s,%s,%s)', (g.user['username'],'user.'+action,target['username']))
        cur.close()
    flash('User updated.', 'success')
    return redirect('/admin/users')

@bp.get('/logs')
@admin_required
def logs():
    return render_template('admin/logs.html', logs=query('SELECT * FROM audit_log ORDER BY log_id DESC LIMIT 200'))
