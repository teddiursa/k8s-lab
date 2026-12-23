# Learn Kubernetes on this cluster

Hands-on labs for this exact cluster. Type the commands rather than pasting them,
and guess the result before you press Enter.

## Before you start

```
./cluster.sh up
export KUBECONFIG=~/.config/k8s-lab/kubeconfig TALOSCONFIG=~/.config/k8s-lab/talosconfig
alias k=kubectl
source <(kubectl completion bash); complete -o default -F __start_kubectl k
kubectl create namespace lab
kubectl label namespace lab pod-security.kubernetes.io/warn=baseline   # less noise
kubectl config set-context --current --namespace=lab
```

The labs use a `lab` namespace that Argo CD doesn't manage, so nothing undoes your
changes. Start over at any time with `kubectl delete namespace lab`. When you're
done, switch back with `kubectl config set-context --current --namespace=default`
and run `./cluster.sh down`.

## Order

| # | Lab | You learn |
|---|---|---|
| 1 | [Workloads](01-workloads.md) | Pods, Deployments, rollouts, rollbacks |
| 2 | [Networking](02-networking.md) | Services, DNS, Gateway API, network policy |
| 3 | [Config, health and storage](03-config-storage.md) | ConfigMaps, Secrets, probes, limits, volumes |
| 4 | [Access and GitOps](04-access-gitops.md) | RBAC, Argo CD, encrypted secrets |
| 5 | [Fix the broken apps](05-break-fix.md) | Troubleshooting, with a script that marks your work |
| 6 | [Break the cluster](06-node-failure.md) | What really happens when a node dies |
| - | [Interview and exam practice](practice.md) | Questions with hidden answers |

Lab 5 is the most useful one. Repeat it until you can finish without hints.

## The loop that solves most problems

1. `kubectl get pods -o wide`: what state is it in, and where?
2. `kubectl describe pod NAME`: read the **Events** at the bottom.
3. `kubectl logs NAME` (add `--previous` if it restarted): what did the app say?
4. `kubectl get endpointslices`: does the Service have any pods behind it?
5. `kubectl get events --sort-by=.lastTimestamp`: what else just happened?

`kubectl explain deployment.spec.strategy` documents any field without a browser.

## How the pieces of this cluster fit

```
browser -> nginx (HTTPS) -> 192.168.65.120 -> Gateway -> HTTPRoute -> Service -> Pod
git push -> GitHub -> Argo CD -> cluster
```

| Question | Look at |
|---|---|
| How were the machines made? | `terraform/` |
| What is installed? | `apps/`, one file per app |
| How is each app configured? | `platform/` |
| How do secrets stay out of git? | `.sops.yaml`, `platform/homepage/config.sops.yaml` |
