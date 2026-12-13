"""Create or verify the LearnLoop SQLite database."""

import argparse
from contextlib import closing
from datetime import datetime, timezone
import json
from pathlib import Path
import sqlite3

BACKEND = Path(__file__).resolve().parent


def initialize(database):
    with closing(sqlite3.connect(database)) as connection:
        connection.executescript((BACKEND / "schema.sql").read_text(encoding="utf-8"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--database", type=Path, default=BACKEND / "learnloop.sqlite")
    parser.add_argument("--demo", action="store_true", help="Insert the five sample study records")
    args = parser.parse_args()
    initialize(args.database)
    with closing(sqlite3.connect(args.database)) as connection, connection:
        if args.demo:
            due = datetime.now(timezone.utc).isoformat()
            records = json.loads((BACKEND / "demo-records.json").read_text(encoding="utf-8"))
            connection.executemany(
                "INSERT OR IGNORE INTO mistakes (id, payload) VALUES (?, ?)",
                ((item["id"], json.dumps(dict(item, due=due, reviews=0))) for item in records),
            )
        rows = connection.execute("SELECT COUNT(*) FROM mistakes").fetchone()[0]
        integrity = connection.execute("PRAGMA integrity_check").fetchone()[0]
        if integrity != "ok":
            raise RuntimeError(integrity)
    print(f"SQLite database ready with {rows} records. {args.database}")


if __name__ == "__main__":
    main()
