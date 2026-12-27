import os
from flask import Flask, render_template, request, redirect, flash, abort
from dotenv import load_dotenv
from mysql.connector import Error
import queries
from auth import init_auth, admin_required
from admin import bp as admin_bp, audit
from validators import validate_title, parse_list

load_dotenv()
app = Flask(__name__)
app.secret_key = os.getenv('SECRET_KEY') or os.urandom(32)
app.config.update(SESSION_COOKIE_HTTPONLY=True, SESSION_COOKIE_SAMESITE='Lax')
init_auth(app)
app.register_blueprint(admin_bp)


def form_data():
    data = request.form.to_dict()
    data['platform'] = 'Netflix'
    for field in ('genres', 'countries', 'cast', 'directors'):
        data[field] = parse_list(data.get(field, ''))
    return data


@app.get('/')
def index():
    args = request.args.to_dict()
    result = queries.get_titles(args, request.args.get('page', 1, type=int))
    return render_template('index.html', **result, options=queries.get_filter_options(), args=args)


@app.get('/title/<int:id>')
def detail(id):
    result = queries.get_title_detail(id)
    if result is None:
        abort(404)
    return render_template('detail.html', **result)


@app.route('/title/new', methods=['GET', 'POST'])
@app.route('/title/<int:id>/edit', methods=['GET', 'POST'])
@admin_required
def title_form(id=None):
    title = queries.get_title_for_edit(id) if id is not None else None
    if id is not None and title is None:
        abort(404)
    errors = {}
    if request.method == 'POST':
        errors = validate_title(request.form)
        if not errors:
            try:
                data = form_data()
                saved_id = queries.create_title(data) if id is None else queries.update_title(id, data)
                audit('title.create' if id is None else 'title.update', saved_id)
                flash('Title saved successfully.', 'success')
                return redirect(f'/title/{saved_id}')
            except (ValueError, TypeError) as exc:
                flash(str(exc), 'danger')
            except Error:
                app.logger.exception('Title save failed')
                flash('Database operation failed.', 'danger')
    return render_template('form.html', title=title, options=queries.get_filter_options(), errors=errors)


@app.post('/title/<int:id>/delete')
@admin_required
def delete(id):
    try:
        if queries.delete_title(id):
            audit('title.delete', id)
            flash('Title deleted.', 'success')
        else:
            flash('Title not found.', 'danger')
    except Error:
        app.logger.exception('Delete failed')
        flash('Database operation failed.', 'danger')
    return redirect('/')


@app.post('/title/<int:id>/season')
@admin_required
def season(id):
    try:
        number = queries.add_season(id, request.form.get('season_number', ''))
        audit('season.create', f'{id}:{number}')
        flash('Season added.', 'success')
        return redirect(f'/title/{id}#season-{number}')
    except (ValueError, TypeError) as exc:
        flash(str(exc), 'danger')
    except Error:
        app.logger.exception('Season insert failed')
        flash('Database operation failed.', 'danger')
    return redirect(f'/title/{id}')


@app.post('/season/<int:id>/episode')
@admin_required
def episode(id):
    rows = queries.query('SELECT title_id, season_number FROM season WHERE season_id = %s', (id,))
    if not rows:
        abort(404)
    title_id, number = rows[0]['title_id'], rows[0]['season_number']
    try:
        title_id, number = queries.add_episode(id, request.form.get('episode_number', ''), request.form.get('name'), request.form.get('duration_min'))
        audit('episode.create', id)
        flash('Episode added.', 'success')
    except (ValueError, TypeError) as exc:
        flash(str(exc), 'danger')
    except Error:
        app.logger.exception('Episode insert failed')
        flash('Database operation failed.', 'danger')
    return redirect(f'/title/{title_id}#season-{number}')


@app.get('/stats')
def stats():
    return render_template('stats.html', **queries.get_statistics())


if __name__ == '__main__':
    app.run()
