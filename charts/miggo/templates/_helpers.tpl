{{/*
Expand the name of the chart.
*/}}
{{- define "miggo.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "miggo.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s" .Release.Name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "miggo.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "miggo.labels" -}}
helm.sh/chart: {{ include "miggo.chart" . }}
{{ include "miggo.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "miggo.selectorLabels" -}}
app.kubernetes.io/name: {{ include "miggo.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "miggo.serviceAccountName" -}}
{{- default (include "miggo.fullname" .) .Values.serviceAccount.name }}
{{- end }}

{{/*
Namespace to use for all resources
*/}}
{{- define "miggo.namespace" -}}
{{- if .Values.namespaceOverride -}}
{{- .Values.namespaceOverride -}}
{{- else -}}
{{- .Release.Namespace -}}
{{- end -}}
{{- end }}

{{- define "accessKeySecret" -}}
{{- if .Values.config.accessKeySecret -}}
{{- .Values.config.accessKeySecret -}}
{{- else if .Values.config.accessKey -}}
access-key-secret
{{- end -}}
{{- end -}}

{{- define "miggo.secret.mtls" -}}
{{- if .Values.config.mtls.secret.name -}}
{{- .Values.config.mtls.secret.name -}}
{{- else -}}
{{- printf "%s-mtls" (include "miggo.fullname" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{- define "collectorUrl" -}}
{{- .Values.config.collectorUrl | default .Values.output.otlp.otlpEndpoint -}}
{{- end -}}

{{- define "apiUrl" -}}
{{- .Values.config.apiUrl | default .Values.output.api.apiEndpoint | default .Values.output.otlp.otlpEndpoint -}}
{{- end -}}

{{- define "otlpEndpoint" -}}
{{- if .Values.miggoCollector.enabled -}}
http://miggo-collector.{{ include "miggo.namespace" . }}.svc.cluster.local:4318
{{- else -}}
{{ include "collectorUrl" . }}
{{- end -}}
{{- end -}}

{{- define "otlpEndpointHost" -}}
miggo-collector.{{ include "miggo.namespace" . }}.svc.cluster.local
{{- end -}}

{{- define "apiEndpoint" -}}
{{ include "apiUrl" . }}
{{- end -}}

{{- define "otlpProfilesEndpoint" -}}
{{- if .Values.miggoCollector.enabled -}}
miggo-collector.{{ include "miggo.namespace" . }}.svc.cluster.local:4317
{{- else -}}
{{ include "collectorUrl" . }}
{{- end -}}
{{- end -}}

{{- define "otlpEndpointHealthCheckPort" -}}
{{- if .Values.miggoCollector.enabled -}}
6666
{{- else -}}
{{- 0 -}}
{{- end -}}
{{- end -}}

{{- define "otlpTlsSkipVerify" -}}
{{- if .Values.miggoCollector.enabled -}}
{{- false -}}
{{- else -}}
{{ .Values.output.otlp.tlsSkipVerify }}
{{- end -}}
{{- end -}}

{{- define "miggoImagePullSecrets" -}}
{{- if .Values.config.accessKey }}
- name: miggo-regcred
{{- end }}
{{- end -}}

{{/*
Namespace configuration flags
*/}}
{{- define "namespace.flags" -}}
- --include-system-namespaces={{ .Values.config.includeSystemNamespaces }}
{{- if .Values.config.allowedNamespaces }}
- --allowed-namespaces={{ join "," .Values.config.allowedNamespaces }}
{{- end }}
{{- $denied := prepend (default (list) .Values.config.deniedNamespaces) (include "miggo.namespace" .) }}
- --denied-namespaces={{ join "," $denied }}
{{- end -}}

{{/*
The workload contract versioning flag, rendered only when enabled.
*/}}
{{- define "workloadContract.flags" -}}
{{- if .Values.config.reportWorkloadContract }}
- --report-workload-contract=true
{{- end }}
{{- end -}}

{{/*
  This helper converts the input value of memory to Bytes.
  Input needs to be a valid value as supported by k8s memory resource field.
 */}}
{{- define "convertMemToBytes" }}
  {{- $mem := lower . -}}
  {{- if hasSuffix "e" $mem -}}
    {{- $mem = mulf (trimSuffix "e" $mem | float64) 1e18 -}}
  {{- else if hasSuffix "ei" $mem -}}
    {{- $mem = mulf (trimSuffix "e" $mem | float64) 0x1p60 -}}
  {{- else if hasSuffix "p" $mem -}}
    {{- $mem = mulf (trimSuffix "p" $mem | float64) 1e15 -}}
  {{- else if hasSuffix "pi" $mem -}}
    {{- $mem = mulf (trimSuffix "pi" $mem | float64) 0x1p50 -}}
  {{- else if hasSuffix "t" $mem -}}
    {{- $mem = mulf (trimSuffix "t" $mem | float64) 1e12 -}}
  {{- else if hasSuffix "ti" $mem -}}
    {{- $mem = mulf (trimSuffix "ti" $mem | float64) 0x1p40 -}}
  {{- else if hasSuffix "g" $mem -}}
    {{- $mem = mulf (trimSuffix "g" $mem | float64) 1e9 -}}
  {{- else if hasSuffix "gi" $mem -}}
    {{- $mem = mulf (trimSuffix "gi" $mem | float64) 0x1p30 -}}
  {{- else if hasSuffix "m" $mem -}}
    {{- $mem = mulf (trimSuffix "m" $mem | float64) 1e6 -}}
  {{- else if hasSuffix "mi" $mem -}}
    {{- $mem = mulf (trimSuffix "mi" $mem | float64) 0x1p20 -}}
  {{- else if hasSuffix "k" $mem -}}
    {{- $mem = mulf (trimSuffix "k" $mem | float64) 1e3 -}}
  {{- else if hasSuffix "ki" $mem -}}
    {{- $mem = mulf (trimSuffix "ki" $mem | float64) 0x1p10 -}}
  {{- end }}
{{- $mem }}
{{- end }}

{{- define "gomemlimit" }}
{{- $memlimitBytes := include "convertMemToBytes" . | mulf 0.8 -}}
{{- printf "%dMiB" (divf $memlimitBytes 0x1p20 | floor | int64) -}}
{{- end }}

{{/* Half the limit, not gomemlimit's 80%: the Collector's own binary takes most of the other half. */}}
{{- define "collectorGomemlimit" }}
{{- $memlimitBytes := include "convertMemToBytes" . | mulf 0.5 -}}
{{- printf "%dMiB" (divf $memlimitBytes 0x1p20 | floor | int64) -}}
{{- end }}

{{/* A Go duration (500ms, 60s, 1m30s) in milliseconds. */}}
{{- define "durationToMs" -}}
{{- $ms := 0.0 -}}
{{- $units := dict "ms" 1 "s" 1000 "m" 60000 "h" 3600000 -}}
{{- range regexFindAll "[0-9.]+(ms|s|m|h)" . -1 -}}
{{- $unit := regexFind "[a-z]+$" . -}}
{{- $ms = addf $ms (mulf (trimSuffix $unit . | float64) (get $units $unit)) -}}
{{- end -}}
{{- if lt $ms 1.0 }}{{ fail (printf "%q is not a duration of 1ms or more, such as 60s" .) }}{{ end -}}
{{- $ms | int64 -}}
{{- end -}}

{{/* Release timestamp stamped into Chart.yaml when the chart is packaged; empty for charts built outside the release pipeline. */}}
{{- define "miggo.chartReleaseDate" -}}
{{- index (.Chart.Annotations | default dict) "miggo.io/releaseDate" | default "" -}}
{{- end -}}
