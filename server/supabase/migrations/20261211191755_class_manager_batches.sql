CREATE SCHEMA class_manager;
REVOKE ALL ON SCHEMA class_manager FROM PUBLIC, anon, authenticated;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'class_manager_backend') THEN
        CREATE ROLE class_manager_backend NOLOGIN;
    END IF;
END
$$;

CREATE TABLE class_manager.cohorts (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    department text NOT NULL CHECK (department IN ('SWE', 'CSE', 'EEE', 'ME', 'CEE', 'CEP', 'IPE')),
    session text NOT NULL CHECK (session ~ '^[0-9]{4}-[0-9]{2}$'),
    semester text NOT NULL CHECK (semester ~ '^Year [1-4], semester [12]$'),
    UNIQUE (department, session)
);

CREATE TABLE class_manager.students (
    registration text PRIMARY KEY CHECK (registration ~ '^[0-9]{1,24}$'),
    name text NOT NULL,
    department text NOT NULL CHECK (department IN ('SWE', 'CSE', 'EEE', 'ME', 'CEE', 'CEP', 'IPE')),
    session text NOT NULL CHECK (session ~ '^[0-9]{4}-[0-9]{2}$'),
    password_hash text NOT NULL
);

CREATE TABLE class_manager.cr_accounts (
    cohort_id integer PRIMARY KEY REFERENCES class_manager.cohorts(id),
    password_hash text NOT NULL
);

CREATE TABLE class_manager.logins (
    token_hash text PRIMARY KEY,
    role text NOT NULL,
    registration text REFERENCES class_manager.students(registration),
    cr_cohort_id integer REFERENCES class_manager.cr_accounts(cohort_id),
    expires bigint NOT NULL,
    CHECK ((role = 'student' AND registration IS NOT NULL AND cr_cohort_id IS NULL)
        OR (role = 'cr' AND registration IS NULL AND cr_cohort_id IS NOT NULL))
);
CREATE INDEX logins_expires ON class_manager.logins (expires);
CREATE INDEX logins_registration ON class_manager.logins (registration);
CREATE INDEX logins_cr_cohort ON class_manager.logins (cr_cohort_id);

CREATE TABLE class_manager.catalog (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    department text NOT NULL CHECK (department = 'SWE'),
    semester text NOT NULL CHECK (semester = 'Electives' OR semester ~ '^Year [1-4], semester [12]$'),
    code text NOT NULL,
    name text NOT NULL,
    credits double precision NOT NULL CHECK (credits >= 0 AND credits <= 100),
    UNIQUE (department, semester, code)
);

CREATE TABLE class_manager.batch_courses (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cohort_id integer NOT NULL REFERENCES class_manager.cohorts(id),
    catalog_id integer NOT NULL REFERENCES class_manager.catalog(id),
    enrollment_code text,
    UNIQUE (cohort_id, catalog_id)
);
CREATE INDEX batch_courses_catalog ON class_manager.batch_courses (catalog_id);

CREATE VIEW class_manager.courses WITH (security_invoker = true) AS
SELECT b.id, b.cohort_id, c.semester, c.code, c.name, c.credits, b.enrollment_code
FROM class_manager.batch_courses b JOIN class_manager.catalog c ON c.id = b.catalog_id;

CREATE TABLE class_manager.enrollments (
    registration text NOT NULL REFERENCES class_manager.students(registration),
    course_id integer NOT NULL REFERENCES class_manager.batch_courses(id),
    status text NOT NULL CHECK (status IN ('pending', 'approved')),
    PRIMARY KEY (registration, course_id)
);
CREATE INDEX course_members ON class_manager.enrollments (course_id);

CREATE TABLE class_manager.updates (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    course_id integer NOT NULL REFERENCES class_manager.batch_courses(id),
    kind text NOT NULL CHECK (kind IN ('class', 'weekly', 'assignment', 'exam', 'resource')),
    title text NOT NULL,
    date text,
    time text,
    room text,
    weekday integer,
    category text,
    url text
);
CREATE INDEX course_updates ON class_manager.updates (course_id);

REVOKE ALL ON ALL TABLES IN SCHEMA class_manager FROM PUBLIC, anon, authenticated;
GRANT USAGE ON SCHEMA class_manager TO class_manager_backend;
GRANT SELECT ON ALL TABLES IN SCHEMA class_manager TO class_manager_backend;
GRANT INSERT ON class_manager.students, class_manager.cr_accounts, class_manager.cohorts,
    class_manager.logins, class_manager.batch_courses, class_manager.enrollments,
    class_manager.updates TO class_manager_backend;
GRANT UPDATE (semester) ON class_manager.cohorts TO class_manager_backend;
GRANT UPDATE (password_hash) ON class_manager.cr_accounts TO class_manager_backend;
GRANT UPDATE (enrollment_code) ON class_manager.batch_courses TO class_manager_backend;
GRANT UPDATE (status) ON class_manager.enrollments TO class_manager_backend;
GRANT UPDATE, DELETE ON class_manager.updates TO class_manager_backend;
GRANT DELETE ON class_manager.logins, class_manager.enrollments TO class_manager_backend;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA class_manager TO class_manager_backend;

-- Only the private API role may use these tables. The API checks the cohort for each write.
DO $$
DECLARE
    target text;
BEGIN
    FOREACH target IN ARRAY ARRAY['cohorts', 'students', 'cr_accounts', 'logins',
                                  'catalog', 'batch_courses', 'enrollments', 'updates']
    LOOP
        EXECUTE format('ALTER TABLE class_manager.%I ENABLE ROW LEVEL SECURITY', target);
        EXECUTE format('CREATE POLICY backend_access ON class_manager.%I
                        TO class_manager_backend USING (true) WITH CHECK (true)', target);
    END LOOP;
END
$$;

INSERT INTO class_manager.catalog (department, semester, code, name, credits) VALUES
    ('SWE', 'Year 1, semester 1', 'SWE0613-1121', 'Structured Programming Language', 3.0),
    ('SWE', 'Year 1, semester 1', 'SWE0613-1122', 'Structured Programming Language Lab', 1.5),
    ('SWE', 'Year 1, semester 1', 'SWE0541-1123', 'Discrete Mathematics', 3.0),
    ('SWE', 'Year 1, semester 1', 'EEE0712-1101W', 'Basic Electrical and Electronic Circuits', 3.0),
    ('SWE', 'Year 1, semester 1', 'EEE0712-1102W', 'Basic Electrical and Electronic Circuits Lab', 1.5),
    ('SWE', 'Year 1, semester 1', 'MAT0541-1105W', 'Coordinate Geometry and Calculus', 3.0),
    ('SWE', 'Year 1, semester 1', 'ENG0231-1101W', 'Effective Communication in English', 2.0),
    ('SWE', 'Year 1, semester 1', 'ENG0231-1102W', 'English Language Lab 1', 1.0),
    ('SWE', 'Year 1, semester 2', 'SWE0613-1225', 'Introduction to Software Engineering', 3.0),
    ('SWE', 'Year 1, semester 2', 'SWE0613-1227', 'Data Structure', 3.0),
    ('SWE', 'Year 1, semester 2', 'SWE0613-1228', 'Data Structure Lab', 2.0),
    ('SWE', 'Year 1, semester 2', 'PHY0533-1203W', 'Mechanics, Wave, Heat & Thermodynamics', 3.0),
    ('SWE', 'Year 1, semester 2', 'MAT0541-1207W', 'Linear and Abstract Algebra', 3.0),
    ('SWE', 'Year 1, semester 2', 'STA0542-1201W', 'Basic Statistics', 3.0),
    ('SWE', 'Year 1, semester 2', 'SOC0314-1203W', 'Sociology for Engineers', 3.0),
    ('SWE', 'Year 1, semester 2', 'SWE0610-1250', 'Project Work-I', 2.0),
    ('SWE', 'Year 2, semester 1', 'SWE0613-2122', 'Introduction to Competitive Programming', 2.0),
    ('SWE', 'Year 2, semester 1', 'SWE0613-2123', 'Object Oriented Programming', 3.0),
    ('SWE', 'Year 2, semester 1', 'SWE0613-2124', 'Object Oriented Programming Language Lab', 2.0),
    ('SWE', 'Year 2, semester 1', 'SWE0613-2125', 'Software Requirement Engineering', 2.0),
    ('SWE', 'Year 2, semester 1', 'SWE0613-2126', 'Software Requirement Engineering Lab', 1.5),
    ('SWE', 'Year 2, semester 1', 'CSE0613-2119W', 'Computer Architecture', 3.0),
    ('SWE', 'Year 2, semester 1', 'STA0542-2101W', 'Probability and Probability Function', 3.0),
    ('SWE', 'Year 2, semester 1', 'BUS0411-2101W', 'Cost and Management Accounting', 3.0),
    ('SWE', 'Year 2, semester 1', 'ECO0311-2105W', 'Principles of Economics', 3.0),
    ('SWE', 'Year 2, semester 2', 'SWE0613-2227', 'Theory of Computation', 2.0),
    ('SWE', 'Year 2, semester 2', 'SWE0613-2229', 'Algorithm Design & Analysis', 3.0),
    ('SWE', 'Year 2, semester 2', 'SWE0613-2230', 'Algorithm Design & Analysis Lab', 1.5),
    ('SWE', 'Year 2, semester 2', 'SWE0541-2231', 'Numerical Analysis', 2.0),
    ('SWE', 'Year 2, semester 2', 'SWE0541-2232', 'Numerical Analysis Lab', 1.5),
    ('SWE', 'Year 2, semester 2', 'SWE0613-2233', 'Operating Systems and System Programming', 3.0),
    ('SWE', 'Year 2, semester 2', 'SWE0613-2234', 'Operating Systems and System Programming Lab', 1.5),
    ('SWE', 'Year 2, semester 2', 'SWE0488-2235', 'Ethics and Cyber Law', 2.0),
    ('SWE', 'Year 2, semester 2', 'SWE0688-2237', 'Management Information System', 2.0),
    ('SWE', 'Year 2, semester 2', 'SWE0610-2250', 'Project Work –II', 2.0),
    ('SWE', 'Year 3, semester 1', 'SWE0613-3121', 'Software Architecture and Design Patterns', 3.0),
    ('SWE', 'Year 3, semester 1', 'SWE0613-3122', 'Software Architecture and Design Patterns Lab', 1.5),
    ('SWE', 'Year 3, semester 1', 'SWE0619-3123', 'Artificial Intelligence', 3.0),
    ('SWE', 'Year 3, semester 1', 'SWE0619-3124', 'Artificial Intelligence Lab', 1.5),
    ('SWE', 'Year 3, semester 1', 'SWE0612-3127', 'Database Management System', 3.0),
    ('SWE', 'Year 3, semester 1', 'SWE0612-3128', 'Database Management System Lab', 2.0),
    ('SWE', 'Year 3, semester 1', 'SWE0612-3130', 'Web Technologies', 2.0),
    ('SWE', 'Year 3, semester 1', 'CSE0612-3113W', 'Computer Networking', 3.0),
    ('SWE', 'Year 3, semester 1', 'CSE0612-3114W', 'Computer Networking Lab', 1.5),
    ('SWE', 'Year 3, semester 2', 'SWE0612-3225', 'Distributed System', 2.0),
    ('SWE', 'Year 3, semester 2', 'SWE0612-3226', 'Distributed System Lab', 1.5),
    ('SWE', 'Year 3, semester 2', 'SWE0613-3231', 'Software Usability and Metrics', 2.0),
    ('SWE', 'Year 3, semester 2', 'SWE0613-3233', 'Software Verification and Validation', 2.0),
    ('SWE', 'Year 3, semester 2', 'SWE0613-3234', 'Software Verification and Validation Lab', 1.5),
    ('SWE', 'Year 3, semester 2', 'SWE0611-3242', 'Technical Writing And Presentation', 2.0),
    ('SWE', 'Year 3, semester 2', 'SWE0619-3243', 'Machine Learning', 3.0),
    ('SWE', 'Year 3, semester 2', 'SWE0619-3244', 'Machine Learning Lab', 1.5),
    ('SWE', 'Year 3, semester 2', 'BUS0414-3201W', 'Entrepreneurship Development', 2.0),
    ('SWE', 'Year 3, semester 2', 'SWE0610-3250', 'Project Work-III', 2.0),
    ('SWE', 'Year 4, semester 1', 'SWE0613-4125', 'Software Project Management', 2.0),
    ('SWE', 'Year 4, semester 1', 'SWE0613-4126', 'Software Project Management Lab', 1.0),
    ('SWE', 'Year 4, semester 1', 'SWE0612-4129', 'Information and Network Security', 2.0),
    ('SWE', 'Year 4, semester 1', 'SWE0612-4130', 'Information and Network Security Lab', 1.5),
    ('SWE', 'Year 4, semester 1', 'SWE0688-4131', 'Human Computer Interaction', 3.0),
    ('SWE', 'Year 4, semester 1', 'SWE0688-4132', 'Human Computer Interaction Lab', 1.5),
    ('SWE', 'Year 4, semester 1', 'SWE0610-4150', 'Thesis/Project', 4.0),
    ('SWE', 'Year 4, semester 2', 'SWE0613-4220', 'Internship', 18.0),
    ('SWE', 'Year 4, semester 2', 'SWE0610-4160', 'Comprehensive Viva Voce', 1.0),
    ('SWE', 'Electives', 'SWE0613-4123', 'Computer Graphics and Image Processing', 3.0),
    ('SWE', 'Electives', 'SWE0613-4133', 'Advanced Data Structure and Algorithm', 3.0),
    ('SWE', 'Electives', 'SWE0619-4135', 'Neural Network and Deep Learning', 3.0),
    ('SWE', 'Electives', 'SWE0612-4136', 'Advanced Database System', 3.0),
    ('SWE', 'Electives', 'SWE0688-4139', 'Bioinformatics', 3.0),
    ('SWE', 'Electives', 'SWE0613-4141', 'Natural Language Processing', 3.0),
    ('SWE', 'Electives', 'SWE0612-4143', 'Cloud Computing', 3.0),
    ('SWE', 'Electives', 'SWE0613-4151', 'Introduction to DevOps', 3.0),
    ('SWE', 'Electives', 'SWE0612-4153', 'Introduction to Cryptography', 3.0),
    ('SWE', 'Electives', 'SWE0688-4155', 'Applied Data Science', 3.0);

INSERT INTO class_manager.cohorts (department, session, semester) VALUES
    ('SWE', '2022-23', 'Year 4, semester 1'),
    ('SWE', '2023-24', 'Year 3, semester 1'),
    ('SWE', '2024-25', 'Year 2, semester 2'),
    ('SWE', '2025-26', 'Year 1, semester 2');

INSERT INTO class_manager.batch_courses (cohort_id, catalog_id)
SELECT h.id, c.id FROM class_manager.cohorts h
JOIN class_manager.catalog c ON c.department = h.department
ORDER BY h.id, c.id;
