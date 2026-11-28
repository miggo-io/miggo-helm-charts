{{/*
Common labels
*/}}
{{- define "miggoRuntime.labels" -}}
helm.sh/chart: {{ include "miggo.chart" . }}
{{ include "miggoRuntime.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "miggoRuntime.selectorLabels" -}}
app.kubernetes.io/name: {{ include "miggo.name" . }}-runtime
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
The runtime container's securityContext. Kubernetes before 1.30 has no appArmorProfile field, so it is left out
there and miggoRuntime.appArmorAnnotation carries it. A privileged container always escalates, and the API rejects
allowPrivilegeEscalation: false beside it.
*/}}
{{- define "miggoRuntime.securityContext" -}}
{{- $sc := deepCopy (.Values.miggoRuntime.securityContext | default dict) -}}
{{- if semverCompare "<1.30-0" .Capabilities.KubeVersion.Version -}}
{{- $_ := unset $sc "appArmorProfile" -}}
{{- end -}}
{{- if $sc.privileged -}}
{{- $_ := unset $sc "allowPrivilegeEscalation" -}}
{{- end -}}
{{- toYaml $sc -}}
{{- end }}

{{/*
The AppArmor annotation value for securityContext.appArmorProfile on Kubernetes before 1.30; empty otherwise.
*/}}
{{- define "miggoRuntime.appArmorAnnotation" -}}
{{- $p := (.Values.miggoRuntime.securityContext | default dict).appArmorProfile -}}
{{- if and $p (semverCompare "<1.30-0" .Capabilities.KubeVersion.Version) -}}
{{- if eq $p.type "Unconfined" -}}unconfined
{{- else if eq $p.type "RuntimeDefault" -}}runtime/default
{{- else if eq $p.type "Localhost" -}}localhost/{{ $p.localhostProfile }}
{{- end -}}
{{- end -}}
{{- end }}

{{- define "miggoRuntime.serviceAccountName" -}}
{{- include "miggo.serviceAccountName" . }}-runtime
{{- end }}
