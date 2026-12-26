{{/*
Common labels
*/}}
{{- define "miggo-collector.labels" -}}
helm.sh/chart: {{ include "miggo.chart" . }}
{{ include "miggo-collector.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "miggo-collector.selectorLabels" -}}
app.kubernetes.io/name: {{ include "miggo.name" . }}-collector
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
The Collector's resources: what the values set (null removes a default), then the defaults of its mode. One on
every node handles that node's data; a single one (instancePerNode: false) handles the whole cluster's.
*/}}
{{- define "miggo-collector.resources" -}}
{{- $resources := deepCopy (.Values.miggoCollector.resources | default dict) -}}
{{- $defaults := dict "limits" (dict "cpu" "500m" "memory" "512Mi") "requests" (dict "cpu" "50m" "memory" "200Mi") -}}
{{- if .Values.miggoCollector.instancePerNode -}}
{{- $defaults = dict "limits" (dict "cpu" "150m" "memory" "64Mi") "requests" (dict "cpu" "10m" "memory" "64Mi") -}}
{{- end -}}
{{- range $kind, $values := $defaults -}}
{{- $set := get $resources $kind | default dict -}}
{{- range $name, $value := $values -}}
{{- if not (hasKey $set $name) -}}
{{- $_ := set $set $name $value -}}
{{- else if kindIs "invalid" (get $set $name) -}}
{{- $_ := unset $set $name -}}
{{- end -}}
{{- end -}}
{{- $_ := set $resources $kind $set -}}
{{- end -}}
{{- toYaml $resources -}}
{{- end }}
