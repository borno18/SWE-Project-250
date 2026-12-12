BEGIN;

ALTER TABLE class_manager.students
    ADD COLUMN recovery_hash text,
    ADD COLUMN birth_date date;
GRANT UPDATE (password_hash, recovery_hash, birth_date) ON class_manager.students TO class_manager_backend;

ALTER TABLE class_manager.updates DROP CONSTRAINT updates_kind_check;
ALTER TABLE class_manager.updates ADD CONSTRAINT updates_kind_check
    CHECK (kind IN ('class', 'weekly', 'assignment', 'exam', 'notice', 'resource'));

COMMIT;
