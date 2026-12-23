# Lab 6: Break the cluster

Clean reboots are easy. This is a power cut. The cluster is disposable, so enjoy it.

## 1. Predict first

Write down your guesses:

- How long until Kubernetes notices the node is gone?
- How long until its pods run somewhere else?
- Does the API keep working? What if a second node dies?

## 2. Pull the plug

```
kubectl get pods -A -o wide | grep -E 'grafana|homepage'
kubectl get nodes -w
```

In Proxmox, choose the VM running Grafana (620, 621 or 622) and pick **Stop**, not
Shutdown. In a second terminal, watch `kubectl get pods -A -o wide -w`.

<details><summary>What to expect</summary>

- After about 40 seconds the node turns `NotReady`.
- Pods stay listed as Running for about 5 minutes more. That's the default
  toleration, so a short network blip doesn't move everything.
- Then they're recreated elsewhere. Grafana takes longer because its volume has to
  be released from the dead node first.
- The API keeps working: 2 of 3 etcd members is still a majority. Lose a second and
  it stops, because 1 of 3 isn't.
</details>

## 3. Look at the damage, then recover

```
talosctl -n 192.168.65.20,192.168.65.21,192.168.65.22 etcd status
kubectl -n longhorn-system get volumes.longhorn.io
```

A volume shows `degraded` while one of its two copies is missing. Start the VM again
and watch Longhorn rebuild it.

If a volume sits in `detaching` for minutes, restart the Longhorn manager on that
node: `kubectl -n longhorn-system delete pod -l app=longhorn-manager --field-selector spec.nodeName=NODE`

## 4. Planned maintenance, done properly

```
kubectl drain k8s-2 --ignore-daemonsets --delete-emptydir-data
kubectl get pods -A -o wide | grep k8s-2
kubectl uncordon k8s-2
```

**Explain it:** why are some pods still on k8s-2 after the drain?

<details><summary>Answer</summary>

DaemonSet pods (Cilium, Longhorn, node-exporter) belong on every node, and static
pods (the API server and friends) are run by the kubelet itself.
</details>
