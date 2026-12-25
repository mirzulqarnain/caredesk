#!/bin/bash
set -euo pipefail
k() { kubectl -n a4 "$@"; }
watch_state() { date -u; k get hpa; k get pods -o wide; }
replicas() { k get deployment web -o jsonpath='{.status.readyReplicas}'; }
watch_state
[[ $(replicas) == 1 ]]
k run a4-load --restart=Never --image=busybox:1.36 --command -- sh -c 'for i in 1 2 3 4 5 6; do (while true; do wget -qO /dev/null http://web/ || sleep 1; done) & done; wait'
cleanup() { k delete pod a4-load --ignore-not-found --wait=false; }
trap cleanup EXIT
for i in {1..24}; do sleep 10; watch_state; if [[ $(replicas) -gt 1 ]]; then break; fi; done
[[ $(replicas) -gt 1 ]] || { echo 'No scale-up observed'; exit 1; }
sleep 60
watch_state
cleanup
trap - EXIT
for i in {1..36}; do sleep 10; watch_state; [[ $(replicas) == 1 ]] && exit 0; done
echo 'Scale-down pending'; exit 1
