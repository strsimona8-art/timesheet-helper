-- Референс полной схемы для пустой SQLite. Не является производственной миграцией.
PRAGMA foreign_keys = ON;
BEGIN;
CREATE TABLE users (
 id INTEGER PRIMARY KEY, username TEXT NOT NULL UNIQUE, password_hash TEXT NOT NULL,
 display_name TEXT NOT NULL, is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1))
);
CREATE TABLE roles (id INTEGER PRIMARY KEY, code TEXT NOT NULL UNIQUE, name TEXT NOT NULL);
CREATE TABLE user_roles (
 user_id INTEGER NOT NULL REFERENCES users(id), role_id INTEGER NOT NULL REFERENCES roles(id),
 PRIMARY KEY(user_id,role_id)
);
CREATE TABLE departments (
 id INTEGER PRIMARY KEY, code TEXT NOT NULL UNIQUE, name TEXT NOT NULL, parent_id INTEGER REFERENCES departments(id),
 is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1)), comment TEXT NOT NULL DEFAULT '',
 CHECK(parent_id IS NULL OR parent_id<>id)
);
CREATE TABLE user_departments (
 user_id INTEGER NOT NULL REFERENCES users(id), department_id INTEGER NOT NULL REFERENCES departments(id),
 PRIMARY KEY(user_id,department_id)
);
CREATE TABLE sessions (
 id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL REFERENCES users(id),
 token_hash TEXT NOT NULL UNIQUE, expires_at TEXT NOT NULL, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE audit_log (
 id INTEGER PRIMARY KEY, user_id INTEGER REFERENCES users(id), action TEXT NOT NULL,
 entity_type TEXT NOT NULL, entity_id INTEGER, payload_json TEXT, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE work_schedules (
 id INTEGER PRIMARY KEY, code TEXT NOT NULL UNIQUE, name TEXT NOT NULL,
 is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1))
);
CREATE TABLE positions (
 id INTEGER PRIMARY KEY, code TEXT NOT NULL UNIQUE, name TEXT NOT NULL,
 work_schedule_id INTEGER NOT NULL REFERENCES work_schedules(id),
 is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1)), comment TEXT NOT NULL DEFAULT ''
);
CREATE TABLE employees (
 id INTEGER PRIMARY KEY, personnel_number TEXT NOT NULL UNIQUE, last_name TEXT NOT NULL, first_name TEXT NOT NULL,
 middle_name TEXT NOT NULL DEFAULT '', is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1)),
 comment TEXT NOT NULL DEFAULT ''
);
CREATE TABLE shifts (
 id INTEGER PRIMARY KEY, code TEXT NOT NULL UNIQUE, name TEXT NOT NULL, color TEXT,
 is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1))
);
CREATE TABLE shift_versions (
 id INTEGER PRIMARY KEY, shift_id INTEGER NOT NULL REFERENCES shifts(id), revision INTEGER NOT NULL CHECK(revision>0),
 effective_from TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','approved','cancelled')),
 UNIQUE(shift_id,revision)
);
CREATE TABLE shift_intervals (
 id INTEGER PRIMARY KEY, shift_version_id INTEGER NOT NULL REFERENCES shift_versions(id),
 start_minute INTEGER NOT NULL CHECK(start_minute BETWEEN 0 AND 1439),
 end_minute INTEGER NOT NULL CHECK(end_minute BETWEEN 0 AND 1439),
 start_day_offset INTEGER NOT NULL DEFAULT 0 CHECK(start_day_offset>=0),
 end_day_offset INTEGER NOT NULL DEFAULT 0 CHECK(end_day_offset>=0),
 interval_type TEXT NOT NULL CHECK(interval_type IN ('work','unpaid_break')),
 CHECK(end_day_offset*1440+end_minute>start_day_offset*1440+start_minute)
);
CREATE TABLE work_schedule_versions (
 id INTEGER PRIMARY KEY, work_schedule_id INTEGER NOT NULL REFERENCES work_schedules(id),
 revision INTEGER NOT NULL CHECK(revision>0), effective_from TEXT NOT NULL,
 schedule_type TEXT NOT NULL CHECK(schedule_type IN ('weekly','cyclic')),
 cycle_length INTEGER NOT NULL CHECK(cycle_length>0), weekly_norm_minutes INTEGER CHECK(weekly_norm_minutes>=0),
 respect_holidays INTEGER NOT NULL CHECK(respect_holidays IN (0,1)),
 respect_transfers INTEGER NOT NULL CHECK(respect_transfers IN (0,1)),
 respect_short_days INTEGER NOT NULL CHECK(respect_short_days IN (0,1)),
 night_start_minute INTEGER NOT NULL CHECK(night_start_minute BETWEEN 0 AND 1439),
 night_end_minute INTEGER NOT NULL CHECK(night_end_minute BETWEEN 0 AND 1439),
 status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','approved','cancelled')),
 UNIQUE(work_schedule_id,revision), CHECK(schedule_type<>'weekly' OR cycle_length=7)
);
CREATE TABLE schedule_cycle_days (
 id INTEGER PRIMARY KEY, schedule_version_id INTEGER NOT NULL REFERENCES work_schedule_versions(id),
 day_number INTEGER NOT NULL CHECK(day_number>=1), shift_version_id INTEGER REFERENCES shift_versions(id),
 UNIQUE(schedule_version_id,day_number)
);
CREATE TABLE holidays (
 id INTEGER PRIMARY KEY, name TEXT NOT NULL,
 month INTEGER CHECK(month BETWEEN 1 AND 12), day INTEGER CHECK(day BETWEEN 1 AND 31),
 is_recurring INTEGER NOT NULL CHECK(is_recurring IN (0,1)),
 is_non_working INTEGER NOT NULL DEFAULT 1 CHECK(is_non_working IN (0,1)),
 reduce_previous_day INTEGER NOT NULL DEFAULT 0 CHECK(reduce_previous_day IN (0,1)),
 reduction_minutes INTEGER NOT NULL DEFAULT 0 CHECK(reduction_minutes>=0),
 is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1)), comment TEXT NOT NULL DEFAULT '',
 CHECK(is_recurring=0 OR (month IS NOT NULL AND day IS NOT NULL))
);
CREATE TABLE time_types (
 id INTEGER PRIMARY KEY, code TEXT NOT NULL UNIQUE, symbol TEXT NOT NULL, name TEXT NOT NULL,
 category TEXT NOT NULL CHECK(category IN ('work','absence','rest','other')),
 system_key TEXT UNIQUE,
 is_working_time INTEGER NOT NULL CHECK(is_working_time IN (0,1)),
 is_additional INTEGER NOT NULL CHECK(is_additional IN (0,1)),
 replaces_planned INTEGER NOT NULL CHECK(replaces_planned IN (0,1)),
 requires_document INTEGER NOT NULL DEFAULT 0 CHECK(requires_document IN (0,1)),
 color TEXT, sort_order INTEGER NOT NULL DEFAULT 0, is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1))
);
CREATE TABLE staff_schedules (
 id INTEGER PRIMARY KEY, number TEXT NOT NULL, document_date TEXT NOT NULL, effective_from TEXT NOT NULL,
 previous_id INTEGER REFERENCES staff_schedules(id), revision INTEGER NOT NULL DEFAULT 1 CHECK(revision>0),
 status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','posted','approved','cancelled')),
 comment TEXT NOT NULL DEFAULT '', created_by INTEGER REFERENCES users(id), created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
 approved_by INTEGER REFERENCES users(id), approved_at TEXT
);
CREATE UNIQUE INDEX staff_schedule_approved_date ON staff_schedules(effective_from) WHERE status='approved';
CREATE TABLE staff_units (id INTEGER PRIMARY KEY, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP);
CREATE TABLE staff_schedule_items (
 id INTEGER PRIMARY KEY, staff_schedule_id INTEGER NOT NULL REFERENCES staff_schedules(id),
 staff_unit_id INTEGER NOT NULL REFERENCES staff_units(id), department_id INTEGER NOT NULL REFERENCES departments(id),
 position_id INTEGER NOT NULL REFERENCES positions(id), work_schedule_id INTEGER NOT NULL REFERENCES work_schedules(id),
 department_name_snapshot TEXT NOT NULL, position_name_snapshot TEXT NOT NULL,
 staff_count_milli INTEGER NOT NULL CHECK(staff_count_milli>0), comment TEXT NOT NULL DEFAULT '',
 UNIQUE(staff_schedule_id,staff_unit_id)
);
CREATE TABLE staffing_documents (
 id INTEGER PRIMARY KEY, number TEXT NOT NULL, document_date TEXT NOT NULL, effective_date TEXT NOT NULL,
 status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','posted','approved','cancelled')),
 comment TEXT NOT NULL DEFAULT '', created_by INTEGER REFERENCES users(id), created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
 posted_at TEXT, posted_by INTEGER REFERENCES users(id)
);
CREATE TABLE staffing_document_items (
 id INTEGER PRIMARY KEY, staffing_document_id INTEGER NOT NULL REFERENCES staffing_documents(id),
 operation TEXT NOT NULL CHECK(operation IN ('hire','dismiss','transfer','rate_change','phase_change')),
 employee_id INTEGER NOT NULL REFERENCES employees(id), previous_assignment_id INTEGER REFERENCES staff_assignments(id),
 staff_unit_id INTEGER REFERENCES staff_units(id), rate_milli INTEGER CHECK(rate_milli>0),
 employment_type TEXT, cycle_start_date TEXT, comment TEXT NOT NULL DEFAULT ''
);
CREATE TABLE staff_assignments (
 id INTEGER PRIMARY KEY, employee_id INTEGER NOT NULL REFERENCES employees(id),
 staff_unit_id INTEGER NOT NULL REFERENCES staff_units(id),
 staffing_document_item_id INTEGER NOT NULL UNIQUE REFERENCES staffing_document_items(id),
 previous_assignment_id INTEGER REFERENCES staff_assignments(id),
 closed_by_item_id INTEGER UNIQUE REFERENCES staffing_document_items(id),
 employment_type TEXT NOT NULL, rate_milli INTEGER NOT NULL CHECK(rate_milli>0),
 date_from TEXT NOT NULL, date_to TEXT, cycle_start_date TEXT,
 CHECK(date_to IS NULL OR date_to>date_from)
);
CREATE INDEX staff_assignment_unit_period ON staff_assignments(staff_unit_id,date_from,date_to);
CREATE INDEX staff_assignment_employee_period ON staff_assignments(employee_id,date_from,date_to);
CREATE TABLE calendars (
 id INTEGER PRIMARY KEY, year INTEGER NOT NULL CHECK(year BETWEEN 1900 AND 9999),
 revision INTEGER NOT NULL CHECK(revision>0), previous_id INTEGER REFERENCES calendars(id),
 status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','posted','approved','cancelled')),
 comment TEXT NOT NULL DEFAULT '', created_by INTEGER REFERENCES users(id), created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
 approved_at TEXT, approved_by INTEGER REFERENCES users(id), UNIQUE(year,revision)
);
CREATE TABLE calendar_days (
 id INTEGER PRIMARY KEY, calendar_id INTEGER NOT NULL REFERENCES calendars(id), work_date TEXT NOT NULL,
 is_holiday INTEGER NOT NULL DEFAULT 0 CHECK(is_holiday IN (0,1)),
 is_non_working_holiday INTEGER NOT NULL DEFAULT 0 CHECK(is_non_working_holiday IN (0,1)),
 holiday_id INTEGER REFERENCES holidays(id), holiday_name_snapshot TEXT,
 base_weekend INTEGER NOT NULL CHECK(base_weekend IN (0,1)),
 forced_day_type TEXT CHECK(forced_day_type IN ('work','rest')),
 reduction_minutes INTEGER NOT NULL DEFAULT 0 CHECK(reduction_minutes>=0),
 transferred_from TEXT, is_manual INTEGER NOT NULL DEFAULT 0 CHECK(is_manual IN (0,1)), comment TEXT NOT NULL DEFAULT '',
 UNIQUE(calendar_id,work_date), CHECK(is_non_working_holiday=0 OR is_holiday=1)
);
CREATE TABLE annual_schedules (
 id INTEGER PRIMARY KEY, schedule_version_id INTEGER NOT NULL REFERENCES work_schedule_versions(id),
 calendar_id INTEGER NOT NULL REFERENCES calendars(id), year INTEGER NOT NULL CHECK(year BETWEEN 1900 AND 9999),
 effective_from TEXT NOT NULL, cycle_anchor_date TEXT, revision INTEGER NOT NULL CHECK(revision>0),
 previous_id INTEGER REFERENCES annual_schedules(id),
 status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','posted','approved','cancelled')),
 created_by INTEGER REFERENCES users(id), generated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
 approved_at TEXT, approved_by INTEGER REFERENCES users(id),
 UNIQUE(schedule_version_id,year,revision)
);
CREATE TABLE annual_schedule_days (
 id INTEGER PRIMARY KEY, annual_schedule_id INTEGER NOT NULL REFERENCES annual_schedules(id), work_date TEXT NOT NULL,
 cycle_phase INTEGER NOT NULL CHECK(cycle_phase>=0), shift_version_id INTEGER REFERENCES shift_versions(id),
 time_type_id INTEGER NOT NULL REFERENCES time_types(id),
 planned_minutes INTEGER NOT NULL CHECK(planned_minutes>=0),
 night_minutes INTEGER NOT NULL DEFAULT 0 CHECK(night_minutes BETWEEN 0 AND planned_minutes),
 holiday_minutes INTEGER NOT NULL DEFAULT 0 CHECK(holiday_minutes BETWEEN 0 AND planned_minutes),
 reduction_minutes INTEGER NOT NULL DEFAULT 0 CHECK(reduction_minutes>=0),
 is_manual INTEGER NOT NULL DEFAULT 0 CHECK(is_manual IN (0,1)), comment TEXT NOT NULL DEFAULT '',
 UNIQUE(annual_schedule_id,work_date,cycle_phase)
);
CREATE TABLE schedule_overrides (
 id INTEGER PRIMARY KEY, staff_assignment_id INTEGER NOT NULL REFERENCES staff_assignments(id),
 work_date TEXT NOT NULL, shift_version_id INTEGER REFERENCES shift_versions(id),
 comment TEXT NOT NULL DEFAULT '', created_by INTEGER REFERENCES users(id), created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
 UNIQUE(staff_assignment_id,work_date)
);
CREATE TABLE vacation_schedules (
 id INTEGER PRIMARY KEY, number TEXT NOT NULL, document_date TEXT NOT NULL,
 year INTEGER NOT NULL CHECK(year BETWEEN 1900 AND 9999), department_id INTEGER REFERENCES departments(id),
 revision INTEGER NOT NULL DEFAULT 1 CHECK(revision>0), previous_id INTEGER REFERENCES vacation_schedules(id),
 status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','posted','approved','cancelled')),
 comment TEXT NOT NULL DEFAULT '', created_by INTEGER REFERENCES users(id), created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
 approved_at TEXT, approved_by INTEGER REFERENCES users(id)
);
CREATE TABLE vacation_schedule_items (
 id INTEGER PRIMARY KEY, vacation_schedule_id INTEGER NOT NULL REFERENCES vacation_schedules(id),
 employee_id INTEGER NOT NULL REFERENCES employees(id), staff_assignment_id INTEGER REFERENCES staff_assignments(id),
 time_type_id INTEGER NOT NULL REFERENCES time_types(id), planned_from TEXT NOT NULL, planned_to TEXT NOT NULL,
 vacation_days INTEGER NOT NULL CHECK(vacation_days>0), work_period_from TEXT, work_period_to TEXT, comment TEXT NOT NULL DEFAULT '',
 CHECK(planned_to>=planned_from), CHECK(work_period_to IS NULL OR work_period_from<=work_period_to)
);
CREATE TABLE deviation_documents (
 id INTEGER PRIMARY KEY, number TEXT NOT NULL, document_date TEXT NOT NULL, department_id INTEGER REFERENCES departments(id),
 status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','posted','approved','cancelled')),
 comment TEXT NOT NULL DEFAULT '', created_by INTEGER REFERENCES users(id), created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
 posted_at TEXT, posted_by INTEGER REFERENCES users(id)
);
CREATE TABLE deviation_items (
 id INTEGER PRIMARY KEY, deviation_document_id INTEGER NOT NULL REFERENCES deviation_documents(id),
 staff_assignment_id INTEGER NOT NULL REFERENCES staff_assignments(id), time_type_id INTEGER NOT NULL REFERENCES time_types(id),
 date_from TEXT NOT NULL, date_to TEXT NOT NULL, start_minute INTEGER CHECK(start_minute BETWEEN 0 AND 1439),
 end_minute INTEGER CHECK(end_minute BETWEEN 0 AND 1439), duration_minutes INTEGER CHECK(duration_minutes>=0),
 basis_number TEXT, basis_date TEXT, vacation_schedule_item_id INTEGER REFERENCES vacation_schedule_items(id),
 comment TEXT NOT NULL DEFAULT '', CHECK(date_to>=date_from)
);
CREATE INDEX deviation_assignment_dates ON deviation_items(staff_assignment_id,date_from,date_to);
CREATE TABLE timesheets (
 id INTEGER PRIMARY KEY, number TEXT NOT NULL, document_date TEXT NOT NULL, department_id INTEGER NOT NULL REFERENCES departments(id),
 department_name_snapshot TEXT NOT NULL, period_start TEXT NOT NULL, period_end TEXT NOT NULL,
 revision INTEGER NOT NULL DEFAULT 1 CHECK(revision>0), previous_id INTEGER REFERENCES timesheets(id),
 status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','posted','approved','cancelled')),
 comment TEXT NOT NULL DEFAULT '', created_by INTEGER REFERENCES users(id), created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
 approved_by INTEGER REFERENCES users(id), approved_at TEXT,
 CHECK(period_end>=period_start), UNIQUE(department_id,period_start,period_end,revision)
);
CREATE TABLE timesheet_rows (
 id INTEGER PRIMARY KEY, timesheet_id INTEGER NOT NULL REFERENCES timesheets(id),
 staff_assignment_id INTEGER NOT NULL REFERENCES staff_assignments(id),
 employee_name TEXT NOT NULL, personnel_number TEXT NOT NULL, position_name TEXT NOT NULL,
 rate_milli INTEGER NOT NULL CHECK(rate_milli>0), UNIQUE(timesheet_id,staff_assignment_id)
);
CREATE TABLE timesheet_days (
 id INTEGER PRIMARY KEY, timesheet_row_id INTEGER NOT NULL REFERENCES timesheet_rows(id),
 work_date TEXT NOT NULL, staff_schedule_item_id INTEGER NOT NULL REFERENCES staff_schedule_items(id),
 annual_schedule_day_id INTEGER NOT NULL REFERENCES annual_schedule_days(id),
 position_name_snapshot TEXT NOT NULL, planned_minutes INTEGER NOT NULL CHECK(planned_minutes>=0),
 confirmed INTEGER NOT NULL DEFAULT 0 CHECK(confirmed IN (0,1)),
 is_manual INTEGER NOT NULL DEFAULT 0 CHECK(is_manual IN (0,1)),
 row_version INTEGER NOT NULL DEFAULT 1 CHECK(row_version>0), comment TEXT NOT NULL DEFAULT '',
 UNIQUE(timesheet_row_id,work_date)
);
CREATE TABLE timesheet_entries (
 id INTEGER PRIMARY KEY, timesheet_day_id INTEGER NOT NULL REFERENCES timesheet_days(id),
 time_type_id INTEGER NOT NULL REFERENCES time_types(id), duration_minutes INTEGER NOT NULL CHECK(duration_minutes>=0),
 source_type TEXT NOT NULL CHECK(source_type IN ('schedule','deviation','manual')),
 deviation_item_id INTEGER REFERENCES deviation_items(id),
 code_snapshot TEXT NOT NULL, name_snapshot TEXT NOT NULL,
 is_working_time_snapshot INTEGER NOT NULL CHECK(is_working_time_snapshot IN (0,1)),
 is_additional_snapshot INTEGER NOT NULL CHECK(is_additional_snapshot IN (0,1)),
 CHECK(source_type<>'deviation' OR deviation_item_id IS NOT NULL)
);
CREATE TABLE excel_templates (
 id INTEGER PRIMARY KEY, name TEXT NOT NULL, document_type TEXT NOT NULL, relative_path TEXT NOT NULL,
 is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1))
);
CREATE TABLE excel_template_fields (
 id INTEGER PRIMARY KEY, template_id INTEGER NOT NULL REFERENCES excel_templates(id),
 field_key TEXT NOT NULL, sheet_name TEXT NOT NULL, cell_ref TEXT NOT NULL,
 UNIQUE(template_id,field_key,sheet_name)
);
CREATE TABLE import_batches (
 id INTEGER PRIMARY KEY, import_type TEXT NOT NULL, source_name TEXT NOT NULL, status TEXT NOT NULL,
 created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, created_by INTEGER REFERENCES users(id)
);
CREATE TABLE import_errors (
 id INTEGER PRIMARY KEY, batch_id INTEGER NOT NULL REFERENCES import_batches(id), row_number INTEGER,
 field_name TEXT, error_message TEXT NOT NULL
);
-- Данные справочника time_types добавляются миграцией этапа 1 после согласования свойств кодов.
-- Контроль дат, графиков, историчности, конфликтов, зависимостей и статусов — в транзакционных сервисах.
COMMIT;
