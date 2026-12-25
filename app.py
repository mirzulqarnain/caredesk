from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from html import escape
import os, socket, time
import redis

DELAY = float(Path(__file__).with_name("RESPONSE_DELAY").read_text().strip())
if not 0 <= DELAY <= 5:
    raise ValueError("Expected 0 to 5 seconds")
db = redis.Redis(host=os.getenv("DB_HOST", "database"), password=os.getenv("DB_PASSWORD"),
                 socket_timeout=2, socket_connect_timeout=2)

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = self.path.split("?")[0]
        if path not in ("/", "/live", "/ready"):
            return self.send_error(404)
        page = "OK"
        try:
            if path == "/ready":
                db.ping()
            if path == "/":
                time.sleep(DELAY)
                visits = db.incr("pulse:visits")
                page = f"""<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>Pulseboard</title>
<style>body{{background:#0b1924;color:#f6fafb;font:17px system-ui}}main{{max-width:660px;margin:12vh auto;padding:6vw}}
header,footer{{display:flex;justify-content:space-between;gap:16px;flex-wrap:wrap;color:#65e4bb}}
h1{{font-size:clamp(54px,11vw,112px);line-height:1;margin:24px 0}}
section{{border-block:1px solid #395363;padding:40px 0;margin:32px 0}}
p{{color:#c2d4df}}a{{color:inherit}}small{{letter-spacing:.12em}}</style>
<main><header><b>Pulseboard</b><small>SP23-BAI-023</small></header>
<section><small>TOTAL PAGE VISITS</small><h1>{visits:,}</h1>
<p>Redis stores this count across all web replicas.</p>
<a href="/">Record another visit</a></section>
<footer><span>Pod · {escape(socket.gethostname())}</span><span>Delay · {DELAY:g} s</span></footer></main></html>"""
        except redis.RedisError:
            return self.send_error(503, "Database unavailable")
        data = page.encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, fmt, *args):
        if len(args) < 2 or str(args[1]) != "200":
            super().log_message(fmt, *args)

if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 8000), Handler).serve_forever()
