# Collector least privilege

**Date:** 2026-11-28
**Ticket:** [CUST-1200](https://linear.app/miggo/issue/CUST-1200/telstra-minimum-required-permissions)
**Status:** approved in chat
**Scope:** `charts/miggo`, the collector only: its Role, its container security defaults, its init script and one
volume mount. The runtime, watch and scanner follow in their own PRs.

## Goal

The collector holds only the Kubernetes permissions its components use, and its containers run with the
restricted pod-security settings: no capabilities, no privilege escalation, read-only root filesystem, the
runtime's default seccomp profile.

## What the collector uses

- `k8s_leader_elector`: get, create and update of one Lease, `<fullname>-collector` (client-go `leaselock`).
- `k8s_cluster` receiver, limited to the release namespace: list and watch through informers on pods, services,
  replicationcontrollers, resourcequotas, daemonsets, deployments, replicasets, statefulsets, jobs, cronjobs and
  horizontalpodautoscalers (contrib v0.165.1 `receiver/k8sclusterreceiver/watcher.go`). It never calls get. If a
  kind is forbidden its cache never syncs and the leader exits after about 10 minutes.
- `k8s_observer` (only with `pprof.port`): list and watch of pods in the release namespace.
- No collector component reads or writes configmaps or secrets. The init script only calls the auth URL.

The hardened chart ran on k3s (Ubuntu 24.04, containerd 2.3, AppArmor) with the same output as the current chart:
same watch records, same 93 collector metric names including `k8s_cluster`, no forbidden or read-only errors.

## Decisions

| Decision | Choice |
|---|---|
| Lease access | `create`, plus `get` and `update` on `resourceNames: [<fullname>-collector]` (RBAC can't scope create by name) |
| apps, batch, autoscaling | `resources: ["*"]`, `list` and `watch`: new `k8s_cluster` kinds keep working, nothing secret lives there |
| core group | every namespaced kind except `secrets` and `configmaps`, `list` and `watch` |
| `get` | only on the lease |
| configmaps rule | removed |
| container security (init and main) | adds `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem: true`, `capabilities.drop: [ALL]`, `seccompProfile: RuntimeDefault` to `miggoCollector.securityContext` |
| init script temp file | created next to the output, in the shared `/etc/collector` emptyDir, so the final `mv` is a rename |
| main container config mount | only `config.yaml` from the emptyDir, `subPath` and `readOnly: true`; `/etc/collector` itself is then part of the read-only root filesystem |
| unchanged | `fsGroup: 65532`, `runAsUser`/`runAsGroup` 65532, service-account token on both containers, priority class |

## Approaches

RBAC:

- **Wildcard groups plus an explicit core list** (chosen). Additions to `k8s_cluster` in apps, batch or autoscaling
  need no chart change, and secrets and configmaps stay out of reach.
- **Exactly the 11 kinds in use.** The narrowest grant, but every collector upgrade that adds a kind needs a chart
  change, and a missed one crash-loops the leader.
- **`*` with `list`/`watch` in all five groups.** No maintenance, but `list` returns whole objects, so the collector
  could still read every secret and configmap in the namespace: the access key, the mTLS key, pull secrets, Helm
  release secrets and `miggo-values-rendered`. RBAC has no deny rules to carve them out.

Writable path for the init script:

- **Temp file next to the output in `/etc/collector`** (chosen). No new writable mount, and the final `mv` is an
  atomic rename within one filesystem.
- **An emptyDir mounted at `/tmp`.** Works, but adds a writable volume and keeps a copy across two volumes.

## Linux sensor

Unaffected. It doesn't run `collector-init-script.sh`: `miggo-sensor run collector` renders the config into
`/run/miggo-collector/config.yaml`, and `miggo-collector.service` already runs with an empty
`CapabilityBoundingSet`, `NoNewPrivileges=yes`, `ProtectSystem=strict` and `PrivateTmp=yes`.

## Implementation

- `charts/miggo/templates/miggo-collector/role.yaml`: the rules above.
- `charts/miggo/values.yaml`: the four keys added to `miggoCollector.securityContext`.
- `charts/miggo/files/collector-init-script.sh`: `mktemp "${CONFIG_OUTPUT_PATH}.XXXXXX"`.
- `charts/miggo/templates/miggo-collector/deployment.yaml`: the main container mounts `config.yaml` from the
  emptyDir with `subPath` and `readOnly: true`, instead of the whole directory. A read-only directory mount does
  not work: the runtime then can't create the mountpoints of the files nested under it
  (`heartbeat-debug.yaml`, `diagnostic-pprof.yaml`, `mtls/`), and the pod fails with "read-only file system".
  With the file mount, those mountpoints are created in the image's `/etc/collector` before the root filesystem
  turns read-only, so no path changes.
- `charts/miggo/README.md.gotmpl`: the collector line in "Pod Security Context". `README.md` regenerated with
  helm-docs.
- `charts/miggo/examples/default/rendered/`: regenerated with `make generate-examples` under Helm 4.2.0.

## Tests

- `tests/security-context/test.yaml`: the collector test also asserts the four new keys on both containers.
- `tests/collector-rbac/test.yaml` (new):
  - the Role's rules equal the decided set, with the lease name following the release fullname;
  - no rule names `secrets` or `configmaps`, and no rule other than the lease one grants `get`;
  - no Role is rendered with the collector disabled.
- `tests/collector-rbac/test.yaml`: the main container mounts only `config.yaml`, read-only, and the init container
  mounts `/etc/collector` writable; the init script's temp file sits next to the output.
- After merge, on real clusters: arm64 and amd64; Ubuntu with AppArmor, Bottlerocket with SELinux, AL2023; the
  DaemonSet default, a 2-replica Deployment with a leader kill, `pprof.port: 0` and mTLS; a collector-only release
  in a PodSecurity `restricted` namespace. Each run longer than the 10-minute sync timeout, output compared with
  the current chart, plus negative `kubectl auth can-i` checks.

## Out of scope

- The runtime, watch and scanner.
- OpenShift: the explicit `runAsUser: 65532` already needs an SCC such as `nonroot-v2`.
- Mounting the service-account token only into the main container.
