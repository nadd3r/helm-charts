{{/*
Expand the name of the chart.
*/}}
{{- define "sillytavern.name" -}}
  {{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "sillytavern.fullname" -}}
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
{{- define "sillytavern.chart" -}}
  {{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels, including commonLabels.
*/}}
{{- define "sillytavern.labels" -}}
helm.sh/chart: {{ include "sillytavern.chart" . }}
{{ include "sillytavern.selectorLabels" . }}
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
{{- define "sillytavern.selectorLabels" -}}
app.kubernetes.io/name: {{ include "sillytavern.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Resource annotations: the resource's own annotations merged over commonAnnotations.
Usage: include "sillytavern.annotations" (dict "annotations" .Values.foo.annotations "context" $)
*/}}
{{- define "sillytavern.annotations" -}}
  {{- $annotations := merge (deepCopy (default (dict) .annotations)) (default (dict) .context.Values.commonAnnotations) }}
  {{- with $annotations }}
    {{- tpl (toYaml .) $.context }}
  {{- end }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "sillytavern.serviceAccountName" -}}
  {{- if .Values.serviceAccount.create }}
    {{- default (include "sillytavern.fullname" .) .Values.serviceAccount.name }}
  {{- else }}
    {{- default "default" .Values.serviceAccount.name }}
  {{- end }}
{{- end }}

{{/*
Container image reference. The tag defaults to the chart appVersion.
*/}}
{{- define "sillytavern.image" -}}
  {{- printf "%s:%s" .Values.image.repository (.Values.image.tag | default .Chart.AppVersion | toString) }}
{{- end }}

{{/*
Name of the PersistentVolumeClaim holding the data directory.
*/}}
{{- define "sillytavern.claimName" -}}
  {{- default (printf "%s-data" (include "sillytavern.fullname" .)) .Values.persistence.existingClaim }}
{{- end }}

{{/*
Return "true" if the chart needs to render its own Secret.
*/}}
{{- define "sillytavern.secretNeeded" -}}
  {{- $st := .Values.sillytavern }}
  {{- $basicAuth := and $st.basicAuthMode (not $st.basicAuthUser.existingSecret.name) }}
  {{- $defaultUser := and $st.enableUserAccounts (not $st.defaultUser.existingSecret.name) }}
  {{- if or $basicAuth $defaultUser }}
true
  {{- end -}}
{{- end }}
