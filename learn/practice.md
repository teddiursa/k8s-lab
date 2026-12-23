# Interview and exam practice

Answer out loud before opening each one.

<details><summary>What happens when you run <code>kubectl apply</code> on a Deployment?</summary>

The API server authenticates you, checks permission, runs admission and validation,
and stores the object in etcd. The Deployment controller creates a ReplicaSet, which
creates pods. The scheduler picks a node for each. The kubelet there pulls the image
and starts it, and Cilium gives it an address.
</details>

<details><summary>Why three control plane nodes and not two?</summary>

etcd needs a majority. With three you can lose one. With two you can lose none, so
two is no safer than one.
</details>

<details><summary>Readiness or liveness: what's the difference?</summary>

Failing readiness stops traffic. Failing liveness restarts the container.
</details>

<details><summary>A pod is stuck in Pending. What do you check?</summary>

`describe` events. Usually not enough CPU or memory requested, a taint, a node
selector that matches nothing, or a volume that can't be attached.
</details>

<details><summary>And CrashLoopBackOff?</summary>

`kubectl logs --previous`, then the exit code in `describe`. 137 often means it was
killed for memory. Also check for a bad liveness probe.
</details>

<details><summary>A Service doesn't answer. Walk through it.</summary>

Is the pod ready? Do the EndpointSlices list it? Is the selector right? Is targetPort
right? Does DNS resolve? Is a network policy blocking it?
</details>

<details><summary>Deployment, StatefulSet or DaemonSet?</summary>

Deployment for interchangeable pods. StatefulSet when each needs a fixed name and its
own storage, like Prometheus here. DaemonSet for one per node, like Cilium.
</details>

<details><summary>What does GitOps give you?</summary>

Git is the record of what should run. Changes are reviewed, drift is corrected, and
rolling back is a `git revert`.
</details>

<details><summary>Why Cilium instead of kube-proxy?</summary>

It handles Services with eBPF in the kernel instead of long lists of firewall rules,
and adds network policy and traffic visibility through Hubble.
</details>

## Talking about this project

Be ready for "is it highly available?" The honest answer is a good one: *"The control
plane survives losing a node, and I tested that. But all three nodes are VMs on one
host, so the host is a single point of failure."*

Good stories from building it, all true:

- Talos kept running kube-proxy after I removed its config, because leaving it out
  means "use the default". I had to disable it explicitly.
- A Longhorn volume got stuck detaching. The process had stopped, but the manager
  held an outdated record. Restarting that manager fixed it.
- Homepage's config was full of plain-text passwords. I moved it to a public repo by
  encrypting it with SOPS, and checked that no private value leaked.

Claude Code did much of the building with you, so rebuild parts yourself until you can
explain each one without notes.

## If you want the certificate

The CKA is a two-hour, hands-on exam. Check the
[current curriculum](https://github.com/cncf/curriculum) before you book.

| Area | Weight | Practise with |
|---|---|---|
| Troubleshooting | 30% | Labs 5 and 6 |
| Cluster architecture, install, config | 25% | Lab 4, plus kubeadm below |
| Services and networking | 20% | Lab 2 |
| Workloads and scheduling | 15% | Labs 1 and 3 |
| Storage | 10% | Lab 3 |

**The gap:** this cluster can't teach you `kubeadm`, because Talos replaces it and
has no SSH. Build one small kubeadm cluster on plain Ubuntu or Debian VMs too.

During the exam you may use [kubernetes.io/docs](https://kubernetes.io/docs/), so get
used to finding things there.
