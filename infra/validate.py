"""Run from the repository root with PyYAML and promql-parser."""
import json, yaml, subprocess, promql_parser
from pathlib import Path
def read(path):
    return yaml.safe_load(Path(path).read_text())
for path in list(Path('.').rglob('*.yml')) + list(Path('.').rglob('*.yaml')):
    list(yaml.safe_load_all(path.read_text()))
for script in Path('infra').glob('*.sh'):
    subprocess.run(['bash','-n',str(script)],check=True)
manifests = [read(p) for p in Path("k8s").glob("*.yaml")]
items = {(d['kind'],d['metadata']['name']):d['spec'] for d in manifests}
for name, port in [('web',30080),('database',30379)]:
    svc=items['Service',name]
    pod=items['Deployment',name]['template']
    assert svc['type']=='NodePort' and svc['ports'][0]['nodePort']==port
    assert svc['selector']==pod['metadata']['labels']
    assert svc['ports'][0]['targetPort']==pod['spec']['containers'][0]['ports'][0]['containerPort']
assert items['Deployment','web']['template']['spec']['containers'][0]['resources']['requests']['cpu']
assert items['HorizontalPodAutoscaler','web-hpa']['scaleTargetRef']['name']=='web'
assert items['Deployment','database']['template']['spec']['volumes'][0]['persistentVolumeClaim']['claimName']=='redis-data'
assert ('PersistentVolumeClaim','redis-data') in items
group=read('monitoring/alerts.yml')['groups'][0]
assert group['name']=='webapp-alerts'
assert {r['alert']:r['for'] for r in group['rules']}==dict(NodeDown='1m',HighCPUUsage='2m',DatabaseDown='1m',HighPageResponseTime='2m')
dashboard=json.loads(Path('monitoring/dashboard/cluster.json').read_text())
assert dashboard['title']=='SP23-BAI-023 Cluster Monitoring'
assert len(dashboard['panels'])==6 and dashboard['panels'][4]['type']=='stat'
queries=[r["expr"] for r in group["rules"]]+[t['expr'] for p in dashboard["panels"] for t in p["targets"]]
for query in queries: promql_parser.parse(query)
assert 0 <= float(Path('RESPONSE_DELAY').read_text()) <= 5
print('YAML, shell syntax, services, storage, scaling, dashboard and alert checks passed')
print(len(queries),'PromQL expressions parsed')
