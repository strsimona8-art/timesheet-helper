# Связи предметных таблиц
```mermaid
erDiagram
    departments o|--o{ departments : parent
    work_schedules ||--o{ positions : defines
    work_schedules ||--o{ work_schedule_versions : versions
    work_schedule_versions ||--o{ schedule_cycle_days : cycle
    shifts ||--o{ shift_versions : versions
    shift_versions o|--o{ schedule_cycle_days : shift
    shift_versions ||--o{ shift_intervals : intervals
    staff_schedules o|--o{ staff_schedules : previous
    staff_schedules ||--o{ staff_schedule_items : items
    staff_units ||--o{ staff_schedule_items : identity
    departments ||--o{ staff_schedule_items : unit
    positions ||--o{ staff_schedule_items : position
    work_schedules ||--o{ staff_schedule_items : schedule
    staffing_documents ||--o{ staffing_document_items : items
    employees ||--o{ staffing_document_items : employee
    staffing_document_items ||--o| staff_assignments : creates
    employees ||--o{ staff_assignments : employee
    staff_units ||--o{ staff_assignments : occupies
    calendars ||--o{ calendar_days : dates
    holidays o|--o{ calendar_days : holiday
    calendars ||--o{ annual_schedules : calendar
    work_schedule_versions ||--o{ annual_schedules : template
    annual_schedules ||--o{ annual_schedule_days : dates
    shift_versions o|--o{ annual_schedule_days : shift
    staff_assignments ||--o{ schedule_overrides : override
    vacation_schedules ||--o{ vacation_schedule_items : plan
    employees ||--o{ vacation_schedule_items : employee
    staff_assignments o|--o{ vacation_schedule_items : assignment
    deviation_documents ||--o{ deviation_items : fact
    staff_assignments ||--o{ deviation_items : assignment
    vacation_schedule_items o|--o{ deviation_items : source
    time_types ||--o{ deviation_items : code
    departments ||--o{ timesheets : department
    timesheets ||--o{ timesheet_rows : rows
    staff_assignments ||--o{ timesheet_rows : assignment
    timesheet_rows ||--o{ timesheet_days : days
    staff_schedule_items ||--o{ timesheet_days : staff
    annual_schedule_days ||--o{ timesheet_days : plan
    timesheet_days ||--o{ timesheet_entries : entries
    time_types ||--o{ timesheet_entries : code
    deviation_items o|--o{ timesheet_entries : source
```
Схема показывает главные предметные связи. Все точные FK, в том числе для авторов, предыдущих редакций и доступа, определены в design/schema.sql.
