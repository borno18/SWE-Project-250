import os
import secrets
import unittest

import psycopg

from server import create_app


TEST_URL = os.environ.get('CLASS_MANAGER_TEST_DATABASE_URL')


@unittest.skipUnless(TEST_URL, 'Set CLASS_MANAGER_TEST_DATABASE_URL to an isolated test database.')
class ClassManagerTest(unittest.TestCase):
    def setUp(self):
        self.client = create_app(TEST_URL).test_client()
        year = 2100 + secrets.randbelow(7800)
        self.session = f'{year}-{(year + 1) % 100:02}'
        self.other_session = f'{year + 1}-{(year + 2) % 100:02}'
        self.cr_password = 'class-manager-test-admin'

    def call(self, method, path, *, data=None, token=None, status=200):
        headers = {'Authorization': f'Bearer {token}'} if token else {}
        response = self.client.open(path, method=method, json=data, headers=headers)
        self.assertEqual(status, response.status_code, response.json)
        return response.json

    def register(self, department='SWE', session=None):
        registration = f'{secrets.randbelow(10**18):018}'
        data = {'name': 'Alex Student', 'registration': registration, 'password': 'student-test-only',
                'department': department, 'session': session or self.session}
        return registration, self.call('POST', '/signup', data=data, status=201)['token']

    def cr_signup(self, department='SWE', session=None, semester='Year 2, semester 2'):
        data = {'department': department, 'session': session or self.session,
                'semester': semester, 'password': self.cr_password}
        return self.call('POST', '/signup/cr', data=data, status=201)['token'], data

    def home(self, token):
        return self.call('GET', '/student/home', token=token)

    def test_signup_validates_inputs_and_restores_a_student_session(self):
        fields = {'name': 'Alex Student', 'registration': str(secrets.randbelow(10**18)),
                  'password': 'student-test-only', 'department': 'SWE', 'session': self.session}
        for bad in ({'name': 'Alex-123'}, {'registration': 'ABC'}, {'session': '2022/23'},
                    {'session': '2022-25'}, {'session': ' 2022-23'},
                    {'password': 'short'}):
            self.call('POST', '/signup', data={**fields, **bad}, status=400)
        token = self.call('POST', '/signup', data=fields, status=201)['token']
        self.call('POST', '/signup', data=fields, status=409)
        self.assertEqual(self.call('GET', '/session', token=token)['role'], 'student')
        self.assertEqual(self.home(token)['profile']['session'], self.session)
        self.assertEqual(len(self.home(token)['curriculum']), 73)
        with psycopg.connect(TEST_URL) as db:
            stored = db.execute('SELECT password_hash FROM class_manager.students WHERE registration = %s',
                                (fields['registration'],)).fetchone()[0]
            self.assertTrue(stored.startswith('scrypt:'))
        self.call('POST', '/logout', token=token)
        self.call('GET', '/session', token=token, status=401)

    def test_cr_identity_and_course_writes_are_scoped(self):
        first, data = self.cr_signup()
        second, _ = self.cr_signup(session=self.other_session, semester='Year 3, semester 1')
        self.call('POST', '/signup/cr', data=data, status=409)
        self.call('POST', '/signup/cr', data={**data, 'session': '2022/23'}, status=400)
        self.call('POST', '/signup/cr', data={**data, 'semester': '2-2'}, status=400)
        self.assertEqual(self.call('GET', '/cr/home', token=second)['cohort']['session'], self.other_session)

        registration, student = self.register()
        _, outsider = self.register(session=self.other_session)
        courses = self.call('GET', '/cr/home', token=first)['courses']
        id_ = next(course['id'] for course in courses if course['code'] == 'SWE0613-2227')
        course_path = f'/cr/courses/{id_}'
        member_path = f'{course_path}/members/{registration}'
        request_path = f'/student/courses/{id_}/request'
        update_path = f'{course_path}/updates'
        resource = {'kind': 'resource', 'title': 'Lecture notes', 'category': 'teacher',
                    'url': 'https://example.com/notes'}
        self.call('GET', course_path, token=second, status=404)
        self.call('POST', f'{course_path}/code', token=second, status=404)
        self.call('POST', update_path, data=resource, token=second, status=404)
        self.call('GET', '/cr/home', token=student, status=403)

        code = self.call('POST', f'{course_path}/code', token=first)['code']
        self.call('POST', request_path, token=outsider, data={'code': code}, status=400)
        self.call('POST', request_path, token=student, data={'code': code}, status=201)
        self.call('POST', member_path, token=second, data={'action': 'approve'}, status=404)
        self.call('POST', member_path, token=first, data={'action': 'decline'})
        self.call('POST', request_path, token=student, data={'code': code}, status=201)
        self.call('POST', member_path, token=first, data={'action': 'approve'})
        self.call('POST', update_path, token=first, data=resource, status=201)
        for kind in ('class', 'exam', 'assignment'):
            self.call('POST', update_path, token=first,
                      data={'kind': kind, 'title': 'Upcoming', 'date': '2027-03-01',
                            'time': '13:00', 'room': 'Room 830'}, status=201)

        self.assertEqual({row['kind'] for row in self.home(student)['updates']},
                         {'class', 'exam', 'assignment', 'resource'})
        self.assertEqual(self.home(outsider)['updates'], [])
        row = next(item for item in self.home(student)['updates'] if item['kind'] == 'resource')
        edit_path = f"{update_path}/{row['id']}"
        self.call('POST', edit_path, token=second, data=resource, status=404)
        self.call('DELETE', edit_path, token=second, status=404)
        self.call('POST', edit_path, token=first, data={**resource, 'title': 'Revised notes'})
        self.assertIn('Revised notes', {item['title'] for item in self.home(student)['updates']})
        self.call('DELETE', edit_path, token=first)
        self.call('POST', '/cr/semester', token=first, data={'semester': 'Year 2, semester 1'})
        self.assertEqual(self.home(student)['semester'], 'Year 2, semester 1')
        self.assertEqual(self.home(outsider)['semester'], 'Year 3, semester 1')

    def test_cr_can_change_password_and_revoke_other_sign_ins(self):
        token, data = self.cr_signup()
        other = self.call('POST', '/login/cr', data=data)['token']
        password = 'updated-cr-password'
        self.call('POST', '/cr/password', token=token,
                  data={'current_password': 'wrong', 'new_password': password}, status=400)
        self.call('POST', '/cr/password', token=token,
                  data={'current_password': data['password'], 'new_password': password})
        self.call('GET', '/session', token=other, status=401)
        self.call('GET', '/session', token=token)
        self.call('POST', '/login/cr', data=data, status=401)
        self.call('POST', '/login/cr', data={**data, 'password': password})

    def test_seeded_swe_semesters_and_other_department_placeholder(self):
        original = {'2022-23': 'Year 4, semester 1', '2023-24': 'Year 3, semester 1',
                    '2024-25': 'Year 2, semester 2', '2025-26': 'Year 1, semester 2'}
        catalogs = []
        for session, semester in original.items():
            _, token = self.register(session=session)
            home = self.home(token)
            self.assertEqual(home['semester'], semester)
            self.assertEqual(len(home['curriculum']), 73)
            self.assertTrue(any(course['semester'] == semester for course in home['curriculum']))
            catalogs.append({(course['semester'], course['code']) for course in home['curriculum']})
        self.assertTrue(all(catalog == catalogs[0] for catalog in catalogs))
        _, token = self.register(department='CSE')
        self.assertTrue(self.home(token)['coming_soon'])
        self.assertEqual(self.home(token)['curriculum'], [])
        cr, _ = self.cr_signup(department='CSE')
        self.assertTrue(self.call('GET', '/cr/home', token=cr)['coming_soon'])


if __name__ == '__main__':
    unittest.main()
