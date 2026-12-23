# Lab 4: Access and GitOps

## 1. RBAC

A **Role** lists allowed actions. A **RoleBinding** gives it to someone.

```
kubectl create serviceaccount viewer
kubectl create role pod-reader --verb=get,list,watch --resource=pods
kubectl create rolebinding viewer-reads --role=pod-reader --serviceaccount=lab:viewer
kubectl auth can-i list pods --as=system:serviceaccount:lab:viewer
kubectl auth can-i delete pods --as=system:serviceaccount:lab:viewer
kubectl auth can-i list pods -n kube-system --as=system:serviceaccount:lab:viewer
```

**Explain it:** the last one says no. What would you use instead to allow it everywhere?

<details><summary>Answer</summary>

A ClusterRole with a ClusterRoleBinding. A Role only counts in its own namespace.
</details>

**Do it yourself:** let `viewer` read pod logs too. (Logs are a separate resource.)

<details><summary>Answer</summary>

`kubectl create role log-reader --verb=get --resource=pods/log`, then bind it the
same way.
</details>

## 2. Watch Argo CD undo you

```
kubectl -n homepage scale deployment homepage --replicas=3
kubectl -n homepage get pods -w
```

The extra pods disappear within seconds, because git says 1.

**Explain it:** what's the right way to run two copies?

<details><summary>Answer</summary>

Change `replicas` in `platform/homepage/homepage.yaml`, commit and push. Then git
holds the reason, the date and an easy way back.
</details>

**Do it yourself:** do exactly that. Argo CD checks git about every three minutes,
or press Refresh in its UI. Then undo it with `git revert`.

## 3. Add an app of your own

Copy the pattern: make `platform/hello/` with a Deployment, Service and HTTPRoute,
then `apps/hello.yaml` modelled on `apps/homepage.yaml`. Push and watch it appear.
To remove it, delete both and push. Then check whether the app's pods really went
away, and work out why. The comment in `bootstrap/root.yaml` helps.

## 4. Follow a secret

```
kubectl -n homepage get sopssecret,secret
```

Trace it: encrypted file in git, Argo CD applies a `SopsSecret`, the operator
decrypts it with a key only the cluster has, and a normal `Secret` appears.

**Clean up:** `kubectl delete rolebinding viewer-reads; kubectl delete role pod-reader; kubectl delete sa viewer`
