#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dir=/opt/a4-monitor
install -d -m700 "$dir"
cp -R monitoring/*.yml monitoring/dashboard monitoring/provisioning "$dir/"
read -rp 'Gmail sender and test inbox: ' sender
[[ $sender =~ ^[a-zA-Z0-9._+-]+@gmail\.com$ ]]
sed -i "s/TEST_EMAIL/$sender/g" "$dir/alertmanager.yml"
cd "$dir"
sed -i "s/MASTER_PRIVATE/$1/g;s/WORKER_PRIVATE/$2/g" prometheus.yml
chmod 644 *.yml dashboard/*.json provisioning/*/*.yml
chmod 755 dashboard provisioning provisioning/*
umask 077
if [[ ! -s gmail ]]; then
  read -rsp "Fresh Gmail app password for $sender: " pass
  echo
  pass=${pass// /}
  [[ ${#pass} == 16 ]]
  printf %s "$pass" >gmail
  unset pass
fi
[[ -s admin ]] || openssl rand -hex 24 >admin
[[ -s viewer ]] || openssl rand -hex 16 >viewer
chown 65534:65534 gmail
chown 472:472 admin
chmod 400 admin gmail viewer
docker compose config -q
docker compose run --rm --no-deps --entrypoint /bin/promtool prometheus check config /etc/prometheus/prometheus.yml
docker compose run --rm --no-deps --entrypoint /bin/amtool alertmanager check-config /etc/alertmanager/alertmanager.yml
docker compose up -d --force-recreate
python3 - <<'PY'
import base64,json,time,urllib.request as u
from pathlib import Path
def call(path,payload=None,login='admin'):
    token=base64.b64encode((login+':'+Path(login).read_text().strip()).encode()).decode()
    req=u.Request('http://127.0.0.1:3000/api/'+path, data=json.dumps(payload).encode() if payload else None,headers={'Authorization':'Basic '+token,'Content-Type':'application/json'})
    with u.urlopen(req,timeout=6) as r: return json.load(r)
for _ in range(45):
    try: call('health'); break
    except OSError: time.sleep(2)
if not any(x['login']=='viewer' for x in call('org/users')):
    call('admin/users',dict(name='Assignment 4 viewer',login='viewer',email='viewer@example.invalid',password=Path('viewer').read_text().strip()))
assert any(x['login']=='viewer' and x['role']=='Viewer' for x in call('org/users'))
for _ in range(30):
    try:
        dashboard=call('dashboards/uid/a4cluster',login='viewer')['dashboard']
        assert len(dashboard['panels']) >= 6
        print(dashboard['title'])
        break
    except OSError:
        time.sleep(2)
else:
    raise SystemExit("Dashboard missing or viewer access denied")
PY
docker compose ps
