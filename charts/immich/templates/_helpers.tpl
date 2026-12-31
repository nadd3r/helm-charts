{{/*
Expand the name of the chart.
*/}}
{{- define "immich.name" -}}
  {{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "immich.fullname" -}}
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
{{- define "immich.chart" -}}
  {{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels, including commonLabels.
*/}}
{{- define "immich.labels" -}}
helm.sh/chart: {{ include "immich.chart" . }}
{{ include "immich.selectorLabels" . }}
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
{{- define "immich.selectorLabels" -}}
app.kubernetes.io/name: {{ include "immich.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Resource annotations: the resource's own annotations merged over commonAnnotations.
Usage: include "immich.annotations" (dict "annotations" .Values.foo.annotations "context" $)
*/}}
{{- define "immich.annotations" -}}
  {{- $annotations := merge (deepCopy (default (dict) .annotations)) (default (dict) .context.Values.commonAnnotations) }}
  {{- with $annotations }}
    {{- tpl (toYaml .) $.context }}
  {{- end }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "immich.serviceAccountName" -}}
  {{- if .Values.serviceAccount.create }}
    {{- default (include "immich.fullname" .) .Values.serviceAccount.name }}
  {{- else }}
    {{- default "default" .Values.serviceAccount.name }}
  {{- end }}
{{- end }}

{{/*
Container image reference for a component. The tag defaults to the chart appVersion, followed by `-<variant>` when
the image has a hardware acceleration variant.
Usage: include "immich.image" (dict "image" .Values.server.image "context" $)
*/}}
{{- define "immich.image" -}}
  {{- $tag := .image.tag | default .context.Chart.AppVersion | toString }}
  {{- with .image.variant }}
    {{- $tag = printf "%s-%s" $tag . }}
  {{- end }}
  {{- printf "%s:%s" .image.repository $tag }}
{{- end }}

{{/*
Name of a component's resources (Deployment and Service). The fullname is shortened so the name fits in 63
characters.
Usage: include "immich.componentName" (dict "component" "server" "context" $)
*/}}
{{- define "immich.componentName" -}}
  {{- $max := sub 62 (len .component) | int }}
  {{- printf "%s-%s" (include "immich.fullname" .context | trunc $max | trimSuffix "-") .component }}
{{- end }}

{{/*
Labels of a component's resources: the common labels plus app.kubernetes.io/component.
Usage: include "immich.componentLabels" (dict "component" "server" "context" $)
*/}}
{{- define "immich.componentLabels" -}}
{{ include "immich.labels" .context }}
app.kubernetes.io/component: {{ .component }}
{{- end }}

{{/*
Selector labels of a component.
Usage: include "immich.componentSelectorLabels" (dict "component" "server" "context" $)
*/}}
{{- define "immich.componentSelectorLabels" -}}
{{ include "immich.selectorLabels" .context }}
app.kubernetes.io/component: {{ .component }}
{{- end }}


{{/*
Convert a value to an environment variable string. Numbers are printed without an exponent, lists are joined
with commas.
*/}}
{{- define "immich.envString" -}}
  {{- if or (kindIs "float64" .) (kindIs "int64" .) (kindIs "int" .) }}
    {{- int64 . }}
  {{- else if kindIs "slice" . }}
    {{- join "," . }}
  {{- else if kindIs "invalid" . }}
  {{- else }}
    {{- toString . }}
  {{- end }}
{{- end }}

{{/*
REDIS_URL for an inline immich.redis.uri. Immich only reads `ioredis://` followed by base64-encoded JSON ioredis
options, so a redis:// or rediss:// URL is converted to it. An ioredis:// URL is returned as is.
*/}}
{{- define "immich.redisUrl" -}}
  {{- $uri := toString .Values.immich.redis.uri }}
  {{- if hasPrefix "ioredis://" $uri }}
    {{- $uri }}
  {{- else if $uri }}
    {{- $u := urlParse $uri }}
    {{- $options := dict }}
    {{- $port := regexFind ":[0-9]+$" $u.host }}
    {{- $host := trimSuffix $port $u.host | trimPrefix "[" | trimSuffix "]" }}
    {{- $_ := set $options "host" $host }}
    {{- $_ := set $options "port" (ternary 6379 (trimPrefix ":" $port | atoi) (empty $port)) }}
    {{- with $u.userinfo }}
      {{- $credentials := splitn ":" 2 . }}
      {{- with $credentials._0 }}
        {{- $_ := set $options "username" . }}
      {{- end }}
      {{- with $credentials._1 }}
        {{- $_ := set $options "password" . }}
      {{- end }}
    {{- end }}
    {{- with (trimPrefix "/" $u.path) }}
      {{- $_ := set $options "db" (atoi .) }}
    {{- end }}
    {{- if eq $u.scheme "rediss" }}
      {{- $_ := set $options "tls" (dict) }}
    {{- end }}
    {{- printf "ioredis://%s" (toJson $options | b64enc) }}
  {{- end }}
{{- end }}

{{/*
URLs of the machine learning servers, as a list: machineLearning.externalUrls, then the in-cluster Service when
machineLearning.enabled is true.
*/}}
{{- define "immich.machineLearningUrls" -}}
  {{- $urls := list }}
  {{- range .Values.machineLearning.externalUrls }}
    {{- $urls = append $urls (tpl . $) }}
  {{- end }}
  {{- if .Values.machineLearning.enabled }}
    {{- $service := include "immich.componentName" (dict "component" "machine-learning" "context" .) }}
    {{- $urls = append $urls (printf "http://%s:%v" $service .Values.machineLearning.service.port) }}
  {{- end }}
  {{- toYaml $urls }}
{{- end }}

{{/*
Source of the Immich config file, as YAML with kind (ConfigMap or Secret), name and key. Empty when no config file
is used.
*/}}
{{- define "immich.configFile" -}}
  {{- $c := .Values.immich.config }}
  {{- if $c.existingSecret.name }}
kind: Secret
name: {{ $c.existingSecret.name }}
key: {{ $c.existingSecret.key }}
  {{- else if $c.existingConfigMap.name }}
kind: ConfigMap
name: {{ $c.existingConfigMap.name }}
key: {{ $c.existingConfigMap.key }}
  {{- else if $c.settings }}
kind: ConfigMap
name: {{ include "immich.fullname" . }}-config
key: immich-config.json
  {{- end }}
{{- end }}

{{/*
Return "true" if Immich's metrics are turned on.
*/}}
{{- define "immich.metricsEnabled" -}}
  {{- if or .Values.metrics.enabled .Values.metrics.service.enabled .Values.metrics.serviceMonitor.enabled }}
true
  {{- end -}}
{{- end }}

{{/*
Return "true" if the metrics Service is created.
*/}}
{{- define "immich.metricsServiceEnabled" -}}
  {{- if or .Values.metrics.service.enabled .Values.metrics.serviceMonitor.enabled }}
true
  {{- end -}}
{{- end }}

{{/*
Name of the PVC of a persistence block: its existingClaim, or the given default name.
Usage: include "immich.claimName" (dict "persistence" .Values.persistence.library "name" "..." )
*/}}
{{- define "immich.claimName" -}}
  {{- default .name .persistence.existingClaim }}
{{- end }}

{{/*
Volume of a persistence block: its PVC when enabled, otherwise an emptyDir.
Usage: include "immich.volume" (dict "volume" "library" "persistence" .Values.persistence.library "claimName" "...")
*/}}
{{- define "immich.volume" -}}
- name: {{ .volume }}
  {{- if .persistence.enabled }}
  persistentVolumeClaim:
    claimName: {{ .claimName }}
  {{- else }}
  emptyDir: {}
  {{- end }}
{{- end }}

{{/*
PersistentVolumeClaim for a persistence block.
Usage: include "immich.pvc" (dict "name" "..." "persistence" .Values.persistence.library "labels" "..." "context" $)
*/}}
{{- define "immich.pvc" -}}
{{- $p := .persistence }}
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: {{ .name }}
  namespace: {{ .context.Release.Namespace }}
  labels:
    {{- .labels | nindent 4 }}
  {{- $annotations := deepCopy (default (dict) $p.annotations) }}
  {{- if $p.keep }}
    {{- $_ := set $annotations "helm.sh/resource-policy" "keep" }}
  {{- end }}
  {{- with (include "immich.annotations" (dict "annotations" $annotations "context" .context)) }}
  annotations:
    {{- . | nindent 4 }}
  {{- end }}
spec:
  accessModes:
    - {{ $p.accessMode }}
  {{- with $p.storageClass }}
  storageClassName: {{ . }}
  {{- end }}
  resources:
    requests:
      storage: {{ $p.size }}
{{- end }}

{{/*
Every environment variable of the server container, as a YAML list. Each entry has:
  name        the variable name
  value       the value from the chart values, as a string ("" when not set)
  sensitive   true if an inline value belongs in the chart's Secret instead of its ConfigMap
  secretName  the existing Secret to read the variable from, if any
  secretKey   the key in that Secret
The ConfigMap, the Secret and the secretKeyRef variables of the server Deployment are rendered from this list.
*/}}
{{- define "immich.env" -}}
  {{- $i := .Values.immich }}
  {{- $env := list }}

  {{- /* General */}}
  {{- $env = append $env (dict "name" "TZ" "value" (include "immich.envString" $i.timezone)) }}
  {{- with (include "immich.configFile" . | fromYaml) }}
    {{- $env = append $env (dict "name" "IMMICH_CONFIG_FILE" "value" (printf "/config/%s" .key)) }}
  {{- end }}
  {{- if (include "immich.metricsEnabled" .) }}
    {{- $env = append $env (dict "name" "IMMICH_TELEMETRY_INCLUDE" "value" "all") }}
  {{- end }}

  {{- /* Machine learning */}}
  {{- $mlUrls := fromYamlArray (include "immich.machineLearningUrls" .) }}
  {{- if $mlUrls }}
    {{- $env = append $env (dict "name" "IMMICH_CONFIG_MACHINE_LEARNING_URLS" "value" (include "immich.envString" $mlUrls)) }}
  {{- else }}
    {{- $env = append $env (dict "name" "IMMICH_CONFIG_MACHINE_LEARNING_ENABLED" "value" "false") }}
  {{- end }}

  {{- /* Database */}}
  {{- $db := $i.database }}
  {{- $dbSecret := $db.existingSecret.name }}
  {{- if or $db.uri (and $dbSecret $db.existingSecret.uriKey) }}
    {{- $env = append $env (dict "name" "DB_URL" "value" (include "immich.envString" $db.uri) "sensitive" true "secretName" (ternary $dbSecret "" (not (empty $db.existingSecret.uriKey))) "secretKey" $db.existingSecret.uriKey) }}
  {{- else }}
    {{- $parts := list
      (list "DB_HOSTNAME" $db.host $db.existingSecret.hostKey false)
      (list "DB_PORT" $db.port $db.existingSecret.portKey false)
      (list "DB_DATABASE_NAME" $db.name $db.existingSecret.nameKey false)
      (list "DB_USERNAME" $db.username $db.existingSecret.usernameKey false)
      (list "DB_PASSWORD" $db.password $db.existingSecret.passwordKey true) }}
    {{- range $parts }}
      {{- $key := ternary (index . 2) "" (not (empty $dbSecret)) }}
      {{- $env = append $env (dict "name" (index . 0) "value" (include "immich.envString" (index . 1)) "sensitive" (index . 3) "secretName" (ternary $dbSecret "" (not (empty $key))) "secretKey" $key) }}
    {{- end }}
    {{- $env = append $env (dict "name" "DB_SSL_MODE" "value" (include "immich.envString" $db.sslMode)) }}
  {{- end }}
  {{- $env = append $env (dict "name" "DB_VECTOR_EXTENSION" "value" (include "immich.envString" $db.vectorExtension)) }}
  {{- if $db.skipMigrations }}
    {{- $env = append $env (dict "name" "DB_SKIP_MIGRATIONS" "value" "true") }}
  {{- end }}

  {{- /* Redis */}}
  {{- $redis := $i.redis }}
  {{- $redisSecret := $redis.existingSecret.name }}
  {{- if or $redis.uri (and $redisSecret $redis.existingSecret.uriKey) }}
    {{- $env = append $env (dict "name" "REDIS_URL" "value" (include "immich.redisUrl" .) "sensitive" true "secretName" (ternary $redisSecret "" (not (empty $redis.existingSecret.uriKey))) "secretKey" $redis.existingSecret.uriKey) }}
  {{- else }}
    {{- $parts := list
      (list "REDIS_HOSTNAME" $redis.host $redis.existingSecret.hostKey false)
      (list "REDIS_PORT" $redis.port "" false)
      (list "REDIS_DBINDEX" $redis.dbIndex "" false)
      (list "REDIS_USERNAME" $redis.username $redis.existingSecret.usernameKey false)
      (list "REDIS_PASSWORD" $redis.password $redis.existingSecret.passwordKey true) }}
    {{- range $parts }}
      {{- $key := ternary (index . 2) "" (not (empty $redisSecret)) }}
      {{- $env = append $env (dict "name" (index . 0) "value" (include "immich.envString" (index . 1)) "sensitive" (index . 3) "secretName" (ternary $redisSecret "" (not (empty $key))) "secretKey" $key) }}
    {{- end }}
  {{- end }}

  {{- toYaml $env }}
{{- end }}

{{/*
Return "true" if the chart needs to render its own Secret: at least one sensitive value is set inline.
*/}}
{{- define "immich.secretNeeded" -}}
  {{- range (fromYamlArray (include "immich.env" .)) }}
    {{- if and .sensitive (not .secretName) .value }}
true
      {{- break }}
    {{- end }}
  {{- end -}}
{{- end }}
