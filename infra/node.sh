#!/bin/bash
set -euo pipefail
role=${1:?master or worker}
master=${2:?server private IPv4}
private=$(hostname -I | awk '{print $1}')
if [[ $role == worker ]]; then
  read -rs -p 'K3s join token: ' K3S_TOKEN
  [[ -n $K3S_TOKEN ]]
  echo
fi
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y curl ca-certificates prometheus-node-exporter
printf 'ARGS="--web.listen-address=%s:9100"\n' "$private" >/etc/default/prometheus-node-exporter
systemctl enable prometheus-node-exporter
systemctl restart prometheus-node-exporter
curl -fsSL https://get.k3s.io -o /root/a4-k3s-install
if [[ $role == worker ]]; then
  export K3S_TOKEN K3S_URL="https://$master:6443"
  sh /root/a4-k3s-install agent --node-name a4-worker --node-ip "$private"
  exit
fi
[[ $role == master && $master == "$private" ]]
apt-get install -y docker.io docker-compose-v2 git nginx-light openjdk-21-jre-headless
systemctl enable --now docker
sh /root/a4-k3s-install server --node-name a4-master --node-ip "$master" --disable traefik --disable servicelb
curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key -o /etc/apt/keyrings/jenkins.asc
echo 'deb [signed-by=/etc/apt/keyrings/jenkins.asc] https://pkg.jenkins.io/debian-stable binary/' >/etc/apt/sources.list.d/jenkins.list
apt-get update -q
apt-get install -y jenkins
usermod -aG docker jenkins
systemctl enable jenkins
systemctl restart jenkins
cat >/etc/nginx/sites-available/a4-hook <<'EOF'
server {
    listen 8088;
    location = /github-webhook/ {
        limit_except POST { deny all; }
        proxy_set_header Host $host;
        proxy_pass http://127.0.0.1:8080;
    }
    location / { return 404; }
}
EOF
ln -sf /etc/nginx/sites-available/a4-hook /etc/nginx/sites-enabled/a4-hook
nginx -t && systemctl reload nginx
kubectl get nodes
