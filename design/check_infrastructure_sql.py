"""Проверяет SQL-заготовки этапа 0. Не заменяет Go-тесты."""
import sqlite3
import tempfile
from pathlib import Path
root=Path(__file__).resolve().parents[1]
migration=(root/"migrations/00001_service.sql").read_text(encoding="utf-8")
up=migration.split("-- +goose Up",1)[1].split("-- +goose Down",1)[0]
down=migration.split("-- +goose Down",1)[1]
with tempfile.TemporaryDirectory() as d:
    dir=Path(d)
    path=dir/"test.db"
    with sqlite3.connect(path) as db:
        assert db.execute("PRAGMA journal_mode=WAL").fetchone()[0]=="wal"
        db.execute("PRAGMA foreign_keys=ON")
        db.executescript(up)
        assert db.execute("SELECT value FROM app_metadata WHERE key='application'").fetchone()==("timesheet",)
        db.execute("INSERT INTO app_metadata VALUES('test','first')")
        db.commit()
        snap=dir/"backup.db"
        db.execute("VACUUM INTO ?",(str(snap),))
        db.execute("UPDATE app_metadata SET value='second' WHERE key='test'")
        db.commit()
        with sqlite3.connect(snap.as_uri()+"?mode=ro",uri=True) as restored:
            assert restored.execute("PRAGMA integrity_check").fetchone()==("ok",)
            assert restored.execute("SELECT value FROM app_metadata WHERE key='test'").fetchone()==("first",)
            assert restored.execute("PRAGMA foreign_key_check").fetchall()==[]
            stage=dir/"restore-stage.db"
            restored.execute("VACUUM INTO ?",(str(stage),))
        with sqlite3.connect(stage) as staged:
            assert staged.execute("SELECT value FROM app_metadata WHERE key='test'").fetchone()==("first",)
        db.executescript(down)
        assert db.execute("SELECT count(*) FROM sqlite_master WHERE name='app_metadata'").fetchone()==(0,)
print(f"OK: SQLite {sqlite3.sqlite_version}; Up/Down, WAL, VACUUM INTO живой и read-only БД, integrity/foreign keys.")
