-- +goose Up
CREATE TABLE app_metadata (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);
INSERT INTO app_metadata (key,value) VALUES ('application','timesheet');
-- +goose Down
DROP TABLE app_metadata;
