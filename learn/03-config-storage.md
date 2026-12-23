# Lab 3: Config, health and storage

## 1. ConfigMaps and Secrets

```
kubectl create configmap app --from-literal=GREETING=hello
kubectl create secret generic app --from-literal=PASSWORD=hunter2
kubectl get secret app -o jsonpath='{.data.PASSWORD}' | base64 -d; echo
```

**Explain it:** is a Secret encrypted?

<details><summary>Answer</summary>

Base64 is only encoding. Anyone allowed to read the Secret can read the value.
Talos does encrypt Secrets inside etcd, but access control is what protects them.
That's also why this repo encrypts with SOPS before anything reaches git.
</details>

```
kubectl apply -f - <<YAML
apiVersion: v1
kind: Pod
metadata:
  name: config-demo
spec:
  containers:
    - name: app
      image: registry.k8s.io/e2e-test-images/agnhost:2.53
      command: [sleep, infinity]
      envFrom:
        - configMapRef: {name: app}
      volumeMounts:
        - {name: secret, mountPath: /secret, readOnly: true}
  volumes:
    - name: secret
      secret: {secretName: app}
YAML
kubectl wait --for=condition=Ready pod/config-demo --timeout=60s
kubectl exec config-demo -- sh -c 'echo $GREETING; cat /secret/PASSWORD'
```

**Do it yourself:** change both values with `kubectl edit`, wait about a minute, and
read them again. Which one changed?

<details><summary>Answer</summary>

Only the mounted file. Environment variables are fixed when the container starts.
(`kubectl edit secret` needs the base64 form: `echo -n newvalue | base64`.)
</details>

## 2. Probes

- **readiness** fails: the pod stops getting traffic but keeps running.
- **liveness** fails: the container is restarted.

A liveness probe that depends on a database restarts every healthy app when the
database blinks. Keep liveness simple.

## 3. Requests and limits

- **request**: what the scheduler reserves. Too high and pods won't fit.
- **limit**: the ceiling. Over the CPU limit you're slowed; over memory you're killed.

```
kubectl describe node k8s-1 | grep -A8 'Allocated resources'
```

## 4. Storage that outlives a pod

```
kubectl apply -f - <<YAML
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data
spec:
  accessModes: [ReadWriteOnce]
  resources: {requests: {storage: 1Gi}}
---
apiVersion: v1
kind: Pod
metadata:
  name: writer
spec:
  containers:
    - name: app
      image: registry.k8s.io/e2e-test-images/agnhost:2.53
      command: [sh, -c, "date >> /data/log; sleep infinity"]
      volumeMounts:
        - {name: data, mountPath: /data}
  volumes:
    - name: data
      persistentVolumeClaim: {claimName: data}
YAML
kubectl wait --for=condition=Ready pod/writer --timeout=120s
kubectl exec writer -- cat /data/log
kubectl get pvc,pv
kubectl -n longhorn-system get replicas.longhorn.io -o wide
```

**Do it yourself:** delete `writer`, create it again pinned to a different node with
`nodeName`, and show that the old line is still there. Moving takes about 25 seconds.

**Explain it:** what happens to the data if you delete the PVC?

<details><summary>Answer</summary>

It's deleted. The `longhorn` StorageClass has `reclaimPolicy: Delete`. Check with
`kubectl get storageclass`. `Retain` would keep the volume.
</details>

**Clean up:** `kubectl delete pod config-demo writer; kubectl delete pvc data`
