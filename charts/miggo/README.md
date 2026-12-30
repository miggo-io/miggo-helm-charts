# Miggo Helm Chart

![Version: 0.0.252](https://img.shields.io/badge/Version-0.0.252-informational?style=flat-square)  ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square)  ![AppVersion: v26.1229.2](https://img.shields.io/badge/AppVersion-v26.1229.2-informational?style=flat-square)

This Helm chart deploys Miggo's components, providing comprehensive monitoring, security, and observability capabilities for your Kubernetes clusters.

## Features

- **Miggo Watch**: Monitors Kubernetes resources and their changes
- **Miggo Scanner**: Software Bill of Materials analysis for container images
- **Miggo Runtime**: Runtime monitoring using eBPF technology
- **Miggo Collector**: Centralized telemetry data collection and export

## Prerequisites

- Kubernetes 1.23+
- Helm 3.9+
- Kernel 5.10+
- Access to Miggo's container registry
- A valid Miggo platform tenant ID and project ID

## Components

The chart deploys several components that work together:

### Miggo Watch

Monitors Kubernetes resources and tracks changes in your cluster's configuration. Provides insights into deployments, services, and other Kubernetes objects.

### Miggo Scanner

Analyzes container images to generate Software Bill of Materials (SBOM), identifying dependencies and potential security vulnerabilities.

### Miggo Runtime

Uses eBPF technology to monitor runtime behavior of containers and system calls, providing deep visibility into container activities.

### Miggo Collector

Collects telemetry data (metrics, traces, logs) using OpenTelemetry protocol and forwards it to Miggo's platform.

## Detections (Beta)

Detections correlate process executions observed in the kernel with profiler stack traces, so a finding shows **which application call path executed a payload** — not merely that a process ran.

Turn the capability on with a single value:

```yaml
config:
  enableDetections: true

miggoRuntime:
  enabled: true
```

Detections see web app processes and every process they start. To see all processes on the node, also set `miggoRuntime.enableWebAppProcessExecFiltering: false`; this raises runtime CPU on nodes that start many short-lived processes, such as build nodes.

This capability is in **beta**. The value is stable, but its behaviour and resource profile may change between chart versions.

## Deep tracing (Beta)

Deep tracing follows the HTTP, gRPC and database calls your applications make, without you having to change them. It uses OpenTelemetry eBPF Instrumentation (OBI). It is off by default, and nothing else in the chart changes until you turn it on:

```yaml
miggoDeepTracing:
  enabled: true
  captureHeaders: true
  captureBodies: false
  maxPayloadBytes: 8192
  sampleRatio: 0.25
  instrument:
    - k8s_namespace: shop
```

Headers that usually hold credentials are hidden; you can change the list in `redactHeaders`. Bodies and SQL text are sent as they are, so leave `captureBodies` and `captureSql` off if yours may contain secrets or personal data.

When you turn it on, every node the Runtime runs on gets one more pod. The pod is privileged and has its own service account, which can only list and watch pods, services and nodes. The Runtime also mounts `/sys/fs/bpf` from the node, unless you turn `profileCorrelation` off. No other component gets new permissions.

## Getting Started

### Add Helm Repository

```bash
helm repo add miggo-charts https://miggo-io.github.io/miggo-helm-charts
helm repo update
```

### Installation

1. Create a values file (e.g., `my-values.yaml`):

```yaml
miggo:
  clusterName: "your-cluster-name"

config:
  accessKey: "your-access-key"
```

1. Install the chart:

```bash
helm install miggo miggo-charts/miggo -f values.yaml --namespace miggo-space --create-namespace
```

## Configuration

The following table lists the configurable parameters of the miggo chart and their default values.

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| affinity | object | `{}` | Pod affinity settings for all pods |
| annotations | object | `{}` | Global annotations to add to all resources |
| config.accessKey | string | `""` | Access key for authentication (ignored when accessKeySecret is specified) |
| config.accessKeySecret | string | `""` | Name of the secret containing the access key. Leave empty to create default secrets based on config.accessKey |
| config.allowedNamespaces | string | `nil` | List of namespaces that are allowed to be processed If empty, all namespaces are included by default (before applying deniedNamespaces) Example: ["development", "staging", "production"] |
| config.apiUrl | string | `"https://api.miggo.io"` | OBSOLETE: no longer consumed. Sensor components no longer call the Miggo backend API directly (auth + attribution are handled by the SaaS collector via OAuth2/JWT). Kept for backward compatibility; setting it has no effect. |
| config.authUrl | string | `"https://auth.miggo.io"` | Base URL for the authentication service (Descope) |
| config.clientId | string | `"P2UjsJwOFdIeUAtW0pGTJ5SeJAlq"` | Client ID for authentication |
| config.collectorUrl | string | `"https://collector.miggo.io"` | Upstream URL where the in-cluster miggo-collector forwards OTel data. Takes precedence over the deprecated output.otlp.otlpEndpoint. |
| config.deniedNamespaces | string | `nil` | List of namespaces that should be excluded from processing Takes precedence over allowedNamespaces - if a namespace is both allowed and denied, it will be denied Example: ["test", "deprecated"] |
| config.enableDetections | bool | `false` | Enable the detections capability (Beta). Requires miggoRuntime.enabled. |
| config.includeSystemNamespaces | bool | `false` | When set to true, includes system namespaces like kube-system etc. When false (default), automatically adds system namespaces to deniedNamespaces It's recommended to keep this false unless you specifically need to operate on system namespaces |
| config.metrics.interval | string | `"60s"` | Interval for metrics collection |
| config.mtls | object | `{"enabled":false,"secret":{"create":false,"crt":"","key":"","name":""}}` | mTLS settings for communication from collector to Miggo |
| config.mtls.enabled | bool | `false` | Main enable switch (only applies when miggoCollector.enabled is true) |
| config.mtls.secret.create | bool | `false` | If true, chart creates the TLS secret from crt and key below. If false, set name to an existing Secret in the release namespace. |
| config.mtls.secret.crt | string | `""` | PEM encoded client TLS certificate |
| config.mtls.secret.key | string | `""` | PEM encoded client TLS key |
| config.mtls.secret.name | string | `""` | Name of the TLS Secret to create (when create is true and name is set) or to mount (required when create is false). |
| config.platform | string | `""` | The Kubernetes platform acronym. Allowed values are: - gke: Google Kubernetes Engine - openshift: Red Hat OpenShift/OCP |
| config.reportWorkloadContract | bool | `false` | Stamps workload contract versioning on the workload records the Watch, Scanner and Runtime send. |
| extraEnvs | list | `[]` | Additional environment variables for all containers |
| extraEnvsFrom | list | `[]` | Additional environment variables from sources for all containers |
| healthcheck.port | int | `6666` | Port number for health check endpoints |
| image | object | `{"pullPolicy":"IfNotPresent","registry":"registry.miggo.io"}` | Docker registry settings |
| image.pullPolicy | string | `"IfNotPresent"` | Image pull policy for all images |
| image.registry | string | `"registry.miggo.io"` | Registry host for all images |
| imagePullSecrets | list | `[]` |  |
| labels | object | `{}` | Global labels to add to all resources |
| miggo.clusterName | string | `"kubernetes-cluster"` | Name of the Kubernetes cluster |
| miggoCollector.accessKeyMountLocation | string | `"/etc/miggo-access-key"` | An internal locaiton to mount the access key file within the container |
| miggoCollector.annotations | object | `{}` | Component-specific annotations |
| miggoCollector.config.internalLogVerbosity | string | `"INFO"` | Telemetry log verbosity level (`INFO`, `DEBUG`, `WARN` or `ERROR`) |
| miggoCollector.config.logVerbosity | string | `"basic"` | Log verbosity level (`detailed`, `normal`, or `basic`) |
| miggoCollector.enabled | bool | `true` | Enable Collector component |
| miggoCollector.extraEnvs | list | `[]` | Additional environment variables |
| miggoCollector.extraEnvsFrom | list | `[]` | Additional environment variables from sources |
| miggoCollector.extraExporterNames | list | `[]` | Additional exporter names to add to pipelines |
| miggoCollector.extraExporters | object | `{}` | Additional exporter configurations |
| miggoCollector.extraExtensionNames | list | `[]` | Additional extension names to add to service |
| miggoCollector.extraExtensions | object | `{}` | Additional extension configurations |
| miggoCollector.extraPipelines | object | `{}` | Additional OTel collector pipelines, rendered verbatim under service.pipelines. Use this when you need a pipeline that is INDEPENDENT of the chart's primary pipelines (e.g. mirroring telemetry to a second tenant via a separate processor chain + exporter). The extras you wire in here (extensions / processors / exporters) should be declared via the corresponding `extra*` maps above; do NOT add them to the `*Names` lists unless you want them appended to the primary pipelines as well. Empty by default — the rendered config is byte-identical to the single-tenant baseline when unset. |
| miggoCollector.extraProcessorNames | list | `[]` | Additional processor names to add to pipelines |
| miggoCollector.extraProcessors | object | `{}` | Additional processor configurations |
| miggoCollector.image.fullPath | string | `nil` | Optional full image path override. If set, takes precedence over registry/repository/tag settings. Useful for local development with Minikube or when needing to specify a complete custom image path |
| miggoCollector.image.pullPolicy | string | `nil` | Image pull policy. Specifies when Kubernetes should pull the container image |
| miggoCollector.image.repository | string | `"miggo/miggo-collector"` | Image repository |
| miggoCollector.image.tag | string | `nil` | Image tag (defaults to Chart appVersion if not set) |
| miggoCollector.initContainers | list | `[]` | InitContainers to initialize the pod |
| miggoCollector.instancePerNode | bool | `true` | Run an instance per node |
| miggoCollector.labels | object | `{}` | Component-specific labels |
| miggoCollector.nodeSelector | object | `{"kubernetes.io/os":"linux"}` | Node selector for miggo-collector pods. Merged with global nodeSelector. |
| miggoCollector.podAnnotations | object | `{}` | Component-specific pod annotations |
| miggoCollector.podLabels | object | `{}` | Component-specific pod labels |
| miggoCollector.podSecurityContext.fsGroup | int | `65532` |  |
| miggoCollector.priorityClassName | string | `""` | Priority class name (defaults to global priorityClassName or system-node-critical) |
| miggoCollector.probes.failureThreshold | string | `""` | Override global probes.failureThreshold for miggo-collector |
| miggoCollector.probes.timeoutSeconds | string | `""` | Override global probes.timeoutSeconds for miggo-collector |
| miggoCollector.replicas | int | `1` | Number of replicas to run (relevant only if instancePerNode: false). Each one reports the state of all the sensor's pods, so with more than one those metrics arrive once per replica. |
| miggoCollector.resources | object | `{"requests":{"ephemeral-storage":"256Mi"}}` | Resource requirements. CPU and memory left unset depend on instancePerNode: a Collector on every node requests 10m and 64Mi, limited to 150m and 64Mi; a single one requests 50m and 200Mi, limited to 500m and 512Mi. The memory limiter and GOMEMLIMIT follow the memory limit. |
| miggoCollector.securityContext.allowPrivilegeEscalation | bool | `false` |  |
| miggoCollector.securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| miggoCollector.securityContext.readOnlyRootFilesystem | bool | `true` |  |
| miggoCollector.securityContext.runAsGroup | int | `65532` |  |
| miggoCollector.securityContext.runAsNonRoot | bool | `true` |  |
| miggoCollector.securityContext.runAsUser | int | `65532` |  |
| miggoCollector.securityContext.seccompProfile.type | string | `"RuntimeDefault"` |  |
| miggoCollector.service.annotations | object | `{}` | Service annotations |
| miggoCollector.service.labels | object | `{}` | Service labels |
| miggoCollector.service.ports | list | `[{"name":"http","port":4318,"protocol":"TCP","targetPort":4318},{"name":"grpc","port":4317,"protocol":"TCP","targetPort":4317}]` | Service ports |
| miggoCollector.service.type | string | `"ClusterIP"` | Service type |
| miggoCollector.useGOMEMLIMIT | bool | `true` | When enabled, the chart will set the GOMEMLIMIT env var to 50% of the configured resources.limits.memory. If no resources.limits.memory are defined then enabling does nothing. It is HIGHLY recommend to enable this setting and set a value for resources.limits.memory. |
| miggoCollector.volumeMounts | list | `[]` | Additional volume mounts |
| miggoCollector.volumes | list | `[]` | Additional volumes |
| miggoDeepTracing.captureBodies | bool | `false` | Include JSON request and response bodies in the traces. They are sent as they are, including any passwords or personal data in them. To hide parts of a body, add rules under `config`. |
| miggoDeepTracing.captureHeaders | bool | `false` | Include request and response headers in the traces. |
| miggoDeepTracing.captureSql | bool | `false` | Include the text of SQL queries in the traces. It is sent as it is, including any values written into the query. |
| miggoDeepTracing.config | object | `{}` | Any other OBI v1 setting. These win over the ones the chart sets. |
| miggoDeepTracing.contextPropagation | bool | `true` | Add a traceparent header to outgoing requests, so a request that passes through several services shows up as one trace. For this, the pod runs on the node's network. |
| miggoDeepTracing.enabled | bool | `false` | Trace the HTTP, gRPC and database calls your applications make, without changing them. This runs OpenTelemetry eBPF Instrumentation (OBI) as an extra pod on every node the Runtime runs on, and needs miggoCollector.enabled. The settings below do nothing until you turn this on. |
| miggoDeepTracing.extraEnvs | list | `[]` | Additional environment variables |
| miggoDeepTracing.image.fullPath | string | `nil` | Optional full image path override. If set, takes precedence over repository/tag. |
| miggoDeepTracing.image.pullPolicy | string | `nil` | Image pull policy. Specifies when Kubernetes should pull the container image |
| miggoDeepTracing.image.repository | string | `"ghcr.io/open-telemetry/opentelemetry-ebpf-instrumentation/ebpf-instrument"` | Image repository. Public image; NOT prefixed with the global image.registry. |
| miggoDeepTracing.image.tag | string | `"v1.0.1"` | Image tag |
| miggoDeepTracing.instrument | list | `[]` | Which applications to trace, written as OBI `discovery.instrument` entries. If empty, it traces the namespaces in config.allowedNamespaces, or all of them if that is empty too. It never traces config.deniedNamespaces or the sensor's own namespace. |
| miggoDeepTracing.maxPayloadBytes | int | `8192` | How many bytes of each request and response to read when capturing headers or bodies. Anything past that is cut off. The maximum is 262144. |
| miggoDeepTracing.pprofPort | int | `0` | Port that serves OBI's own pprof profiles, for debugging. 0 turns it off. With contextPropagation on, anyone who can reach the node can open this port, so turn it off again when you are done. |
| miggoDeepTracing.priorityClassName | string | `""` | Priority class name (defaults to global priorityClassName or system-node-critical) |
| miggoDeepTracing.profileCorrelation | bool | `true` | Link the Runtime's profiles to the traces they belong to. Needs miggoRuntime.enabled. |
| miggoDeepTracing.redactHeaders | list | `["authorization","proxy-authorization","cookie","set-cookie","*api-key*","*token*","*secret*"]` | Headers to hide when captureHeaders is on. Their values show up as `***`. |
| miggoDeepTracing.resources.limits.cpu | string | `"500m"` |  |
| miggoDeepTracing.resources.limits.memory | string | `"1Gi"` |  |
| miggoDeepTracing.resources.requests.cpu | string | `"50m"` |  |
| miggoDeepTracing.resources.requests.memory | string | `"256Mi"` |  |
| miggoDeepTracing.sampleRatio | float | `1` | How many of the traces to keep, from 0 (none) to 1 (all). 0.25 keeps a quarter. |
| miggoDeepTracing.securityContext.privileged | bool | `true` |  |
| miggoRuntime.affinity | object | `{}` | Affinity settings for the miggo-runtime DaemonSet. Global affinity specified in .Values.affinity will be merged with this configuration. |
| miggoRuntime.cgroupRegistryCleanInterval | string | `"1h"` | Interval between sweeps to remove cgroups whose paths no longer exist on the filesystem |
| miggoRuntime.cgroupRegistrySyncInterval | string | `"1m"` | Interval between full cgroup state syncs from the Runtime to the Profiler |
| miggoRuntime.enableFileAccessTracing | bool | `false` | Enable tracing file access. |
| miggoRuntime.enableNetworkTracing | bool | `false` | Enable tracing network connections. |
| miggoRuntime.enableWebAppProcessDetection | bool | `true` | Enable web app process detection. |
| miggoRuntime.enableWebAppProcessExecFiltering | bool | `true` | Report exec, fork and connect events only from web app processes and their children. |
| miggoRuntime.enabled | bool | `false` | Install eBPF agent on each cluster node to provide package-level reachability analysis and other runtime insights. |
| miggoRuntime.extraEnvs | list | `[]` | Additional environment variables |
| miggoRuntime.extraEnvsFrom | list | `[]` | Additional environment variables from sources |
| miggoRuntime.fluentbit.enabled | bool | `true` | Install fluent-bit on each cluster node to forward the profiler logs to the Collector |
| miggoRuntime.fluentbit.image.fullPath | string | `nil` | Optional full image path override. If set, takes precedence over repository/tag. |
| miggoRuntime.fluentbit.image.pullPolicy | string | `nil` | Image pull policy. Specifies when Kubernetes should pull the container image |
| miggoRuntime.fluentbit.image.repository | string | `"fluent/fluent-bit"` | Image repository for fluent-bit. Public Docker Hub image; NOT prefixed with the global image.registry. |
| miggoRuntime.fluentbit.image.tag | string | `"5.0"` | Image tag for fluent-bit. Pinned to 5.0 (floating patch within 5.0.x) for stability; bump deliberately. |
| miggoRuntime.fluentbit.resources.limits.cpu | string | `"100m"` |  |
| miggoRuntime.fluentbit.resources.limits.memory | string | `"100Mi"` |  |
| miggoRuntime.fluentbit.resources.requests.cpu | string | `"50m"` |  |
| miggoRuntime.fluentbit.resources.requests.memory | string | `"50Mi"` |  |
| miggoRuntime.hostIPC | bool | `false` | Use the host's ipc namespace. |
| miggoRuntime.hostPID | bool | `true` | Use the host's pid namespace. |
| miggoRuntime.image.fullPath | string | `nil` | Optional full image path override. If set, takes precedence over registry/repository/tag settings. Useful for local development with Minikube or when needing to specify a complete custom image path |
| miggoRuntime.image.pullPolicy | string | `nil` | Image pull policy. Specifies when Kubernetes should pull the container image |
| miggoRuntime.image.repository | string | `"miggo/miggo-runtime"` | Image repository |
| miggoRuntime.image.tag | string | `nil` | Image tag (defaults to Chart appVersion if not set) |
| miggoRuntime.kubernetesClusterDomain | string | `""` | Kubernetes cluster domain |
| miggoRuntime.nodeSelector | object | `{"kubernetes.io/os":"linux"}` | Node selector settings |
| miggoRuntime.podSecurityContext.runAsGroup | int | `0` |  |
| miggoRuntime.podSecurityContext.runAsUser | int | `0` |  |
| miggoRuntime.priorityClassName | string | `""` | Priority class name (defaults to global priorityClassName or system-node-critical) |
| miggoRuntime.probes.failureThreshold | string | `""` | Override global probes.failureThreshold for miggo-runtime |
| miggoRuntime.probes.timeoutSeconds | string | `""` | Override global probes.timeoutSeconds for miggo-runtime |
| miggoRuntime.profiler.dotnet.peCacheSize | string | `nil` | Max entries in the PE info LRU cache (MIGGO_DOTNET_PE_CACHE_SIZE). Leave empty to use the profiler default. |
| miggoRuntime.profiler.dotnet.peCacheTTL | string | `nil` | TTL for entries in the PE info LRU cache (MIGGO_DOTNET_PE_CACHE_TTL), e.g. "5m". Leave empty to use the profiler default. |
| miggoRuntime.profiler.dotnet.stringsCacheTTL | string | `nil` | TTL for entries in the PE strings LRU cache (MIGGO_DOTNET_STRINGS_CACHE_TTL), e.g. "10m". Leave empty to use the profiler default. |
| miggoRuntime.profiler.enableNamespaceFiltering | bool | `true` | Enables namespace-based filtering for the profiler. When enabled, the profiler applies allowedNamespaces and deniedNamespaces configuration to selectively collect profiles based on Kubernetes namespace membership. Note: This feature only works on cgroupv2 systems. |
| miggoRuntime.profiler.enabled | bool | `true` | Has no effect. The profiler runs inside miggo-runtime, so profiling runs whenever miggoRuntime.enabled is true. Kept so existing values files stay valid. |
| miggoRuntime.profiler.enabledTracers | list | `["perl","php","python","hotspot","v8","go"]` | Specifies which tracers should be enabled in the profiler. The following tracers are currently supported: `perl`, `php`, `python`, `hotspot`, `ruby`, `v8`, `dotnet`, `go`, `labels` |
| miggoRuntime.profiler.image.fullPath | string | `nil` | Optional full image path override. If set, takes precedence over registry/repository/tag settings. Useful for local development with Minikube or when needing to specify a complete custom image path |
| miggoRuntime.profiler.image.pullPolicy | string | `nil` | Image pull policy. Specifies when Kubernetes should pull the container image |
| miggoRuntime.profiler.image.repository | string | `"miggo/miggo-profiler"` | Image repository |
| miggoRuntime.profiler.image.tag | string | `nil` | Image tag (defaults to Chart appVersion if not set) |
| miggoRuntime.profiler.monitorInterval | string | `"5s"` | Set the monitor interval in seconds. |
| miggoRuntime.profiler.probabilisticInterval | string | `"1m0s"` | Time interval for which probabilistic profiling will be enabled or disabled. |
| miggoRuntime.profiler.probabilisticThreshold | int | `100` | If set to a value between 1 and 99 will enable probabilistic profiling: every probabilistic-interval a random number between 0 and 99 is chosen. If the given probabilistic-threshold is greater than this random number, the agent will collect profiles from this system for the duration of the interval. |
| miggoRuntime.profiler.reporterInterval | string | `"5s"` | Set the reporter's interval in seconds. |
| miggoRuntime.profiler.resources.limits.cpu | string | `"500m"` |  |
| miggoRuntime.profiler.resources.limits.memory | string | `"512Mi"` |  |
| miggoRuntime.profiler.resources.requests.cpu | string | `"200m"` |  |
| miggoRuntime.profiler.resources.requests.memory | string | `"512Mi"` |  |
| miggoRuntime.profiler.samplesPerSecond | int | `20` | Set the frequency (in Hz) of stack trace sampling. |
| miggoRuntime.profiler.securityContext | object | `{}` | Has no effect: the profiler runs inside miggo-runtime, under miggoRuntime.securityContext. |
| miggoRuntime.profiler.useGOMEMLIMIT | bool | `true` | When enabled, the chart will set the GOMEMLIMIT env var to 80% of the configured resources.limits.memory. If no resources.limits.memory are defined then enabling does nothing. It is HIGHLY recommend to enable this setting and set a value for resources.limits.memory. |
| miggoRuntime.resources.limits.cpu | string | `"500m"` |  |
| miggoRuntime.resources.limits.memory | string | `"256Mi"` |  |
| miggoRuntime.resources.requests.cpu | string | `"100m"` |  |
| miggoRuntime.resources.requests.memory | string | `"256Mi"` |  |
| miggoRuntime.securityContext.allowPrivilegeEscalation | bool | `false` |  |
| miggoRuntime.securityContext.appArmorProfile.type | string | `"Unconfined"` |  |
| miggoRuntime.securityContext.capabilities.add[0] | string | `"BPF"` |  |
| miggoRuntime.securityContext.capabilities.add[1] | string | `"PERFMON"` |  |
| miggoRuntime.securityContext.capabilities.add[2] | string | `"SYS_PTRACE"` |  |
| miggoRuntime.securityContext.capabilities.add[3] | string | `"SYSLOG"` |  |
| miggoRuntime.securityContext.capabilities.add[4] | string | `"CHECKPOINT_RESTORE"` |  |
| miggoRuntime.securityContext.capabilities.add[5] | string | `"SYS_RESOURCE"` |  |
| miggoRuntime.securityContext.capabilities.add[6] | string | `"SYS_ADMIN"` |  |
| miggoRuntime.securityContext.capabilities.add[7] | string | `"DAC_READ_SEARCH"` |  |
| miggoRuntime.securityContext.capabilities.add[8] | string | `"IPC_LOCK"` |  |
| miggoRuntime.securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| miggoRuntime.securityContext.privileged | bool | `false` |  |
| miggoRuntime.securityContext.readOnlyRootFilesystem | bool | `true` |  |
| miggoRuntime.securityContext.seLinuxOptions.type | string | `"spc_t"` |  |
| miggoRuntime.securityContext.seccompProfile.type | string | `"RuntimeDefault"` |  |
| miggoRuntime.shield.config | object | `{}` | The `config:` body of the MiggoShield document, passed through verbatim (the chart adds only the kind/version envelope), so keys are the sensor's own snake_case and policy can be copied from its docs unchanged. Empty ships no policy and arms nothing. Requires the `python` and `hotspot` tracers, and `php` for a php section. |
| miggoRuntime.tolerations | list | `[]` | Tolerations for the miggo-runtime DaemonSet and, when miggoCollector.instancePerNode is true, for the Collector's: the Runtime sends only to the Collector on its node. Merged with the global tolerations in .Values.tolerations. |
| miggoRuntime.useGOMEMLIMIT | bool | `true` | When enabled, the chart will set the GOMEMLIMIT env var to 80% of the configured resources.limits.memory. If no resources.limits.memory are defined then enabling does nothing. It is HIGHLY recommend to enable this setting and set a value for resources.limits.memory. |
| miggoRuntime.volumeMounts | list | `[]` | Additional volume mounts for all containers |
| miggoRuntime.volumes | list | `[]` |  |
| miggoScanner.annotations | object | `{}` | Component-specific annotations |
| miggoScanner.config.cache.cleanupInterval | string | `"15m"` | How often to scan and remove stale cache entries (0 to disable) |
| miggoScanner.config.cache.configMap.enabled | bool | `true` | Enable persisted ConfigMap based cache |
| miggoScanner.config.cache.configMap.name | string | `""` | Name of the ConfigMap (generated if not set) |
| miggoScanner.config.cache.flushInterval | string | `"168h"` | Max age of a cache entry before it is removed (0 to disable) |
| miggoScanner.config.cache.maxEntries | int | `10000` | Maximum number of entries in cache |
| miggoScanner.config.disableCompression | bool | `false` | Disable compression for data transfer |
| miggoScanner.config.queueSize | int | `10000` | Max limit of the processing queue |
| miggoScanner.enabled | bool | `true` | Enable Miggo Scanner component |
| miggoScanner.extraEnvs | list | `[]` | Additional environment variables |
| miggoScanner.extraEnvsFrom | list | `[]` | Additional environment variables from sources |
| miggoScanner.image.fullPath | string | `nil` | Optional full image path override. If set, takes precedence over registry/repository/tag settings. Useful for local development with Minikube or when needing to specify a complete custom image path |
| miggoScanner.image.pullPolicy | string | `nil` | Image pull policy. Specifies when Kubernetes should pull the container image |
| miggoScanner.image.repository | string | `"miggo/miggo-scanner"` | Image repository |
| miggoScanner.image.tag | string | `nil` | Image tag (defaults to Chart appVersion if not set) |
| miggoScanner.imagePullSecretScanning | object | `{"enabled":true}` | pod in its logs. |
| miggoScanner.labels | object | `{}` | Component-specific labels |
| miggoScanner.nodeSelector | object | `{"kubernetes.io/os":"linux"}` | Node selector for miggo-scanner pods. Merged with global nodeSelector. |
| miggoScanner.podAnnotations | object | `{}` | Component-specific pod annotations |
| miggoScanner.podLabels | object | `{}` | Component-specific pod labels |
| miggoScanner.podSecurityContext | object | `{}` |  |
| miggoScanner.probes.failureThreshold | string | `""` | Override global probes.failureThreshold for miggo-scanner |
| miggoScanner.probes.timeoutSeconds | string | `""` | Override global probes.timeoutSeconds for miggo-scanner |
| miggoScanner.registryCredentials | object | `{"secretName":""}` | falling back to imagePullSecrets-derived and anonymous auth. |
| miggoScanner.resources.limits.cpu | string | `"3000m"` |  |
| miggoScanner.resources.limits.memory | string | `"4Gi"` |  |
| miggoScanner.resources.requests.cpu | string | `"1000m"` |  |
| miggoScanner.resources.requests.ephemeral-storage | string | `"7Gi"` |  |
| miggoScanner.resources.requests.memory | string | `"2Gi"` |  |
| miggoScanner.securityContext.allowPrivilegeEscalation | bool | `false` |  |
| miggoScanner.securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| miggoScanner.securityContext.readOnlyRootFilesystem | bool | `true` |  |
| miggoScanner.securityContext.runAsGroup | int | `65532` |  |
| miggoScanner.securityContext.runAsNonRoot | bool | `true` |  |
| miggoScanner.securityContext.runAsUser | int | `65532` |  |
| miggoScanner.securityContext.seccompProfile.type | string | `"RuntimeDefault"` |  |
| miggoScanner.serviceAccount.annotations | object | `{}` | Annotations to add to the chart-created ServiceAccount. Ignored when name is set (pre-existing SA). |
| miggoScanner.serviceAccount.name | string | `""` | Name of a pre-existing ServiceAccount to use. When empty (default), the chart creates its own ServiceAccount. When set, the chart skips creation and uses this name — for when your IaC (e.g. Terraform + IRSA / EKS Pod Identity) owns the ServiceAccount lifecycle. |
| miggoScanner.useGOMEMLIMIT | bool | `true` | When enabled, the chart will set the GOMEMLIMIT env var to 80% of the configured resources.limits.memory. If no resources.limits.memory are defined then enabling does nothing. It is HIGHLY recommend to enable this setting and set a value for resources.limits.memory. |
| miggoScanner.volumeMounts | list | `[]` | Additional volume mounts |
| miggoScanner.volumes | list | `[]` | Additional volumes |
| miggoWatch.annotations | object | `{}` | Component-specific annotations |
| miggoWatch.config.disableCompression | bool | `false` | Disable compression for data transfer |
| miggoWatch.config.exclude | string | `"pod,replica-set,job,persistent-volume,persistent-volume-claim,service-account,network-policy"` | Exclude those components from the report (comma separated list of persistent-volume-claim daemon-set stateful-set ingress ingress-class http-route network-policy namespace service-account persistent-volume cron-job node deployment job replica-set gateway-class pod service) |
| miggoWatch.config.imageTrackerInterval | string | `"1h"` | Interval for sending a snapshot of cluster images |
| miggoWatch.config.interval | string | `"1h"` | Interval for scanning Kubernetes resources |
| miggoWatch.enabled | bool | `true` | Enable Miggo Watch component |
| miggoWatch.extraEnvs | list | `[]` | Additional environment variables |
| miggoWatch.extraEnvsFrom | list | `[]` | Additional environment variables from sources |
| miggoWatch.image.fullPath | string | `nil` | Optional full image path override. If set, takes precedence over registry/repository/tag settings. Useful for local development with Minikube or when needing to specify a complete custom image path |
| miggoWatch.image.pullPolicy | string | `nil` | Image pull policy. Specifies when Kubernetes should pull the container image |
| miggoWatch.image.repository | string | `"miggo/miggo-watch"` | Image repository |
| miggoWatch.image.tag | string | `nil` | Image tag (defaults to Chart appVersion if not set) |
| miggoWatch.labels | object | `{}` | Component-specific labels |
| miggoWatch.nodeSelector | object | `{"kubernetes.io/os":"linux"}` | Node selector for miggo-watch pods. Merged with global nodeSelector. |
| miggoWatch.podAnnotations | object | `{}` | Component-specific pod annotations |
| miggoWatch.podLabels | object | `{}` | Component-specific pod labels |
| miggoWatch.podSecurityContext | object | `{}` |  |
| miggoWatch.probes.failureThreshold | string | `""` | Override global probes.failureThreshold for miggo-watch |
| miggoWatch.probes.timeoutSeconds | string | `""` | Override global probes.timeoutSeconds for miggo-watch |
| miggoWatch.resources.limits.cpu | string | `"100m"` |  |
| miggoWatch.resources.limits.memory | string | `"256Mi"` |  |
| miggoWatch.resources.requests.cpu | string | `"10m"` |  |
| miggoWatch.resources.requests.memory | string | `"256Mi"` |  |
| miggoWatch.securityContext.allowPrivilegeEscalation | bool | `false` |  |
| miggoWatch.securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| miggoWatch.securityContext.readOnlyRootFilesystem | bool | `true` |  |
| miggoWatch.securityContext.runAsGroup | int | `65532` |  |
| miggoWatch.securityContext.runAsNonRoot | bool | `true` |  |
| miggoWatch.securityContext.runAsUser | int | `65532` |  |
| miggoWatch.securityContext.seccompProfile.type | string | `"RuntimeDefault"` |  |
| miggoWatch.useGOMEMLIMIT | bool | `true` | When enabled, the chart will set the GOMEMLIMIT env var to 80% of the configured resources.limits.memory. If no resources.limits.memory are defined then enabling does nothing. It is HIGHLY recommend to enable this setting and set a value for resources.limits.memory. |
| miggoWatch.volumeMounts | list | `[]` | Additional volume mounts |
| miggoWatch.volumes | list | `[]` | Additional volumes |
| namespaceOverride | string | `""` | Override the namespace where resources are deployed. If not set, uses Release.Namespace |
| nodeSelector | object | `{}` | Node selector for all pods |
| output.api.apiEndpoint | string | `""` | OBSOLETE: no longer consumed. |
| output.api.enabled | bool | `true` | OBSOLETE: no longer consumed. |
| output.otlp.otlpEndpoint | string | `""` | Deprecated. Use config.collectorUrl instead. Consulted only as a fallback when config.collectorUrl is unset, for backward compatibility. |
| output.otlp.tlsSkipVerify | bool | `false` | Skip TLS verification |
| output.stdout | bool | `false` | Enable stdout logging (for debugging) |
| podAnnotations | object | `{}` | Pod annotations to add to all pods |
| podLabels | object | `{}` | Pod labels to add to all pods |
| pprof.cpu.enabled | bool | `false` | Enable CPU profile scraping by the Collector's diagnostic pipeline |
| pprof.cpu.interval | string | `"1m"` | How often to trigger a CPU profile collection |
| pprof.cpu.period | int | `10` | Duration of each blocking CPU profile collection in seconds (passed as ?seconds=N to the pprof HTTP endpoint). Must be an integer. |
| pprof.memory.enabled | bool | `true` | Enable heap profile scraping by the Collector's diagnostic pipeline |
| pprof.memory.interval | string | `"1m"` | How often to collect a heap snapshot |
| pprof.port | int | `6050` | Port to expose pprof HTTP endpoints on for Scanner, Watch, Runtime and Collector. 0 disables pprof entirely. |
| pprof.profilerPort | int | `6051` | Separate pprof port for the Profiler sidecar container, which shares the Runtime pod's network namespace and therefore cannot reuse pprof.port. 0 disables profiler pprof. |
| priorityClassName | string | `""` | Priority class name for all pods |
| probes.failureThreshold | int | `5` | Failure threshold for liveness and readiness probes across all components |
| probes.timeoutSeconds | int | `10` | Timeout seconds for liveness and readiness probes across all components |
| serviceAccount.annotations | object | `{}` | Annotations to add to the service account |
| serviceAccount.automount | bool | `true` | Automatically mount API credentials for the service account |
| serviceAccount.name | string | `""` | Name of the service account. If not set, a name is generated |
| tolerations | list | `[]` | Tolerations for all pods |
| volumeMounts | list | `[]` | Additional volume mounts for all containers |
| volumes | list | `[]` | Additional volumes for all pods |

## Examples

### Basic Installation

```yaml
miggo:
  tenantId: "tenant-123"
  projectId: "project-456"
  clusterName: "prod-cluster"

config:
  accessKey: "your-access-key"
```

### Configure Resource Limits

```yaml
miggoWatch:
  resources:
    limits:
      cpu: 1000m
      memory: 2Gi
    requests:
      cpu: 500m
      memory: 1Gi

miggoScanner:
  resources:
    limits:
      cpu: 4000m
      memory: 6Gi
    requests:
      cpu: 2000m
      memory: 3Gi
```

### Enable/Disable Components

```yaml
miggoWatch:
  enabled: true

miggoScanner:
  enabled: true

miggoRuntime:
  enabled: false

miggoCollector:
  enabled: true
```

### Override Namespace

By default, resources are deployed in the namespace specified during Helm installation. You can override this to deploy resources in a different namespace:

```yaml
# Deploy all resources to a specific namespace regardless of installation namespace
namespaceOverride: "miggo-custom"
```

Example usage:

```bash
# Install in 'default' namespace but deploy resources to 'miggo-custom'
helm install miggo miggo-charts/miggo -f values.yaml --set namespaceOverride=miggo-custom
```

## Upgrade

To upgrade the chart:

```bash
helm upgrade miggo miggo-charts/miggo -f values.yaml --namespace miggo-space
```

Watch's and scanner's RBAC objects are named `<release>-watch` and `<release>-scanner`. Upgrading from a chart that used the fixed names `miggo-watch-cluster-role`, `miggo-watch-cluster-rolebinding`, `miggo-scanner-cluster-role`, `miggo-scanner-cluster-binding`, `miggo-scanner-role` and `miggo-scanner-role-binding`, `helm upgrade` deletes the old objects after creating the new ones. Tools that render the chart and apply it without pruning, such as Argo CD with pruning off, leave the old objects behind; delete them by hand.

The runtime's ServiceAccount is `<serviceAccount.name>-runtime`, the name its DaemonSet already used. With `serviceAccount.name` set, delete a hand-made ServiceAccount of that name before upgrading, or Helm refuses to adopt it.

The runtime runs unprivileged from this chart version on. That needs the runtime image the chart ships, or a later one. With `miggoRuntime.image.tag` or `fullPath` pinned to an older image, run it privileged:

```yaml
miggoRuntime:
  securityContext:
    privileged: true
    allowPrivilegeEscalation: null
    readOnlyRootFilesystem: null
    capabilities: null
    appArmorProfile: null
    seLinuxOptions: null
```

The Runtime runs in 256Mi from this chart version on. That needs the Runtime image the chart ships, or a later one: with `miggoRuntime.image.tag` or `fullPath` pinned to an older image, set `miggoRuntime.resources.requests.memory` and `limits.memory` back to 700Mi. When you change the Runtime's or the Collector's memory, set both the request and the limit: Kubernetes rejects a pod whose request is above its limit. If a node needs more, the Runtime's pod there turns not ready and restarts, and its log and `kubectl describe pod` say which value to raise. The Runtime's caches and buffers grow with its limit, so on large, busy nodes a higher limit also means less CPU and room for longer bursts.

The Collector runs in 64Mi from this chart version on, with its queues on disk. That needs the Collector image the chart ships, or a later one: with `miggoCollector.image.tag` or `fullPath` pinned to an older image, remove the pin before upgrading, or the Collector does not start.

A single Collector for the whole cluster (`miggoCollector.instancePerNode: false`) gets 512Mi and more CPU instead. In both modes the Collector also requests 256Mi of the node's disk for its queues. Values set in `miggoCollector.resources` override all of these.

An exporter added with `miggoCollector.extraExporters` queues in memory by default. Put its queue on disk, or raise `miggoCollector.resources.limits.memory`:

```yaml
miggoCollector:
  extraExporters:
    otlp_http/second:
      endpoint: https://otel.example.com
      sending_queue:
        sizer: bytes
        queue_size: 16777216
        storage: file_storage/queue
  extraExporterNames: [otlp_http/second]
```

The Collector no longer serves its own metrics on port 8889; Miggo still receives them. `miggoCollector.config.heartbeatInterval` has no effect and can be removed. Miggo Watch also leaves out jobs, persistent volumes and their claims, service accounts and network policies, unless `miggoWatch.config.exclude` is set.

When rendering the chart without a cluster (`helm template`, Argo CD, kustomize), pass the target's `--kube-version`: the runtime's AppArmor setting is a field from Kubernetes 1.30 and an annotation before it.

## Uninstallation

To uninstall the chart:

```bash
helm uninstall miggo --namespace miggo-space
```

## Troubleshooting

### Common Issues

1. **Image Pull Errors**
   - Verify your access key is correct
   - Check if the image pull secret is properly configured

2. **Component Startup Issues**
   - Check component logs using:

     ```bash
     kubectl -n miggo-space logs -l component=miggo-watch
     kubectl -n miggo-space logs -l component=miggo-scanner
     kubectl -n miggo-space logs -l component=miggo-runtime
     kubectl -n miggo-space logs -l component=miggo-collector
     ```

3. **Permission Issues**
   - Verify RBAC resources are properly created
   - Check if service accounts have necessary permissions

### Health Checks

All components expose health check endpoints on the configured port (default: 6666):

```bash
kubectl -n miggo-space port-forward svc/miggo-collector 6666:6666
curl http://localhost:6666/health
```

## Security Considerations

1. **Access Key Protection**
   - Store the access key in a Kubernetes secret
   - Use `config.accessKeySecret` instead of `config.accessKey`

2. **RBAC Permissions**
   - Components use least-privilege RBAC roles
   - Review and adjust permissions as needed

3. **Network Security**
   - Configure appropriate network policies
   - Use TLS for OTLP communication

4. **Pod Security Context** (`<component>.podSecurityContext` / `<component>.securityContext`)
   - Collector, watch and scanner run as `65532:65532` with `runAsNonRoot`; the collector pod sets `fsGroup: 65532` for its config handoff.
   - The collector's, watch's and scanner's containers also drop every capability, disallow privilege escalation, run under the `RuntimeDefault` seccomp profile and keep the root filesystem read-only. The collector's init container renders the config into an emptyDir, and the main container mounts only the rendered `config.yaml` from it, read-only. The scanner unpacks image layers into an emptyDir at `/tmp`.
   - The runtime DaemonSet runs as `0:0` with `hostPID`, unprivileged. It drops every capability and adds back the nine it uses (`BPF`, `PERFMON`, `SYS_PTRACE`, `SYSLOG`, `CHECKPOINT_RESTORE`, `SYS_RESOURCE`, `SYS_ADMIN`, `DAC_READ_SEARCH`, `IPC_LOCK`), disallows privilege escalation, and runs under `RuntimeDefault` seccomp with a read-only root and nothing writable mounted. To trace other pods it runs AppArmor `Unconfined` (as the pod annotation before Kubernetes 1.30) and SELinux `spc_t`, which is ignored where SELinux is off. PodSecurity `baseline` rejects `hostPID`, `hostPath` volumes, the added capabilities, AppArmor `Unconfined` and `spc_t`, so the sensor namespace needs `privileged`.
   - Values merge into these defaults, so one key can be overridden on its own. Drop a default key by setting it to `null`, or set the whole block to `null` to render no security context at all.
   - Setting the runtime's `privileged: true` brings back every capability and device and skips seccomp, AppArmor and SELinux confinement. The API rejects it beside `allowPrivilegeEscalation: false`, so set that to `null` too; see Upgrade for the full block.

### Runtime capabilities

The runtime container drops every capability and adds back these:

| Capability | Used for | Without it |
|---|---|---|
| `BPF` | Loading eBPF programs and maps | The runtime can't start |
| `PERFMON` | Attaching probes and sampling CPU stacks | The runtime can't start |
| `SYS_PTRACE` | Reading other processes' memory to unwind their stacks | No profiles from other processes |
| `SYSLOG` | Reading kernel symbol addresses | The runtime can't start |
| `CHECKPOINT_RESTORE` | Opening other processes' executables to read their symbols | No profiles from other processes |
| `DAC_READ_SEARCH` | Reading the `/proc` entries of processes that don't run as root | No exec events or MiggoShield blocking for non-root workloads |
| `SYS_RESOURCE` | Raising the locked-memory limit for eBPF maps | The runtime can't start on nodes with a capped memlock limit |
| `IPC_LOCK` | Locking memory for perf ring buffers | The runtime can't start on nodes with a low memlock limit |
| `SYS_ADMIN` | Perf events on Ubuntu and Debian, and eBPF program and map lookups | No profiling on Ubuntu and Debian; detections, metrics and MiggoShield fail |

---

For more information, visit [Miggo Documentation](https://docs.miggo.io)
