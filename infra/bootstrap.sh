#!/bin/bash
# From a trusted Bash terminal after stack creation.
set -euo pipefail
cd "$(dirname "$0")/.."
key=${1:?path to key}
master=${2:?master public IP}
worker=${3:?worker public IP}
[[ $master != "$worker" && $master =~ ^[0-9.]+$ && $worker =~ ^[0-9.]+$ && -f $key ]]
[[ $(cat RESPONSE_DELAY) == 0 ]]
remote() { local host=$1; shift; ssh -o IdentitiesOnly=yes -i "$key" "ubuntu@$host" "$@"; }
for host in "$master" "$worker"; do
  remote "$host" 'cloud-init status --wait && mkdir -p ~/a4'
  tar -cf - Dockerfile .dockerignore app.py RESPONSE_DELAY Jenkinsfile k8s/*.yaml infra/*.sh infra/*.py infra/*.yaml monitoring/*.yml monitoring/dashboard/*.json monitoring/provisioning/*/*.yml |
    remote "$host" 'cd ~/a4 && tar -xf -'
done
private=$(remote "$master" "hostname -I | awk '{print \$1}'")
[[ $private =~ ^[0-9.]+$ ]]
remote "$master" "cd ~/a4 && sudo bash infra/node.sh master $private"
remote "$master" 'sudo cat /var/lib/rancher/k3s/server/node-token' |
  remote "$worker" "cd ~/a4 && sudo bash infra/node.sh worker $private"
remote "$master" 'for i in {1..60}; do sudo kubectl get node a4-worker >/dev/null 2>&1 && exit 0; sleep 3; done; exit 1'
ssh -t -i "$key" -o IdentitiesOnly=yes "ubuntu@$master" 'set -e; cd ~/a4; sudo docker login -u zulmir; trap "sudo docker logout" EXIT; sudo bash infra/deploy.sh'
