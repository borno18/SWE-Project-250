ALTER TABLE class_manager.cr_accounts ADD COLUMN recovery_hash text;
GRANT UPDATE (recovery_hash) ON class_manager.cr_accounts TO class_manager_backend;
