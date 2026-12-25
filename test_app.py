"""Offline contract checks. No live database required."""
import sys, threading, unittest
from unittest.mock import MagicMock, patch
from urllib.request import urlopen
from urllib.error import HTTPError
from http.server import ThreadingHTTPServer

stub = MagicMock()
stub.RedisError = RuntimeError
with patch.dict(sys.modules, {"redis": stub}):
    import app

class TestHome(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), app.Handler)
        cls.base = "http://127.0.0.1:%d" % cls.server.server_port
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()

    def test_delay_and_db(self):
        with patch.object(app, "DELAY", 3), patch.object(app, "db") as db, patch.object(app, "time") as clock:
            db.incr.return_value = 42
            with urlopen(self.base + "/") as page:
                self.assertIn(b"<h1>42</h1>", page.read())
            clock.sleep.assert_called_once_with(3)
            db.incr.assert_called_once_with("pulse:visits")

    def test_health(self):
        with patch.object(app, "db") as db:
            for path in ["/live", "/ready"]:
                with urlopen(self.base + path) as page:
                    self.assertEqual(page.read(), b"OK")
            db.ping.assert_called_once()
            db.incr.assert_not_called()

    def test_db_failure(self):
        with patch.object(app, "db") as db:
            db.ping.side_effect = RuntimeError()
            with self.assertRaises(HTTPError) as error:
                urlopen(self.base + "/ready")
            self.assertEqual(error.exception.code, 503)

if __name__ == "__main__":
    unittest.main()
