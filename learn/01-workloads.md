# Lab 1: Workloads

**Idea:** you never tell Kubernetes *how* to do something. You declare what should
exist, and controllers keep working until reality matches.

## 1. A pod has no safety net

```
kubectl run solo --image=registry.k8s.io/e2e-test-images/agnhost:2.53 -- netexec --http-port=8080
kubectl get pod solo -o wide
kubectl delete pod solo
kubectl get pods
```

It's gone for good. Nothing was watching it.

## 2. A Deployment does

```
kubectl create deployment web --image=nginx:1.28 --replicas=3
kubectl get deployment,replicaset,pods -o wide
kubectl delete pod -l app=web --wait=false
kubectl get pods -w          # Ctrl-C to stop
```

**Explain it:** which object made the new pods, the Deployment or the ReplicaSet?

<details><summary>Answer</summary>

The ReplicaSet. The Deployment manages ReplicaSets, and each ReplicaSet keeps a
number of identical pods alive. `kubectl describe pod` shows it under "Controlled By".
</details>

## 3. Roll out, break it, roll back

```
kubectl set image deployment/web nginx=nginx:1.29
kubectl rollout status deployment/web
kubectl get replicasets
kubectl set image deployment/web nginx=nginx:does-not-exist
kubectl get pods
```

**Explain it:** the new version can't start. Is the site down?

<details><summary>Answer</summary>

No. A rolling update only removes old pods as new ones become ready. The bad pod
never does, so all the old ones keep running.
</details>

```
kubectl rollout history deployment/web
kubectl rollout undo deployment/web
kubectl rollout status deployment/web
```

## 4. Write YAML the fast way

Never start from a blank file:

```
kubectl create deployment api --image=nginx:1.29 --dry-run=client -o yaml > /tmp/api.yaml
```

**Do it yourself:** edit that file so it has 2 replicas and requests 50m CPU and
32Mi memory. Apply it, then check with `kubectl describe pod -l app=api`.

<details><summary>Answer</summary>

Set `replicas: 2`, and replace `resources: {}` with:

```yaml
        resources:
          requests:
            cpu: 50m
            memory: 32Mi
```

Then `kubectl apply -f /tmp/api.yaml`.
</details>

## 5. Spread pods out

`kubectl get pods -l app=web -o wide` shows which nodes they landed on. The
scheduler usually spreads them but doesn't promise to. Look up
`kubectl explain deployment.spec.template.spec.topologySpreadConstraints` and make
it a rule.

**Clean up:** `kubectl delete deployment api`. Keep `web` for lab 2.
