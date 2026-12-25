"""Run on the master after at least two successful scrapes."""
import json, sys, time
from urllib.request import urlopen
from urllib.parse import urlencode

def get(path):
    with urlopen("http://127.0.0.1:9090/api/v1/" + path, timeout=12) as response:
        data = json.load(response)
    assert data["status"] == "success"
    return data["data"]

def query(expr):
    return get("query?" + urlencode({"query":expr}))["result"]

for expr, n in [('up{job="node"}', 2), ('probe_success{job="database"}', 1),
                ('probe_success{job="homepage"}', 1)]:
    result = query(expr)
    print(expr, [(row["metric"]["instance"], row["value"][1]) for row in result])
    assert len(result) == n and all(float(row["value"][1]) == 1 for row in result)
rules = {r["name"]: r for g in get("rules")["groups"] if g["name"] == "webapp-alerts" for r in g["rules"]}
for name in ("NodeDown","DatabaseDown","HighCPUUsage","HighPageResponseTime"):
    assert rules[name]["health"] == "ok"
    print(name, rules[name]["state"])
assert get("alertmanagers")["activeAlertmanagers"]
with open("monitoring/dashboard/cluster.json") as stream:
    for panel in json.load(stream)["panels"]:
        for target in panel["targets"]:
            rows = query(target["expr"])
            print(panel["title"], len(rows), "series")
            assert len(rows) >= (1 if panel["id"] >= 5 else 2)
if len(sys.argv) > 1:
    start = time.monotonic()
    with urlopen(sys.argv[1], timeout=10) as page:
        html = page.read().decode()
    print("HTTP elapsed", round(time.monotonic()-start, 3))
    assert "Pulseboard" in html and "Redis" in html
