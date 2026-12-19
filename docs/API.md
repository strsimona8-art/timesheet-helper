# REST API — проект
Базовый префикс /api/v1. На этапе 0 реализовать GET /health, GET /ready, GET /version. /ready проверяет DB; health не раскрывает чувствительные сведения.
Будущие ресурсы: /departments, /positions, /employees, /work-schedules, /shifts, /holidays, /time-types, /staff-schedules, /staffing-documents, /calendars, /annual-schedules, /vacation-schedules, /deviation-documents, /timesheets, /excel.
CRUD справочников с поиском, фильтрами, пагинацией, архивированием. Документы: создание черновика, обновление, копирование, проверка, проведение, утверждение, корректирующая редакция через явные команды POST /resources/{id}/actions/{action}. Для чтения на дату — query as_of=YYYY-MM-DD.
Действия календаря/графиков: next-year, fill-holidays, recalculate-short-days, transfer-day, generate-schedules; табеля: fill, validate, approve, export; отпуска: copy, create-deviation. Уточнять конкретные DTO и маршруты на соответствующем этапе.
Ответы JSON: данные и метаданные отдельно; ошибки { "error": { "code": "...", "message": "...", "details": [] } }. HTTP 400/422 — ошибки ввода/правил, 401/403 — доступ, 404 — не найдено, 409 — конфликт/версия, 500 — внутренняя ошибка. Не выдавать SQL и stack trace. Оптимистическая блокировка при изменении.
OpenAPI должен соответствовать реально реализованным endpoints; будущие маршруты помечать проектными.
