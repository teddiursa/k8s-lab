#!/usr/bin/env bash
# Start, stop or check the lab cluster.
#   ./cluster.sh up | down | status
# The Proxmox token only sees the k8s-lab pool, so no other VM can be touched.
set -uo pipefail
CONF="${K8S_LAB_CONF:-$HOME/.config/k8s-lab}"
POOL=k8s-lab
export KUBECONFIG="$CONF/kubeconfig" TALOSCONFIG="$CONF/talosconfig"
# shellcheck disable=SC1091
source "$CONF/proxmox.env"

api() { # api METHOD PATH; the token goes in on stdin so it never shows in ps
  printf 'header = "Authorization: PVEAPIToken=%s"\n' "$PROXMOX_VE_API_TOKEN" |
    curl -fsSk -m 20 -K - -X "$1" "${PROXMOX_VE_ENDPOINT%/}/api2/json$2"
}
vms() { # one line per VM: id node status name
  api GET "/pools/$POOL" | python3 -c '
import json, sys
for m in sorted(json.load(sys.stdin)["data"]["members"], key=lambda m: m.get("vmid", 0)):
    if m["type"] == "qemu": print(m["vmid"], m["node"], m["status"], m["name"])'
}
need_vms() {
  VMS=$(vms) && [ -n "$VMS" ] || { echo "Can't list the VMs. Is Proxmox reachable?" >&2; exit 1; }
}
not_ready() { # prints whatever is not ready yet; $1 = only trust nodes seen since then
  # Fail fast while booting; kubectl alone would retry for a long time.
  kubectl get --raw /readyz --request-timeout=3s >/dev/null 2>&1 || { echo "API not answering"; return; }
  kubectl get nodes,leases,deploy,ds,sts -A -o json --request-timeout=8s 2>/dev/null | python3 -c '
import datetime, json, sys
since = float(sys.argv[1])
try: items = json.load(sys.stdin)["items"]
except ValueError: items = []
# On errors kubectl can return an empty list, which must not count as "all ready".
kinds = {o["kind"] for o in items}
if not {"Node", "Lease", "Deployment", "DaemonSet"} <= kinds: print("API not answering"); sys.exit()
seen = {}
for o in items:
    if o["kind"] == "Lease" and o["metadata"]["namespace"] == "kube-node-lease":
        t = datetime.datetime.fromisoformat(o["spec"]["renewTime"].replace("Z", "+00:00"))
        seen[o["metadata"]["name"]] = t.timestamp()
for o in items:
    k, n, s = o["kind"], o["metadata"]["name"], o.get("status", {})
    if k == "Node":
        ok = any(c["type"] == "Ready" and c["status"] == "True" for c in s["conditions"])
        if not ok or seen.get(n, 0) < since: print("node", n)
    elif k == "DaemonSet":
        if s.get("numberReady", 0) < s.get("desiredNumberScheduled", 1): print(n)
    elif k in ("Deployment", "StatefulSet"):
        if s.get("readyReplicas", 0) < o["spec"]["replicas"]: print(n)' "$1"
}

up() {
  need_vms; local start waiting good=0; start=$(date +%s)
  while read -r id node state name; do
    [ "$state" = running ] && { echo "$name is already running"; continue; }
    api POST "/nodes/$node/qemu/$id/status/start" >/dev/null && echo "starting $name" || exit 1
  done <<<"$VMS"
  # Records from before the shutdown look healthy at first, so want two good looks.
  while [ $(($(date +%s) - start)) -lt 600 ]; do
    waiting=$(not_ready "$start")
    if [ -z "$waiting" ]; then good=$((good + 1)); else good=0; fi
    [ $good -ge 2 ] && break
    [ -n "$waiting" ] && echo "$(($(date +%s) - start))s: waiting for $(echo "$waiting" | wc -l) ($(echo "$waiting" | head -3 | paste -sd, -))"
    sleep 8
  done
  [ $good -ge 2 ] || { echo "Not everything came up within 10 minutes. Try: ./cluster.sh status" >&2; exit 1; }
  # Clear records of pods that the shutdown ended.
  kubectl delete pods -A --field-selector=status.phase=Failed >/dev/null 2>&1
  echo "Cluster is up after $(($(date +%s) - start))s."
}

down() {
  need_vms; local start; start=$(date +%s)
  grep -q running <<<"$VMS" || { echo "Already off."; return; }
  # --force skips draining: with every node stopping, pods have nowhere to go.
  talosctl shutdown --force --wait=false >/dev/null 2>&1 || echo "Talos didn't confirm the request; still watching the VMs."
  while [ $(($(date +%s) - start)) -lt 240 ]; do
    need_vms; grep -q running <<<"$VMS" || { echo "Cluster is off after $(($(date +%s) - start))s."; return; }
    sleep 4
  done
  echo "Still running after 4 minutes; nothing was forced off:" >&2; echo "$VMS" >&2; exit 1
}

status() {
  need_vms; echo "$VMS" | awk '{print $4, $3}'
  grep -q running <<<"$VMS" || return 0
  local waiting; waiting=$(not_ready 0)
  if [ -z "$waiting" ]; then echo "Everything is ready."; else echo "Not ready:"; echo "$waiting"; fi
  kubectl -n argocd get applications 2>/dev/null
}

case "${1:-}" in
  up | down | status) "$1" ;;
  *) echo "usage: $0 up|down|status" >&2; exit 2 ;;
esac
