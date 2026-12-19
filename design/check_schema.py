"""Проверка создания референсной схемы и базовых ограничений на отдельной временной БД."""
from pathlib import Path
import sqlite3
import tempfile

schema = Path(__file__).with_name("schema.sql").read_text(encoding="utf-8")
with tempfile.TemporaryDirectory() as d:
    db = sqlite3.connect(Path(d) / "test.db")
    db.executescript(schema)
    names = db.execute("SELECT name FROM sqlite_master WHERE type='table' ORDER BY name").fetchall()
    assert db.execute("PRAGMA integrity_check").fetchone()[0] == "ok"
    assert not db.execute("PRAGMA foreign_key_check").fetchall()
    assert db.execute("PRAGMA foreign_keys").fetchone()[0] == 1
    db.execute("INSERT INTO employees(personnel_number,last_name,first_name) VALUES ('001','Тестов','Иван')")
    try:
        db.execute("INSERT INTO employees(personnel_number,last_name,first_name) VALUES ('001','Другой','Иван')")
    except sqlite3.IntegrityError:
        pass
    else:
        raise AssertionError("Не сработало UNIQUE табельного номера")
    try:
        db.execute("INSERT INTO departments(code,name,parent_id) VALUES ('D','Тест',99999)")
    except sqlite3.IntegrityError:
        pass
    else:
        raise AssertionError("Не сработал внешний ключ")
    db.execute("INSERT INTO departments(id,code,name) VALUES(1,'DEP','Тест')")
    db.execute("INSERT INTO work_schedules(id,code,name) VALUES(1,'W','График')")
    db.execute("INSERT INTO positions(id,code,name,work_schedule_id) VALUES(1,'P','Должность',1)")
    db.execute("INSERT INTO staff_units(id) VALUES(1)")
    db.execute("INSERT INTO staff_schedules(id,number,document_date,effective_from) VALUES(1,'1','2026-01-01','2026-01-01')")
    try:
        db.execute("INSERT INTO staff_schedule_items(staff_schedule_id,staff_unit_id,department_id,position_id,work_schedule_id,department_name_snapshot,position_name_snapshot,staff_count_milli) VALUES(1,1,1,1,1,'D','P',0)")
    except sqlite3.IntegrityError:
        pass
    else:
        raise AssertionError("Не сработали ограничения штатной позиции")
    db.rollback()
    db.close()
    print(f"OK: SQLite {sqlite3.sqlite_version}, {len(names)} таблиц, integrity_check и foreign_key_check, базовые ограничения.")
