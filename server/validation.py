import re
from datetime import date
from urllib.parse import urlsplit

from flask import abort

DEPARTMENTS = ('SWE', 'CSE', 'EEE', 'ME', 'CEE', 'CEP', 'IPE')
SEMESTERS = tuple(f'Year {year}, semester {term}' for year in range(1, 5) for term in (1, 2))
KINDS = ('class', 'weekly', 'assignment', 'exam', 'resource')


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
