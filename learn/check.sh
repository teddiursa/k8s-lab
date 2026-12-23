#!/usr/bin/env bash
# Marks lab 5. An app passes when its Service answers from another pod and the
# app hasn't restarted in the last 20 seconds.
set -uo pipefail
NS=lab
export KUBECONFIG="${KUBECONFIG:-$HOME/.config/k8s-lab/kubeconfig}"
k() { kubectl -n "$NS" "$@"; }
if ! k get pod checker >/dev/null 2>&1; then
  k run checker --labels=role=checker --image=registry.k8s.io/e2e-test-images/agnhost:2.53 \
    --command -- sleep infinity >/dev/null 2>&1
fi
k wait --for=condition=Ready pod/checker --timeout=90s >/dev/null || { echo "The checker pod didn't start."; exit 1; }
settled() {
  k get pods -l "app=$1" -o json | python3 -c '
import datetime, json, sys
now = datetime.datetime.now(datetime.timezone.utc)
pods = [p for p in json.load(sys.stdin)["items"] if "deletionTimestamp" not in p["metadata"]]
def ok(p):
    c = (p["status"].get("containerStatuses") or [{}])[0]
    t = c.get("state", {}).get("running", {}).get("startedAt")
    if not c.get("ready") or not t: return False
    return c["restartCount"] == 0 or (now - datetime.datetime.fromisoformat(t.replace("Z", "+00:00"))).seconds > 20
sys.exit(0 if pods and all(map(ok, pods)) else 1)'
}
pass=0
for app in one two three four five six seven eight; do
  if k exec checker -- curl -sf -m 3 "http://$app/hostname" >/dev/null 2>&1 && settled "$app"; then
    echo "PASS  $app"; pass=$((pass + 1))
  else
    echo "fail  $app"
  fi
done
echo "$pass of 8 fixed"
[ $pass = 8 ]
