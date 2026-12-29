{{- define "miggoObi.name" -}}
{{ include "miggo.fullname" . }}-obi
{{- end }}

{{- define "miggoObi.selectorLabels" -}}
app.kubernetes.io/name: {{ include "miggo.name" . }}-obi
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "miggoObi.serviceAccountName" -}}
{{- include "miggo.serviceAccountName" . }}-obi
{{- end }}

{{/* "true" when OBI shares each thread's current span with the Runtime; empty otherwise. */}}
{{- define "miggoObi.profileCorrelation" -}}
{{- if and .Values.miggoObi.enabled .Values.miggoObi.profileCorrelation .Values.miggoRuntime.enabled }}true{{ end -}}
{{- end }}

{{/* OBI's configuration: the chart's tunables, with miggoObi.config merged over them. */}}
{{- define "miggoObi.config" -}}
{{- $obi := .Values.miggoObi -}}
{{- $capture := or $obi.captureHeaders $obi.captureBodies -}}
{{- $ebpf := dict
  "context_propagation" (ternary "headers" "disabled" $obi.contextPropagation)
  "populate_trace_context" (eq (include "miggoObi.profileCorrelation" .) "true")
-}}
{{- if $capture -}}
{{- $enrichment := dict "enabled" true "policy" (dict "default_action" (dict
  "headers" (ternary "include" "exclude" $obi.captureHeaders)
  "body" (ternary "include" "exclude" $obi.captureBodies))) -}}
{{- if and $obi.captureHeaders $obi.redactHeaders -}}
{{- $_ := set $enrichment "rules" (list (dict "action" "obfuscate" "type" "headers" "scope" "all" "match" (dict "patterns" $obi.redactHeaders))) -}}
{{- end -}}
{{- $_ := set $ebpf "buffer_sizes" (dict "http" (int $obi.maxPayloadBytes)) -}}
{{- $_ := set $ebpf "payload_extraction" (dict "http" (dict "enrichment" $enrichment)) -}}
{{- end -}}
{{- $instrument := $obi.instrument -}}
{{- if not $instrument -}}
{{- $instrument = list -}}
{{- range (.Values.config.allowedNamespaces | default (list "*")) -}}
{{- $instrument = append $instrument (dict "k8s_namespace" .) -}}
{{- end -}}
{{- end -}}
{{- $exclude := list -}}
{{- range (prepend (.Values.config.deniedNamespaces | default list) (include "miggo.namespace" .)) -}}
{{- $exclude = append $exclude (dict "k8s_namespace" .) -}}
{{- end -}}
{{- /* This list replaces OBI's defaults, so it repeats them. */ -}}
{{- $attributes := list "db.query.summary" "dns.question.name" "error.type" "http.request.method_original" "network.peer.address" "network.peer.port" "network.protocol.version" "url.query" "user_agent.original" -}}
{{- if $obi.captureSql -}}
{{- $attributes = prepend $attributes "db.query.text" -}}
{{- end -}}
{{- /* The Collector refuses a message over 4 MiB and OBI drops it, so a full batch has to fit: both bodies plus 4 KiB a span. */ -}}
{{- $spanBytes := add 4096 (ternary (mul 2 (int $obi.maxPayloadBytes)) 0 $capture) -}}
{{- $config := dict
  "ebpf" $ebpf
  "discovery" (dict "instrument" $instrument "exclude_instrument" $exclude)
  "attributes" (dict
    "kubernetes" (dict "enable" true "cluster_name" .Values.miggo.clusterName)
    "select" (dict "traces" (dict "include" $attributes)))
  "otel_traces_export" (dict
    "batch_max_size" (max 1 (div 4194304 $spanBytes))
    "endpoint" (printf "http://%s" (include "otlpProfilesEndpoint" .))
    "sampler" (dict "name" "parentbased_traceidratio" "arg" (toString $obi.sampleRatio)))
-}}
{{- with $obi.pprofPort -}}
{{- $_ := set $config "profile_port" (int .) -}}
{{- end -}}
{{- toYaml (mergeOverwrite $config (deepCopy ($obi.config | default dict))) -}}
{{- end }}
