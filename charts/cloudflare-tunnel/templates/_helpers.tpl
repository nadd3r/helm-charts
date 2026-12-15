{{/*
Expand the name of the chart.
*/}}
{{- define "cloudflare-tunnel.name" -}}
  {{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "cloudflare-tunnel.fullname" -}}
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
{{- define "cloudflare-tunnel.chart" -}}
  {{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels, including commonLabels.
*/}}
{{- define "cloudflare-tunnel.labels" -}}
helm.sh/chart: {{ include "cloudflare-tunnel.chart" . }}
{{ include "cloudflare-tunnel.selectorLabels" . }}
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
{{- define "cloudflare-tunnel.selectorLabels" -}}
app.kubernetes.io/name: {{ include "cloudflare-tunnel.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Resource annotations: the resource's own annotations merged over commonAnnotations.
Usage: include "cloudflare-tunnel.annotations" (dict "annotations" .Values.foo.annotations "context" $)
*/}}
{{- define "cloudflare-tunnel.annotations" -}}
  {{- $annotations := merge (deepCopy (default (dict) .annotations)) (default (dict) .context.Values.commonAnnotations) }}
  {{- with $annotations }}
    {{- tpl (toYaml .) $.context }}
  {{- end }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "cloudflare-tunnel.serviceAccountName" -}}
  {{- if .Values.serviceAccount.create }}
    {{- default (include "cloudflare-tunnel.fullname" .) .Values.serviceAccount.name }}
  {{- else }}
    {{- default "default" .Values.serviceAccount.name }}
  {{- end }}
{{- end }}

{{/*
Container image reference. The tag defaults to the chart appVersion.
*/}}
{{- define "cloudflare-tunnel.image" -}}
  {{- printf "%s:%s" .Values.image.repository (.Values.image.tag | default .Chart.AppVersion | toString) }}
{{- end }}

{{/*
Return "true" if the metrics Service should be rendered.
*/}}
{{- define "cloudflare-tunnel.metricsServiceEnabled" -}}
  {{- if or .Values.metrics.service.enabled .Values.metrics.serviceMonitor.enabled }}
true
  {{- end -}}
{{- end }}

{{/*
Return "true" if the chart needs to render its own Secret.
*/}}
{{- define "cloudflare-tunnel.secretNeeded" -}}
  {{- $cf := .Values.cloudflared }}
  {{- $token := and (eq $cf.mode "token") (not $cf.token.existingSecret.name) }}
  {{- $credentials := and (eq $cf.mode "local") (not $cf.credentials.existingSecret.name) }}
  {{- if or $token $credentials }}
true
  {{- end -}}
{{- end }}

{{/*
Return "true" if the chart needs to render its own ConfigMap.
*/}}
{{- define "cloudflare-tunnel.configMapNeeded" -}}
  {{- $cf := .Values.cloudflared }}
  {{- if and $cf.config.ingress (not $cf.config.existingConfigMap.name) }}
true
  {{- end -}}
{{- end }}

{{/*
Return "true" if a config.yaml is mounted into the pod.
*/}}
{{- define "cloudflare-tunnel.configEnabled" -}}
  {{- if or (include "cloudflare-tunnel.configMapNeeded" .) .Values.cloudflared.config.existingConfigMap.name }}
true
  {{- end -}}
{{- end }}
