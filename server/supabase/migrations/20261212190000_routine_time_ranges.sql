BEGIN;

ALTER TABLE class_manager.updates
    ADD COLUMN end_time text,
    ADD COLUMN instructor text,
    ADD CONSTRAINT updates_weekly_time_range CHECK (
        end_time IS NULL OR (
            kind = 'weekly' AND time IS NOT NULL
            AND end_time ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' AND end_time > time
        )
    );
GRANT UPDATE (end_time, instructor) ON class_manager.updates TO class_manager_backend;

COMMIT;
