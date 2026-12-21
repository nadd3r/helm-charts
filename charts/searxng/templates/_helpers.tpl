{{/*
Expand the name of the chart.
*/}}
{{- define "searxng.name" -}}
  {{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "searxng.fullname" -}}
  {{- if .Values.fullnameOverride }}
    {{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
  {{- else }}
    {{- $name := default .Chart.Name .Values.nameOverride }}
    {{- if contains $name .Release.Name }}
      {{- .Release.Name | trunc 63 | trimSuffix "-" }}
    {{- else }}
      {{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
    {{- end }}
  {{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "searxng.chart" -}}
  {{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels, including commonLabels.
*/}}
{{- define "searxng.labels" -}}
helm.sh/chart: {{ include "searxng.chart" . }}
{{ include "searxng.selectorLabels" . }}
  {{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
  {{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
  {{- with .Values.commonLabels }}
{{ tpl (toYaml .) $ }}
  {{- end }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "searxng.selectorLabels" -}}
app.kubernetes.io/name: {{ include "searxng.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Resource annotations: the resource's own annotations merged over commonAnnotations.
Usage: include "searxng.annotations" (dict "annotations" .Values.foo.annotations "context" $)
*/}}
{{- define "searxng.annotations" -}}
  {{- $annotations := merge (deepCopy (default (dict) .annotations)) (default (dict) .context.Values.commonAnnotations) }}
  {{- with $annotations }}
    {{- tpl (toYaml .) $.context }}
  {{- end }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "searxng.serviceAccountName" -}}
  {{- if .Values.serviceAccount.create }}
    {{- default (include "searxng.fullname" .) .Values.serviceAccount.name }}
  {{- else }}
    {{- default "default" .Values.serviceAccount.name }}
  {{- end }}
{{- end }}

{{/*
Container image reference. The tag defaults to the chart appVersion.
*/}}
{{- define "searxng.image" -}}
  {{- printf "%s:%s" .Values.image.repository (.Values.image.tag | default .Chart.AppVersion | toString) }}
{{- end }}

{{/*
Name of the chart's Secret, which holds settings.yml, the inline credentials and the metrics password.
*/}}
{{- define "searxng.secretName" -}}
  {{- printf "%s-secrets" (include "searxng.fullname" .) }}
{{- end }}

{{/*
Name of the chart's ConfigMap, which holds limiter.toml and favicons.toml.
*/}}
{{- define "searxng.configMapName" -}}
  {{- printf "%s-config" (include "searxng.fullname" .) }}
{{- end }}

{{/*
Return "true" if a Valkey URL is configured, inline or from an existing Secret.
*/}}
{{- define "searxng.valkeyEnabled" -}}
  {{- if or .Values.searxng.valkey.url .Values.searxng.valkey.existingSecret.name }}
true
  {{- end -}}
{{- end }}

{{/*
Return "true" if the metrics Service is created.
*/}}
{{- define "searxng.metricsServiceEnabled" -}}
  {{- if or .Values.metrics.service.enabled .Values.metrics.serviceMonitor.enabled }}
true
  {{- end -}}
{{- end }}

{{/*
The chart's Secret as it exists in the cluster, or an empty dict on install and with `helm template`.
*/}}
{{- define "searxng.existingSecretData" -}}
  {{- $secret := lookup "v1" "Secret" .Release.Namespace (include "searxng.secretName" .) }}
  {{- toYaml (default (dict) (get (default (dict) $secret) "data")) }}
{{- end }}

{{/*
Password protecting /metrics: metrics.password, else the password already stored in the chart's Secret, else a
new random one. The result is cached in .Values so every template of a release renders the same password.
*/}}
{{- define "searxng.metricsPassword" -}}
  {{- if not (hasKey .Values.metrics "_resolvedPassword") }}
    {{- $password := toString .Values.metrics.password }}
    {{- if not $password }}
      {{- $stored := get (fromYaml (include "searxng.existingSecretData" .)) "metrics-password" }}
      {{- $password = ternary (b64dec $stored) (randAlphaNum 32) (not (empty $stored)) }}
    {{- end }}
    {{- $_ := set .Values.metrics "_resolvedPassword" $password }}
  {{- end }}
  {{- .Values.metrics._resolvedPassword }}
{{- end }}

{{/*
settings.yml: SearXNG's defaults (use_default_settings), the free-form searxng.settings, then the settings the
chart manages from named values, which always win. Credentials are passed as environment variables instead.
*/}}
{{- define "searxng.settings" -}}
  {{- $sx := .Values.searxng }}
  {{- $settings := deepCopy (default (dict) $sx.settings) }}
  {{- if not (hasKey $settings "use_default_settings") }}
    {{- $_ := set $settings "use_default_settings" true }}
  {{- end }}

  {{- $general := default (dict) (get $settings "general") }}
  {{- $_ := set $general "instance_name" $sx.instanceName }}
  {{- if $sx.contactUrl }}
    {{- $_ := set $general "contact_url" $sx.contactUrl }}
  {{- end }}
  {{- if .Values.metrics.enabled }}
    {{- $_ := set $general "enable_metrics" true }}
    {{- $_ := set $general "open_metrics" (include "searxng.metricsPassword" .) }}
  {{- end }}
  {{- $_ := set $settings "general" $general }}

  {{- $server := default (dict) (get $settings "server") }}
  {{- if $sx.baseUrl }}
    {{- $_ := set $server "base_url" $sx.baseUrl }}
  {{- end }}
  {{- $_ := set $server "limiter" $sx.limiter.enabled }}
  {{- $_ := set $server "public_instance" $sx.publicInstance }}
  {{- $_ := set $server "image_proxy" $sx.imageProxy }}
  {{- $_ := set $settings "server" $server }}

  {{- if $sx.favicons.resolver }}
    {{- $search := default (dict) (get $settings "search") }}
    {{- $_ := set $search "favicon_resolver" $sx.favicons.resolver }}
    {{- $_ := set $settings "search" $search }}
  {{- end }}

  {{- toYaml $settings }}
{{- end }}

{{/*
Convert whole numbers in a map, its nested maps and its lists from float64 to int64, in place. Helm reads every
number in the values as a float, which toToml writes as a float (e.g. `1.048576e+08`), and SearXNG rejects floats
for integer TOML settings.
Usage: include "searxng.intify" $map
*/}}
{{- define "searxng.intify" -}}
  {{- $map := . }}
  {{- range $key, $value := $map }}
    {{- if and (kindIs "float64" $value) (eq $value (floor $value)) }}
      {{- $_ := set $map $key (int64 $value) }}
    {{- else if kindIs "map" $value }}
      {{- include "searxng.intify" $value }}
    {{- else if kindIs "slice" $value }}
      {{- $list := list }}
      {{- range $value }}
        {{- if and (kindIs "float64" .) (eq . (floor .)) }}
          {{- $list = append $list (int64 .) }}
        {{- else }}
          {{- if kindIs "map" . }}
            {{- include "searxng.intify" . }}
          {{- end }}
          {{- $list = append $list . }}
        {{- end }}
      {{- end }}
      {{- $_ := set $map $key $list }}
    {{- end }}
  {{- end }}
{{- end }}

{{/*
limiter.toml: the free-form searxng.limiter.config with botdetection.trusted_proxies from
searxng.limiter.trustedProxies.
*/}}
{{- define "searxng.limiterToml" -}}
  {{- $cfg := deepCopy (default (dict) .Values.searxng.limiter.config) }}
  {{- $botdetection := default (dict) (get $cfg "botdetection") }}
  {{- $_ := set $botdetection "trusted_proxies" .Values.searxng.limiter.trustedProxies }}
  {{- $_ := set $cfg "botdetection" $botdetection }}
  {{- include "searxng.intify" $cfg }}
  {{- toToml $cfg }}
{{- end }}

{{/*
favicons.toml: the free-form searxng.favicons.config over the chart's defaults, which keep the cache in the
/var/cache/searxng volume. cfg_schema is always 1, the only schema SearXNG supports.
*/}}
{{- define "searxng.faviconsToml" -}}
  {{- $defaults := dict "favicons" (dict "cache" (dict "db_url" "/var/cache/searxng/faviconcache.db")) }}
  {{- $cfg := mergeOverwrite $defaults (deepCopy (default (dict) .Values.searxng.favicons.config)) }}
  {{- $_ := set $cfg.favicons "cfg_schema" 1 }}
  {{- include "searxng.intify" $cfg }}
  {{- toToml $cfg }}
{{- end }}
