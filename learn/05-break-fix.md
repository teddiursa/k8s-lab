# Lab 5: Fix the broken apps

Eight small apps, each with one mistake. This is the closest thing to the real job,
and to the CKA exam, where troubleshooting is the biggest section.

```
kubectl apply -n lab -f learn/broken/
./learn/check.sh
```

**Rules**

- Work out the cause from the cluster *before* opening the YAML files.
- Fix them live with `kubectl edit`, `kubectl set` or `kubectl create`.
- Say the cause out loud in one sentence before you fix it.
- Don't delete the network policy in number seven. Fix it.

Some pods will refuse an edit to the live pod. Edit the Deployment instead.

To start again: `kubectl delete -n lab -f learn/broken/; kubectl delete -n lab configmap four-settings`

**Targets:** first try, no time limit. After that, all eight in 15 minutes.

## Hints

<details><summary>one</summary>What does the pod's STATUS say? What exactly was it trying to download?</details>
<details><summary>two</summary>The pod is healthy. Does the Service have any endpoints?</details>
<details><summary>three</summary>Running but 0/1 ready. Read the events, then check which port the app logs.</details>
<details><summary>four</summary>The container was never created. `describe` names what is missing.</details>
<details><summary>five</summary>Pending means the scheduler couldn't place it. The events say why.</details>
<details><summary>six</summary>Watch the RESTARTS column. Who is killing it, and why?</details>
<details><summary>seven</summary>The Service and pod are both fine. Look at the drops in Hubble. Which port is the traffic really arriving on?</details>
<details><summary>eight</summary>The Service has an endpoint. Compare its port with the port the app listens on.</details>

## Answers

<details><summary>Show all the answers</summary>

| App | Cause | Fix |
|---|---|---|
| one | Image tag doesn't exist | `kubectl set image deployment/one app=registry.k8s.io/e2e-test-images/agnhost:2.53` |
| two | Service selector is misspelled | `kubectl set selector service/two app=two` |
| three | Readiness probe checks 8081, the app uses 8080 | Edit the probe's port |
| four | ConfigMap `four-settings` is missing | `kubectl create configmap four-settings --from-literal=A=b` |
| five | Requests 32 CPUs, more than any node has | `kubectl set resources deployment/five --requests=cpu=50m` |
| six | Liveness probe checks port 9090, the app uses 8080, so it's killed repeatedly | Change the probe's port to 8080 |
| seven | Policy allows port 80, but policies apply to the pod's port, 8080 | Change the policy's port to 8080 |
| eight | Service sends to port 80, the app listens on 8080 | Change `targetPort` to 8080 |

</details>

## Make it harder

Ask Claude Code: *"Break something in the lab namespace without telling me what,
then mark my diagnosis."*
