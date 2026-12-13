"""LearnLoop local sync server. Run with Python 3.10 or later."""

import argparse
from contextlib import closing
from datetime import datetime
import hmac
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import sqlite3

from setup_database import initialize


def validate(record):
    if not isinstance(record, dict) or not isinstance(record.get("id"), str) or not re.fullmatch(
        r"[0-9a-f]{32}", record["id"]
    ):
        raise ValueError("Invalid record ID")
    if record.get("deleted") is True:
        return {"id": record["id"], "deleted": True}
    for field, limit in (("subject", 80), ("prompt", 500), ("correction", 2000)):
        value = record.get(field)
        if not isinstance(value, str) or not value.strip() or len(value) > limit:
            raise ValueError(f"Invalid {field}")
    if type(record.get("reviews")) is not int or record["reviews"] < 0:
        raise ValueError("Invalid review count")
    due = record.get("due")
    if not isinstance(due, str) or datetime.fromisoformat(due.replace("Z", "+00:00")).tzinfo is None:
        raise ValueError("Invalid review date")
    return {field: record[field] for field in
            ("id", "subject", "prompt", "correction", "reviews", "due")}


def sync(database, changes):
    with closing(sqlite3.connect(database)) as connection, connection:
        connection.execute("BEGIN IMMEDIATE")
        for record in changes:
            if record.get("deleted"):
                connection.execute("DELETE FROM mistakes WHERE id = ?", (record["id"],))
            else:
                connection.execute(
                    "INSERT INTO mistakes (id, payload) VALUES (?, ?) "
                    "ON CONFLICT(id) DO UPDATE SET payload = excluded.payload",
                    (record["id"], json.dumps(record)),
                )
        return [json.loads(row[0]) for row in connection.execute(
            "SELECT payload FROM mistakes ORDER BY id"
        )]


class SyncHandler(BaseHTTPRequestHandler):
    def respond(self, status, data):
        encoded = json.dumps(data).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(encoded)))
        self.end_headers()
        self.wfile.write(encoded)

    def do_GET(self):
        if self.path == "/health":
            self.respond(200, {"status": "ready"})
        else:
            self.respond(404, {"error": "Unknown route"})

    def do_POST(self):
        if self.path != "/sync":
            self.respond(404, {"error": "Unknown route"})
            return
        expected = f"Bearer {self.server.token}".encode("utf-8")
        received = self.headers.get("Authorization", "").encode("utf-8")
        if not hmac.compare_digest(received, expected):
            self.respond(401, {"error": "Check the sync token"})
            return
        try:
            size = int(self.headers.get("Content-Length", "0"))
            if not 0 < size <= 1024 * 1024:
                self.respond(413, {"error": "Request exceeds the sync limit"})
                return
            body = json.loads(self.rfile.read(size))
            if not isinstance(body, dict) or not isinstance(body.get("changes"), list):
                raise ValueError("Expected a changes list")
            changes = [validate(record) for record in body["changes"]]
        except (TypeError, ValueError) as error:
            self.respond(400, {"error": str(error)})
            return
        try:
            records = sync(self.server.database, changes)
        except sqlite3.Error:
            self.respond(503, {"error": "Storage unavailable"})
            return
        self.respond(200, {"records": records})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--database", type=Path, default=Path(__file__).with_name("learnloop.sqlite"))
    args = parser.parse_args()
    initialize(args.database)
    with ThreadingHTTPServer(("127.0.0.1", args.port), SyncHandler) as server:
        server.database = args.database
        server.token = os.environ.get("LEARNLOOP_TOKEN", "learnloop-local-demo")
        print(f"LearnLoop sync listening on http://127.0.0.1:{args.port}", flush=True)
        server.serve_forever()


if __name__ == "__main__":
    main()


