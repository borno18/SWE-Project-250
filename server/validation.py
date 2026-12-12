import re
from datetime import date
from typing import NamedTuple
from urllib.parse import urlsplit

from flask import abort

DEPARTMENTS = ('SWE', 'CSE', 'EEE', 'ME', 'CEE', 'CEP', 'IPE')
SEMESTERS = tuple(f'Year {year}, semester {term}' for year in range(1, 5) for term in (1, 2))
KINDS = ('class', 'weekly', 'assignment', 'exam', 'notice', 'resource')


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


def chosen_recovery_code(data, key, password):
    code = data.get(key)
    if key not in data:
        return None
    if (not isinstance(code, str)
            or not re.fullmatch(r'[A-Za-z0-9]{12,32}', code)
            or not re.search(r'[A-Za-z]', code)
            or not re.search(r'[0-9]', code)):
        abort(400, 'Use 12 to 32 letters and numbers, with at least one of each and no spaces.')
    if code.casefold() == password.casefold():
        abort(400, 'Use a recovery code different from your password.')
    return code


def birth_date(data):
    value = field(data, 'birth_date', 'date of birth', 10)
    try:
        birthday = date.fromisoformat(value)
        if birthday.isoformat() != value or birthday >= date.today():
            raise ValueError
    except ValueError:
        abort(400, 'Enter a valid past date of birth in YYYY-MM-DD format.')
    return value


def clock_field(data, key, label):
    clock = field(data, key, label, 5)
    if not re.fullmatch(r'(?:[01][0-9]|2[0-3]):[0-5][0-9]', clock):
        abort(400, 'Use 24-hour time, for example 14:30.')
    return clock


def weekday_field(data):
    weekday = data.get('weekday')
    if type(weekday) is not int or not 0 <= weekday <= 6:
        abort(400, 'Choose a day of the week.')
    return weekday


class RoutineSlot(NamedTuple):
    weekday: int
    start: str
    end: str
    course_id: int
    room: str
    instructor: str
    title: str


def routine_slots(data, courses):
    items = data.get('slots')
    if not isinstance(items, list) or len(items) > 60:
        abort(400, 'Send up to 60 weekly classes.')
    slots = []
    for item in items:
        if not isinstance(item, dict):
            abort(400, 'Each weekly class must be a JSON object.')
        course_id = item.get('course_id')
        if type(course_id) is not int or course_id not in courses:
            abort(400, 'Choose a course from the current semester.')
        weekday = weekday_field(item)
        start = clock_field(item, 'time', 'start time')
        end = clock_field(item, 'end_time', 'end time')
        if end <= start:
            abort(400, 'End time must be after start time.')
        room = field(item, 'room', 'room', 120)
        teacher = item.get('instructor', '')
        if not isinstance(teacher, str) or len(teacher.strip()) > 40:
            abort(400, 'Enter up to 40 characters for the instructor.')
        title = field(item, 'title', 'title') if 'title' in item else 'Weekly class'
        slots.append(RoutineSlot(weekday, start, end, course_id, room, teacher.strip(), title))

    # RoutineSlot sorts by weekday first, then start time.
    slots.sort()
    for previous, current in zip(slots, slots[1:]):
        if current.weekday == previous.weekday and current.start < previous.end:
            first = courses[previous.course_id]
            second = courses[current.course_id]
            abort(400, f'{first} and {second} overlap at {current.start}.')
    return slots


def update_values(data):
    kind = data.get('kind')
    if kind not in KINDS:
        abort(400, 'Choose an update type.')
    update = {
        'kind': kind,
        'title': field(data, 'title', 'title'),
        'date': None,
        'time': None,
        'room': None,
        'weekday': None,
        'category': None,
        'url': None,
    }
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
        update['category'] = category
        update['url'] = url
        return update

    if kind != 'notice':
        update['room'] = field(data, 'room', 'room or venue')
    update['time'] = clock_field(data, 'time', 'time')
    if kind == 'weekly':
        update['weekday'] = weekday_field(data)
        return update

    day = field(data, 'date', 'date', 10)
    try:
        if date.fromisoformat(day).isoformat() != day:
            raise ValueError
    except ValueError:
        abort(400, 'Use a valid date in YYYY-MM-DD format.')
    update['date'] = day
    return update
