#!/bin/bash
set -euo pipefail
cd /opt/a4-monitor
case "${1:-}" in
  test) target=$(awk '/^  smtp_from:/ {print $2}' alertmanager.yml) ;;
  evaluation) read -rp 'Evaluation inbox: ' target ;;
  *) echo "Select test or evaluation"; exit 2 ;;
esac
[[ $target =~ ^[a-zA-Z0-9._+-]+@gmail\.com$ ]]
curl -fsS http://127.0.0.1:9090/api/v1/alerts | python3 -c 'import sys,json; assert not json.load(sys.stdin)["data"]["alerts"], "Wait for all alerts to clear first"'
cp alertmanager.yml alertmanager.previous
sed -i "s/^      - to:.*/      - to: $target/" alertmanager.yml
if ! docker compose run --rm --no-deps --entrypoint /bin/amtool alertmanager check-config /etc/alertmanager/alertmanager.yml; then
  mv alertmanager.previous alertmanager.yml
  exit 1
fi
docker compose up -d --force-recreate alertmanager
curl --retry 12 --retry-connrefused --retry-delay 2 -fsS http://127.0.0.1:9093/-/ready
echo "Receiver is $target"
