# Lab 2: Networking

**Idea:** pods come and go and their addresses change. A Service is a stable name
and address for whichever pods match its labels.

Needs the `web` deployment from lab 1.

## 1. Services and DNS

```
kubectl expose deployment web --port=80
kubectl get service web
kubectl get endpointslices -l kubernetes.io/service-name=web
kubectl run client --image=registry.k8s.io/e2e-test-images/agnhost:2.53 --command -- sleep infinity
kubectl exec client -- curl -s -m 5 http://web | head -4
kubectl exec client -- cat /etc/resolv.conf
```

**Explain it:** why does the short name `web` work?

<details><summary>Answer</summary>

The `search` line in resolv.conf tries `web.lab.svc.cluster.local` for you. From
another namespace you'd need `web.lab`.
</details>

Scale to zero with `kubectl scale deployment web --replicas=0`. Look at the
endpoints, try the curl again, then scale back to 3.

## 2. Reach it from your network

```
kubectl apply -f - <<YAML
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web
spec:
  parentRefs:
    - name: lan
      namespace: gateway
  hostnames: [lab.teddiursa.net]
  rules:
    - backendRefs:
        - name: web
          port: 80
YAML
curl -s -H 'Host: lab.teddiursa.net' http://192.168.65.120 | head -4
```

The Gateway picks the app by hostname. That's how one address serves every site.
To use it in a browser you'd also add the name to nginx.

## 3. Network policy

By default every pod can talk to every other pod. Open Hubble with the `lab`
namespace selected, then block everything coming into `web`:

```
kubectl apply -f - <<YAML
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: web-in
spec:
  podSelector:
    matchLabels: {app: web}
  policyTypes: [Ingress]
YAML
kubectl exec client -- curl -s -m 5 http://web || echo blocked
```

Hubble shows the drops in red.

**Do it yourself:** change the policy so only pods labelled `role=frontend` get in
on port 80. Give `client` that label and prove it works.

<details><summary>Answer</summary>

Add under `spec`:

```yaml
  ingress:
    - from:
        - podSelector:
            matchLabels: {role: frontend}
      ports:
        - port: 80
```

Then `kubectl label pod client role=frontend`. Give it several seconds: Cilium has to
work out a new identity for the pod before the rule applies.
</details>

**Explain it:** does the page through the Gateway still work? Try it.

<details><summary>Answer</summary>

No. Gateway traffic doesn't come from a pod with that label, so it's blocked too.
Cilium gives it a special identity called `ingress`, which a normal NetworkPolicy
can't select. A `CiliumNetworkPolicy` with `fromEntities: [ingress]` can.
</details>

**Clean up:** `kubectl delete networkpolicy web-in; kubectl delete httproute web`
