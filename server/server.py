import hashlib
import os
import re
import secrets
import time
from datetime import date
from functools import wraps
from pathlib import Path
from urllib.parse import urlsplit

import psycopg
from psycopg.rows import dict_row

from flask import Flask, abort, g, request
from flask_limiter import Limiter
from flask_limiter.util import get_remote_address
from werkzeug.exceptions import HTTPException
from werkzeug.security import check_password_hash, generate_password_hash

HERE = Path(__file__).resolve().parent
DEPARTMENTS = ('SWE', 'CSE', 'EEE', 'ME', 'CEE', 'CEP', 'IPE')
SEMESTERS = tuple(f'Year {year}, semester {term}' for year in range(1, 5) for term in (1, 2))
KINDS = ('class', 'weekly', 'assignment', 'exam', 'resource')
DEFAULT_ORIGINS = 'http://localhost:7350,http://127.0.0.1:7350'


def db():
    if 'db' not in g:
        connection = psycopg.connect(g.database, row_factory=dict_row, autocommit=True)
        try:
            connection.execute('SET search_path TO class_manager, pg_catalog')
        except Exception:
            connection.close()
            raise
        g.db = connection
    return g.db


def rows(sql, *values):
    return [dict(row) for row in db().execute(sql, values)]


def body():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        abort(400, 'Send a JSON object.')
    return data


def field(data, key, label, size=120):
    value = data.get(key)
    if not isinstance(value, str) or not 1 <= len(value.strip()) <= size:
        abort(400, f'Enter a valid {label}.')
    return value.strip()


def department_session(data):
    department = data.get('department')
    session = data.get('session')
    if department not in DEPARTMENTS:
        abort(400, 'Choose a department.')
    match = re.fullmatch(r'([0-9]{4})-([0-9]{2})', session) if isinstance(session, str) else None
    if not match or (int(match[1]) + 1) % 100 != int(match[2]):
        abort(400, 'Use consecutive years in the format 2022-23.')
    return department, session


def password_field(data, key='password', minimum=1):
    password = data.get(key)
    if not isinstance(password, str) or len(password) > 128 or not password.strip():
        abort(400, 'Enter a password of up to 128 characters.')
    if len(password) < minimum:
        abort(400, f'Use at least {minimum} characters for your password.')
    return password


def running_semester(data):
    semester = data.get('semester')
    if semester not in SEMESTERS:
        abort(400, 'Choose a current semester.')
    return semester


def token_hash(token):
    return hashlib.sha256(token.encode()).hexdigest()


def new_login(role, registration=None, cohort_id=None):
    token = secrets.token_urlsafe(32)
    now = int(time.time())
    with db().transaction():
        db().execute('DELETE FROM logins WHERE expires <= %s', (now,))
        db().execute(
            '''INSERT INTO logins (token_hash, role, registration, cr_cohort_id, expires)
               VALUES (%s, %s, %s, %s, %s)''',
            (token_hash(token), role, registration, cohort_id, now + 12 * 60 * 60),
        )
    return {'token': token, 'role': role}


def require(role=None):
    def decorate(view):
        @wraps(view)
        def signed_in(*args, **kwargs):
            scheme, _, token = request.headers.get('Authorization', '').partition(' ')
            if scheme != 'Bearer' or len(token) != 43:
                abort(401, 'Please log in.')
            login = db().execute(
                'SELECT * FROM logins WHERE token_hash = %s AND expires > %s',
                (token_hash(token), int(time.time())),
            ).fetchone()
            if login is None:
                abort(401, 'Please log in again.')
            if role is not None and login['role'] != role:
                abort(403, 'This action is for the other account type.')
            g.login = login
            return view(*args, **kwargs)
        return signed_in
    return decorate


def my_cohort():
    return db().execute(
        'SELECT id, department, session, semester FROM cohorts WHERE id = %s',
        (g.login['cr_cohort_id'],),
    ).fetchone()


def course_or_404(course_id):
    course = db().execute(
        'SELECT * FROM courses WHERE id = %s AND cohort_id = %s',
        (course_id, g.login['cr_cohort_id']),
    ).fetchone()
    if course is None:
        abort(404, 'Course not found.')
    return course


def update_values(data):
    kind = data.get('kind')
    if kind not in KINDS:
        abort(400, 'Choose an update type.')
    title = field(data, 'title', 'title')
    if kind == 'resource':
        category = data.get('category')
        if category not in ('teacher', 'notes'):
            abort(400, 'Choose a resource section.')
        url = field(data, 'url', 'web address', 1500)
        try:
            parts = urlsplit(url)
            valid = parts.scheme in ('http', 'https') and parts.hostname and not any(c.isspace() for c in url)
        except ValueError:
            valid = False
        if not valid:
            abort(400, 'Enter an HTTP or HTTPS address.')
        return kind, title, None, None, None, None, category, url

    room = field(data, 'room', 'room or venue')
    clock = field(data, 'time', 'time', 5)
    if not re.fullmatch(r'(?:[01][0-9]|2[0-3]):[0-5][0-9]', clock):
        abort(400, 'Use 24-hour time, for example 14:30.')
    if kind == 'weekly':
        weekday = data.get('weekday')
        if type(weekday) is not int or not 0 <= weekday <= 6:
            abort(400, 'Choose a day of the week.')
        return kind, title, None, clock, room, weekday, None, None
    day = field(data, 'date', 'date', 10)
    try:
        if date.fromisoformat(day).isoformat() != day:
            raise ValueError
    except ValueError:
        abort(400, 'Use a valid date in YYYY-MM-DD format.')
    return kind, title, day, clock, room, None, None, None


def create_app(database=None):
    app = Flask(__name__)
    app.config['MAX_CONTENT_LENGTH'] = 12 * 1024
    app.config['RATELIMIT_STORAGE_URI'] = 'memory://'
    limiter = Limiter(get_remote_address, app=app)
    database = database or os.environ.get('CLASS_MANAGER_DATABASE_URL')
    local_config = HERE / '.database-url'
    if not database and local_config.is_file():
        database = local_config.read_text(encoding='utf-8').strip()
    if not database:
        raise RuntimeError('Set CLASS_MANAGER_DATABASE_URL to the server-only PostgreSQL connection string.')
    missing_user_hash = generate_password_hash(secrets.token_urlsafe(32))
    origins = {origin.strip() for origin in os.environ.get('CLASS_MANAGER_ORIGINS', DEFAULT_ORIGINS).split(',')}

    @app.before_request
    def set_database():
        g.database = database

    @app.teardown_appcontext
    def close_database(_error):
        connection = g.pop('db', None)
        if connection is not None:
            connection.close()

    @app.after_request
    def response_headers(response):
        response.headers['Cache-Control'] = 'no-store'
        origin = request.headers.get('Origin')
        if origin in origins:
            response.headers['Access-Control-Allow-Origin'] = origin
            response.headers['Access-Control-Allow-Headers'] = 'Content-Type, Authorization'
            response.headers['Access-Control-Allow-Methods'] = 'GET, POST, DELETE, OPTIONS'
            response.vary.add('Origin')
        return response

    @app.errorhandler(psycopg.OperationalError)
    def database_unavailable(error):
        app.logger.warning('PostgreSQL temporarily unavailable (%s)', type(error).__name__)
        return {'error': 'The class database is unavailable. Try refreshing.'}, 503

    @app.errorhandler(HTTPException)
    def api_error(error):
        return {'error': error.description}, error.code

    @app.get('/health')
    def health():
        db().execute('SELECT 1 FROM cohorts LIMIT 1')
        return {'ok': True}

    @app.post('/signup')
    @limiter.limit('8/minute')
    def signup():
        data = body()
        name = field(data, 'name', 'name', 80)
        if not all(part.isalpha() for part in name.split(' ')):
            abort(400, 'Use letters and single spaces for your name.')
        registration = field(data, 'registration', 'registration number', 24)
        if not re.fullmatch('[0-9]+', registration):
            abort(400, 'Use digits only for your registration number.')
        department, session = department_session(data)
        password = password_field(data, minimum=8)
        with db().transaction():
            inserted = db().execute(
                'INSERT INTO students VALUES (%s, %s, %s, %s, %s) ON CONFLICT DO NOTHING',
                (registration, name, department, session, generate_password_hash(password)),
            ).rowcount
        if not inserted:
            abort(409, 'That registration number already has an account.')
        return new_login('student', registration), 201

    @app.post('/login/student')
    @limiter.limit('12/minute')
    def student_login():
        data = body()
        registration = field(data, 'registration', 'registration number', 24)
        password = password_field(data)
        account = db().execute('SELECT password_hash FROM students WHERE registration = %s', (registration,)).fetchone()
        if not check_password_hash(account['password_hash'] if account else missing_user_hash, password) or not account:
            abort(401, 'Check your registration number and password.')
        return new_login('student', registration)

    @app.post('/signup/cr')
    @limiter.limit('8/minute')
    def cr_signup():
        data = body()
        department, session = department_session(data)
        semester = running_semester(data)
        password_hash = generate_password_hash(password_field(data, minimum=8))
        with db().transaction():
            db().execute(
                """INSERT INTO cohorts (department, session, semester) VALUES (%s, %s, %s)
                   ON CONFLICT (department, session) DO NOTHING""",
                (department, session, semester),
            )
            cohort = db().execute(
                'SELECT id FROM cohorts WHERE department = %s AND session = %s FOR UPDATE',
                (department, session),
            ).fetchone()
            cohort_id = cohort['id']
            claimed = db().execute(
                'INSERT INTO cr_accounts (cohort_id, password_hash) VALUES (%s, %s) ON CONFLICT DO NOTHING',
                (cohort_id, password_hash),
            ).rowcount
            if not claimed:
                abort(409, 'This department and session already have a CR account.')
            db().execute('UPDATE cohorts SET semester = %s WHERE id = %s', (semester, cohort_id))
            db().execute(
                """INSERT INTO batch_courses (cohort_id, catalog_id)
                   SELECT %s, id FROM catalog WHERE department = %s ORDER BY id
                   ON CONFLICT DO NOTHING""",
                (cohort_id, department),
            )
            return new_login('cr', cohort_id=cohort_id), 201

    @app.post('/login/cr')
    @limiter.limit('12/minute')
    def cr_login():
        data = body()
        department, session = department_session(data)
        password = password_field(data)
        with db().transaction():
            account = db().execute(
                """SELECT a.cohort_id, a.password_hash FROM cr_accounts a
                   JOIN cohorts h ON h.id = a.cohort_id
                   WHERE h.department = %s AND h.session = %s FOR SHARE OF a""",
                (department, session),
            ).fetchone()
            if not check_password_hash(account['password_hash'] if account else missing_user_hash, password) or not account:
                abort(401, 'Check your department, session, and password.')
            return new_login('cr', cohort_id=account['cohort_id'])

    @app.get('/session')
    @require()
    def session_info():
        return {'role': g.login['role']}

    @app.post('/cr/password')
    @require('cr')
    @limiter.limit('8/minute')
    def change_cr_password():
        data = body()
        current = password_field(data, 'current_password')
        proposed = password_field(data, 'new_password', minimum=8)
        if current == proposed:
            abort(400, 'Choose a password different from the current password.')
        cohort_id = g.login['cr_cohort_id']
        with db().transaction():
            account = db().execute(
                'SELECT password_hash FROM cr_accounts WHERE cohort_id = %s FOR UPDATE', (cohort_id,),
            ).fetchone()
            if not check_password_hash(account['password_hash'], current):
                abort(400, 'Check your current password.')
            db().execute(
                'UPDATE cr_accounts SET password_hash = %s WHERE cohort_id = %s',
                (generate_password_hash(proposed), cohort_id),
            )
            db().execute(
                'DELETE FROM logins WHERE cr_cohort_id = %s AND token_hash <> %s',
                (cohort_id, g.login['token_hash']),
            )
        return {'ok': True}

    @app.post('/logout')
    @require()
    def logout():
        with db().transaction():
            db().execute('DELETE FROM logins WHERE token_hash = %s', (g.login['token_hash'],))
        return {'ok': True}

    @app.get('/student/home')
    @require('student')
    def student_home():
        registration = g.login['registration']
        profile = dict(db().execute(
            'SELECT registration, name, department, session FROM students WHERE registration = %s',
            (registration,),
        ).fetchone())
        cohort = db().execute('SELECT id, semester FROM cohorts WHERE department = %s AND session = %s',
                              (profile['department'], profile['session'])).fetchone()
        if profile['department'] != 'SWE':
            return {'profile': profile, 'semester': cohort['semester'] if cohort else None,
                    'curriculum': [], 'updates': [], 'coming_soon': True}
        curriculum = rows(
            """SELECT b.id, k.semester, k.code, k.name, k.credits, e.status
               FROM catalog k LEFT JOIN batch_courses b ON b.catalog_id = k.id AND b.cohort_id = %s
               LEFT JOIN enrollments e ON e.course_id = b.id AND e.registration = %s
               WHERE k.department = %s ORDER BY k.id""",
            cohort['id'] if cohort else None, registration, profile['department'],
        )
        if cohort is None:
            return {'profile': profile, 'semester': None, 'curriculum': curriculum, 'updates': []}
        updates = rows(
            '''SELECT u.*, c.code, c.name AS course_name, c.semester
               FROM updates u JOIN courses c ON c.id = u.course_id
               JOIN cohorts h ON h.id = c.cohort_id
               LEFT JOIN enrollments e ON e.course_id = c.id AND e.registration = %s
               WHERE c.cohort_id = %s AND (e.status = 'approved'
                 OR (u.kind IN ('class', 'weekly') AND c.semester = h.semester AND EXISTS (
                     SELECT 1 FROM enrollments own JOIN courses active ON active.id = own.course_id
                     WHERE own.registration = %s AND own.status = 'approved'
                       AND active.cohort_id = h.id AND active.semester = h.semester
                 )))
               ORDER BY COALESCE(u.date, ''), u.time, u.id''',
            registration, cohort['id'], registration,
        )
        return {'profile': profile, 'semester': cohort['semester'], 'curriculum': curriculum, 'updates': updates}

    @app.post('/student/courses/<int:course_id>/request')
    @require('student')
    def request_enrollment(course_id):
        code = field(body(), 'code', 'enrollment code', 32).upper()
        with db().transaction():
            added = db().execute(
                '''INSERT INTO enrollments (registration, course_id, status)
                   SELECT s.registration, c.id, 'pending' FROM students s
                   JOIN cohorts h ON h.department = s.department AND h.session = s.session
                   JOIN courses c ON c.cohort_id = h.id AND c.semester = h.semester
                   WHERE s.registration = %s AND c.id = %s AND c.enrollment_code = %s
                   ON CONFLICT DO NOTHING''',
                (g.login['registration'], course_id, code),
            ).rowcount
        if not added:
            existing = db().execute(
                'SELECT status FROM enrollments WHERE registration = %s AND course_id = %s',
                (g.login['registration'], course_id),
            ).fetchone()
            if existing:
                abort(409, 'You already requested or joined this course.')
            abort(400, 'Check the code and make sure the course is in your current semester.')
        return {'ok': True}, 201

    @app.get('/cr/home')
    @require('cr')
    def cr_home():
        cohort = my_cohort()
        courses = rows(
            'SELECT * FROM courses WHERE cohort_id = %s ORDER BY id', cohort['id'],
        )
        return {'cohort': cohort, 'courses': courses, 'coming_soon': cohort['department'] != 'SWE'}

    @app.post('/cr/semester')
    @require('cr')
    def change_semester():
        semester = running_semester(body())
        db().execute('UPDATE cohorts SET semester = %s WHERE id = %s',
                     (semester, g.login['cr_cohort_id']))
        return {'ok': True}

    @app.get('/cr/courses/<int:course_id>')
    @require('cr')
    def course_detail(course_id):
        course = course_or_404(course_id)
        members = rows(
            '''SELECT s.registration, s.name, e.status FROM enrollments e
               JOIN students s ON s.registration = e.registration
               WHERE e.course_id = %s ORDER BY e.status DESC, s.name''',
            course_id,
        )
        updates = rows('SELECT * FROM updates WHERE course_id = %s ORDER BY id DESC', course_id)
        return {'course': dict(course), 'members': members, 'updates': updates}

    @app.post('/cr/courses/<int:course_id>/code')
    @require('cr')
    def rotate_code(course_id):
        course_or_404(course_id)
        code = secrets.token_hex(5).upper()
        with db().transaction():
            db().execute('UPDATE batch_courses SET enrollment_code = %s WHERE id = %s', (code, course_id))
        return {'code': code}

    @app.post('/cr/courses/<int:course_id>/members/<registration>')
    @require('cr')
    def decide(course_id, registration):
        course_or_404(course_id)
        action = body().get('action')
        with db().transaction():
            if action == 'approve':
                changed = db().execute(
                    '''UPDATE enrollments SET status = 'approved'
                       WHERE course_id = %s AND registration = %s AND status = 'pending' ''',
                    (course_id, registration),
                ).rowcount
            elif action == 'decline':
                changed = db().execute(
                    "DELETE FROM enrollments WHERE course_id = %s AND registration = %s AND status = 'pending'",
                    (course_id, registration),
                ).rowcount
            else:
                abort(400, 'Choose approve or decline.')
        if not changed:
            abort(404, 'That pending request is gone.')
        return {'ok': True}

    @app.post('/cr/courses/<int:course_id>/updates')
    @require('cr')
    def publish_update(course_id):
        course_or_404(course_id)
        values = update_values(body())
        with db().transaction():
            db().execute(
                '''INSERT INTO updates (course_id, kind, title, date, time, room, weekday, category, url)
                   VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s)''',
                (course_id, *values),
            )
        return {'ok': True}, 201

    @app.post('/cr/courses/<int:course_id>/updates/<int:update_id>')
    @require('cr')
    def edit_update(course_id, update_id):
        course_or_404(course_id)
        values = update_values(body())
        with db().transaction():
            changed = db().execute(
                '''UPDATE updates SET kind = %s, title = %s, date = %s, time = %s,
                     room = %s, weekday = %s, category = %s, url = %s WHERE course_id = %s AND id = %s''',
                (*values, course_id, update_id),
            ).rowcount
        if not changed:
            abort(404, 'Update not found.')
        return {'ok': True}

    @app.delete('/cr/courses/<int:course_id>/updates/<int:update_id>')
    @require('cr')
    def delete_update(course_id, update_id):
        course_or_404(course_id)
        with db().transaction():
            deleted = db().execute('DELETE FROM updates WHERE course_id = %s AND id = %s',
                                   (course_id, update_id)).rowcount
        if not deleted:
            abort(404, 'Update not found.')
        return {'ok': True}

    return app


if __name__ == '__main__':
    from waitress import serve

    serve(create_app(), host=os.environ.get('CLASS_MANAGER_HOST', '127.0.0.1'),
          port=int(os.environ.get('CLASS_MANAGER_PORT') or os.environ.get('PORT', '8080')))
