"""Check the Android sync contract against an isolated SQLite database."""

import json
from http.server import ThreadingHTTPServer
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Thread
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from server import SyncHandler
from setup_database import initialize


class SyncContractTest(unittest.TestCase):
    def test_read_create_update_retry_and_delete(self):
        with TemporaryDirectory() as folder:
            database = Path(folder) / "test.sqlite"
            initialize(database)
            with ThreadingHTTPServer(("127.0.0.1", 0), SyncHandler) as server:
                server.database = database
                server.token = "test-token"
                thread = Thread(target=server.serve_forever, daemon=True)
                thread.start()
                try:
                    base = f"http://127.0.0.1:{server.server_port}"

                    def push(changes, token="test-token"):
                        request = Request(
                            base + "/sync",
                            data=json.dumps({"changes": changes}).encode(),
                            headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"},
                        )
                        with urlopen(request, timeout=5) as response:
                            return json.load(response)["records"]

                    with urlopen(base + "/health", timeout=5) as response:
                        self.assertEqual(json.load(response), {"status": "ready"})
                    with self.assertRaises(HTTPError) as unauthorized:
                        push([], "wrong-token")
                    self.assertEqual(unauthorized.exception.code, 401)
                    item = {
                        "id": "1" * 32, "subject": "Math", "prompt": "Wrong sign",
                        "correction": "Distribute the negative", "reviews": 0,
                        "due": "2026-12-12T08:00:00+00:00",
                    }
                    self.assertEqual(push([]), [])
                    self.assertEqual(push([item]), [item])
                    updated = dict(item, reviews=1)
                    self.assertEqual(push([updated]), [updated])
                    self.assertEqual(push([updated]), [updated])
                    self.assertEqual(push([]), [updated])
                    self.assertEqual(push([{"id": item["id"], "deleted": True}]), [])
                    self.assertEqual(push([]), [])
                finally:
                    server.shutdown()
                    thread.join()


if __name__ == "__main__":
    unittest.main()
