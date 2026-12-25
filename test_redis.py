"""Isolated Redis integration test. Uses a disposable data directory and loopback only."""
import os, socket, tempfile, subprocess, time, threading, redis, shutil, sys
from pathlib import Path
from urllib.request import urlopen
from http.server import ThreadingHTTPServer

def run():
    with tempfile.TemporaryDirectory() as tmp, socket.socket() as sock:
        sock.bind(('127.0.0.1',0))
        port=sock.getsockname()[1]
        sock.close()
        password=os.urandom(24).hex()
        exe=shutil.which('redis-server') or str(Path.home()/'.local/bin/redis-server')
        params=[exe,'--bind','127.0.0.1','--port',str(port),'--dir',tmp,
                '--requirepass',password,'--appendonly','yes','--appendfsync','always']
        staging=Path(tmp)
        shutil.copy('app.py',staging)
        sys.path.insert(0,tmp)
        os.environ.update(DB_HOST='127.0.0.1',DB_PASSWORD=password)
        for i,delay in enumerate((0,3,0),1):
            proc=subprocess.Popen(params,stdout=subprocess.DEVNULL)
            try:
                (staging/'RESPONSE_DELAY').write_text(str(delay))
                sys.modules.pop('app',None)
                import app
                app.db=redis.Redis(host='127.0.0.1',port=port,password=password,socket_timeout=2)
                for _ in range(60):
                    try:
                        if app.db.ping(): break
                    except redis.ConnectionError: time.sleep(.05)
                assert proc.poll() is None and app.db.ping()
                with ThreadingHTTPServer(('127.0.0.1',0),app.Handler) as server:
                    threading.Thread(target=server.serve_forever,daemon=True).start()
                    try:
                        base='http://127.0.0.1:%d/'%server.server_port
                        assert urlopen(base+'ready',timeout=3).read()==b'OK'
                        start=time.monotonic()
                        page=urlopen(base,timeout=9).read().decode()
                        elapsed=time.monotonic()-start
                        assert delay<=elapsed<delay+1 and f'<h1>{i}</h1>' in page
                        print(f'visit={i} delay={delay}s elapsed={elapsed:.3f}s')
                    finally: server.shutdown()
                app.db.close()
            finally:
                proc.terminate()
                proc.wait(timeout=8)
if __name__=='__main__': run()
