{{- define "miggoDeepTracing.name" -}}
{{ include "miggo.fullname" . }}-deep-tracing
{{- end }}

{{- define "miggoDeepTracing.selectorLabels" -}}
app.kubernetes.io/name: {{ include "miggo.name" . }}-deep-tracing
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "miggoDeepTracing.serviceAccountName" -}}
{{- include "miggo.serviceAccountName" . }}-deep-tracing
{{- end }}

{{/* "true" when OBI shares each thread's current span with the Runtime; empty otherwise. */}}
{{- define "miggoDeepTracing.profileCorrelation" -}}
{{- if and (.Values.miggoDeepTracing).enabled .Values.miggoDeepTracing.profileCorrelation .Values.miggoRuntime.enabled }}true{{ end -}}
{{- end }}

{{/* OBI's configuration: the chart's tunables, with miggoDeepTracing.config merged over them. */}}
{{- define "miggoDeepTracing.config" -}}
{{- $tracing := .Values.miggoDeepTracing -}}
{{- $capture := or $tracing.captureHeaders $tracing.captureBodies -}}
{{- $ebpf := dict
  "context_propagation" (ternary "headers" "disabled" $tracing.contextPropagation)
  "populate_trace_context" (eq (include "miggoDeepTracing.profileCorrelation" .) "true")
-}}
{{- if $capture -}}
{{- $enrichment := dict "enabled" true "policy" (dict "default_action" (dict
  "headers" (ternary "include" "exclude" $tracing.captureHeaders)
  "body" (ternary "include" "exclude" $tracing.captureBodies))) -}}
{{- if and $tracing.captureHeaders $tracing.redactHeaders -}}
{{- $_ := set $enrichment "rules" (list (dict "action" "obfuscate" "type" "headers" "scope" "all" "match" (dict "patterns" $tracing.redactHeaders))) -}}
{{- end -}}
{{- $_ := set $ebpf "buffer_sizes" (dict "http" (int $tracing.maxPayloadBytes)) -}}
{{- $_ := set $ebpf "payload_extraction" (dict "http" (dict "enrichment" $enrichment)) -}}
{{- end -}}
{{- $instrument := $tracing.instrument -}}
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
{{- $discovery := dict "instrument" $instrument "exclude_instrument" $exclude -}}
{{- if .Values.config.includeSystemNamespaces -}}
{{- /* OBI's default without its system namespaces: only itself and Collectors stay excluded. */ -}}
{{- $_ := set $discovery "default_exclude_instrument" (list (dict "exe_path" "{*/obi,obi,*otelcol,*otelcol-contrib,*otelcol-contrib[!/]*}")) -}}
{{- end -}}
{{- /* This list replaces OBI's defaults, so it repeats them. */ -}}
{{- $attributes := list "db.query.summary" "dns.question.name" "error.type" "http.request.method_original" "network.peer.address" "network.peer.port" "network.protocol.version" "url.query" "user_agent.original" -}}
{{- if $tracing.captureSql -}}
{{- $attributes = prepend $attributes "db.query.text" -}}
{{- end -}}
{{- /* The Collector refuses a message over 4 MiB and OBI drops it, so a full batch has to fit: both bodies plus 4 KiB a span. */ -}}
{{- $spanBytes := add 4096 (ternary (mul 2 (int $tracing.maxPayloadBytes)) 0 $capture) -}}
{{- $config := dict
  "ebpf" $ebpf
  "discovery" $discovery
  "attributes" (dict
    "kubernetes" (dict "enable" true "cluster_name" .Values.miggo.clusterName)
    "select" (dict "traces" (dict "include" $attributes)))
  "otel_traces_export" (dict
    "batch_max_size" (max 1 (div 4194304 $spanBytes))
    "endpoint" (printf "http://%s" (include "otlpProfilesEndpoint" .))
    "sampler" (dict "name" "parentbased_traceidratio" "arg" (toString $tracing.sampleRatio)))
-}}
{{- with $tracing.pprofPort -}}
{{- $_ := set $config "profile_port" (int .) -}}
{{- end -}}
{{- toYaml (mergeOverwrite $config (deepCopy ($tracing.config | default dict))) -}}
{{- end }}
