#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
master=$(kubectl get node a4-master -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}')
worker=$(kubectl get node a4-worker -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}')
[[ -n "$master" && -n "$worker" && "$master" != "$worker" ]]
test "$(kubectl get nodes -o name | wc -l)" = 2
kubectl wait --for=condition=Ready node --all --timeout=120s
kubectl label node a4-worker assignment4=worker --overwrite
kubectl get namespace a4 >/dev/null 2>&1 || kubectl create namespace a4
if ! kubectl -n a4 get secret db-auth >/dev/null 2>&1; then
  secret_file=$(mktemp)
  trap 'rm -f "$secret_file"' EXIT
  printf 'DB_PASSWORD=%s\n' "$(openssl rand -hex 24)" >"$secret_file"
  kubectl -n a4 create secret generic db-auth --from-env-file="$secret_file"
  rm -f "$secret_file"
  trap - EXIT
fi
install -d -m755 /opt/a4-release
install -m644 Dockerfile app.py /opt/a4-release/
docker build -t zulmir/assignment4-web:initial .
docker push zulmir/assignment4-web:initial
kubectl -n a4 apply -f k8s/
kubectl apply -f infra/jenkins-rbac.yaml
kubectl -n a4 rollout status deployment/database --timeout=180s
kubectl -n a4 rollout status deployment/web --timeout=180s
kubectl -n a4 get deploy,svc,pvc,hpa,pod -o wide
# Short-lived credentials. Refresh before the evaluation if more than 7 days away.
umask 077
cfg=$(mktemp)
trap 'rm -f "$cfg"' EXIT
printf 'apiVersion: v1\nkind: Config\n' >"$cfg"
kubectl config --kubeconfig="$cfg" set-cluster assignment4 --server=https://127.0.0.1:6443 --certificate-authority=/var/lib/rancher/k3s/server/tls/server-ca.crt --embed-certs=true
kubectl config --kubeconfig="$cfg" set-credentials rollout --token="$(kubectl -n a4 create token a4-rollout --duration=168h)"
kubectl config --kubeconfig="$cfg" set-context assignment4 --cluster=assignment4 --user=rollout --namespace=a4
kubectl config --kubeconfig="$cfg" use-context assignment4
install -o jenkins -g jenkins -m600 "$cfg" /var/lib/jenkins/a4.kubeconfig
sudo -u jenkins /usr/local/bin/kubectl --kubeconfig=/var/lib/jenkins/a4.kubeconfig auth can-i patch deployment/web -n a4
curl -fsS "http://$master:30080/" | grep 'Pulseboard'
bash infra/monitor.sh "$master" "$worker"
