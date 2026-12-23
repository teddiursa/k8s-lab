# k8s-lab

A three-node Kubernetes cluster on Proxmox, built from code.

| Layer | Tool | Status |
|---|---|---|
| VMs and cluster bootstrap | Terraform, Talos Linux | running |
| Networking | Cilium (no kube-proxy), Gateway API CRDs | running |
| GitOps | Argo CD, managing itself and Cilium | running |
| LAN access | Cilium load balancer IPs and Gateway API | running |
| Secrets | SOPS + age, decrypted by an operator in the cluster | running |
| Storage | Longhorn, two copies on separate data disks | running |
| Monitoring | Prometheus and Grafana, with Cilium and Hubble dashboards | running |
| Apps | [homepage](https://gethomepage.dev) | running |

All three nodes are control planes that also run workloads. That gives a real
etcd quorum to practise on, but they share one physical host, so this is not
high availability.

## Day to day

The cluster is only on when it's needed, and doesn't start with the host:

```
./cluster.sh up       # start, and wait until everything is ready (about 5 minutes)
./cluster.sh status
./cluster.sh down     # clean shutdown
```

Only run Terraform while the cluster is up, or it will start the VMs itself.

[`learn/`](learn/) has hands-on Kubernetes labs written for this cluster.

## Proxmox access

Terraform uses an API token whose VM rights cover a single resource pool, so
it cannot see or change any other guest on the host. Put the credentials in a
file outside the repo:

```
export PROXMOX_VE_ENDPOINT='https://pve.example:8006/'
export PROXMOX_VE_API_TOKEN='user@pve!token=...'
```

## Usage

```
cd terraform
cp terraform.tfvars.example terraform.tfvars   # then edit
terraform init
terraform plan -out=stage1.tfplan
terraform apply stage1.tfplan
```

Save the client configs somewhere private:

```
terraform output -raw talosconfig > ~/.config/k8s-lab/talosconfig
terraform output -raw kubeconfig > ~/.config/k8s-lab/kubeconfig
export TALOSCONFIG=~/.config/k8s-lab/talosconfig KUBECONFIG=~/.config/k8s-lab/kubeconfig
```

Nodes stay `NotReady` until Cilium is installed:

```
kubectl apply --server-side -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.6.3/standard-install.yaml
helm install cilium cilium --repo https://helm.cilium.io --version 1.20.6 \
  -n kube-system -f platform/cilium/values.yaml
```

Then hand the cluster to Argo CD:

```
helm install argocd argo-cd --repo https://argoproj.github.io/argo-helm --version 10.20.13 \
  -n argocd --create-namespace -f platform/argocd/values.yaml
kubectl apply -f bootstrap/root.yaml
```

From here on, changes go through git. `bootstrap/root.yaml` watches `apps/`, and
each file there is one Argo CD Application, with its chart values in `platform/`.

The UI is at `argocd.teddiursa.net` through the Gateway (`platform/gateway/`). If that
is down, reach it at http://localhost:8080 (user `admin`):

```
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
kubectl -n argocd port-forward svc/argocd-server 8080:80
```

## Secrets

Files named `*.sops.yaml` are encrypted to the public key in `.sops.yaml`. Edit one
with `sops <file>`. The private key lives in `~/.config/sops/age/keys.txt` and is
given to the cluster once, before the operator starts:

```
kubectl create namespace sops-operator
kubectl -n sops-operator create secret generic age-key --from-file=keys.txt=$HOME/.config/sops/age/keys.txt
```

## State

Terraform state contains the cluster's private keys. It is gitignored; keep a
backup somewhere private.
