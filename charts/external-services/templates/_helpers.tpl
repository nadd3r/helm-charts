{{/*
Expand the name of the chart.
*/}}
{{- define "external-services.name" -}}
  {{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "external-services.fullname" -}}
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
{{- define "external-services.chart" -}}
  {{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels, including commonLabels.
*/}}
{{- define "external-services.labels" -}}
helm.sh/chart: {{ include "external-services.chart" . }}
{{ include "external-services.selectorLabels" . }}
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
{{- define "external-services.selectorLabels" -}}
app.kubernetes.io/name: {{ include "external-services.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Resource annotations: the resource's own annotations merged over commonAnnotations.
Usage: include "external-services.annotations" (dict "annotations" .Values.foo.annotations "context" $)
*/}}
{{- define "external-services.annotations" -}}
  {{- $annotations := merge (deepCopy (default (dict) .annotations)) (default (dict) .context.Values.commonAnnotations) }}
  {{- with $annotations }}
    {{- tpl (toYaml .) $.context }}
  {{- end }}
{{- end }}


{{/*
Create the name of the service account to use
*/}}
{{- define "external-services.serviceAccountName" -}}
  {{- if .Values.serviceAccount.create }}
    {{- default (include "external-services.fullname" .) .Values.serviceAccount.name }}
  {{- else }}
    {{- default "default" .Values.serviceAccount.name }}
  {{- end }}
{{- end }}

{{/*
Container image reference. The tag defaults to the chart appVersion.
*/}}
{{- define "external-services.image" -}}
  {{- printf "%s:%s" .Values.image.repository (.Values.image.tag | default .Chart.AppVersion | toString) }}
{{- end }}

{{/*
Return "true" if the metrics Service should be rendered.
*/}}
{{- define "external-services.metricsServiceEnabled" -}}
  {{- if and .Values.metrics.enabled (or .Values.metrics.service.enabled .Values.metrics.serviceMonitor.enabled) }}
true
  {{- end -}}
{{- end }}

{{/*
Image for the health-check pods. Falls back to the operator image.
*/}}
{{- define "external-services.probeImage" -}}
  {{- with .Values.healthCheckPods.image }}
    {{- if .repository }}
      {{- printf "%s:%s" .repository (.tag | default $.Chart.AppVersion | toString) }}
    {{- else }}
      {{- include "external-services.image" $ }}
    {{- end }}
  {{- end }}
{{- end }}

{{/*
Operator config file (see operator/internal/config in the operator repository).
*/}}
{{- define "external-services.config" -}}
  {{- $hc := .Values.healthCheckPods }}
  {{- $probe := dict
    "image" (include "external-services.probeImage" .)
    "imagePullPolicy" (default .Values.image.pullPolicy $hc.image.pullPolicy)
    "startingDeadlineSeconds" (int $hc.startingDeadlineSeconds)
    "successfulJobsHistoryLimit" (int $hc.successfulJobsHistoryLimit)
    "failedJobsHistoryLimit" (int $hc.failedJobsHistoryLimit)
  }}
  {{- with $hc.imagePullSecrets }}{{ $_ := set $probe "imagePullSecrets" . }}{{ end }}
  {{- with $hc.resources }}{{ $_ := set $probe "resources" . }}{{ end }}
  {{- with $hc.nodeSelector }}{{ $_ := set $probe "nodeSelector" . }}{{ end }}
  {{- with $hc.tolerations }}{{ $_ := set $probe "tolerations" . }}{{ end }}
  {{- with $hc.affinity }}{{ $_ := set $probe "affinity" . }}{{ end }}
  {{- with $hc.priorityClassName }}{{ $_ := set $probe "priorityClassName" . }}{{ end }}
  {{- with $hc.podLabels }}{{ $_ := set $probe "podLabels" . }}{{ end }}
  {{- with $hc.podAnnotations }}{{ $_ := set $probe "podAnnotations" . }}{{ end }}
  {{- with $hc.serviceAccountName }}{{ $_ := set $probe "serviceAccountName" . }}{{ end }}
  {{- with $hc.defaultCABundle }}
    {{- if .configMapName }}
      {{- $_ := set $probe "defaultCABundle" (dict "configMapName" .configMapName "key" (default "ca.crt" .key)) }}
    {{- else if .secretName }}
      {{- $_ := set $probe "defaultCABundle" (dict "secretName" .secretName "key" (default "ca.crt" .key)) }}
    {{- end }}
  {{- end }}
  {{- dict "probe" $probe "dnsRefreshInterval" .Values.operator.dnsRefreshInterval "resyncInterval" .Values.operator.resyncInterval | toYaml }}
{{- end }}
