{{/*
Expand the name of the chart.
*/}}
{{- define "mealie.name" -}}
  {{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "mealie.fullname" -}}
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
{{- define "mealie.chart" -}}
  {{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels, including commonLabels.
*/}}
{{- define "mealie.labels" -}}
helm.sh/chart: {{ include "mealie.chart" . }}
{{ include "mealie.selectorLabels" . }}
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
{{- define "mealie.selectorLabels" -}}
app.kubernetes.io/name: {{ include "mealie.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Resource annotations: the resource's own annotations merged over commonAnnotations.
Usage: include "mealie.annotations" (dict "annotations" .Values.foo.annotations "context" $)
*/}}
{{- define "mealie.annotations" -}}
  {{- $annotations := merge (deepCopy (default (dict) .annotations)) (default (dict) .context.Values.commonAnnotations) }}
  {{- with $annotations }}
    {{- tpl (toYaml .) $.context }}
  {{- end }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "mealie.serviceAccountName" -}}
  {{- if .Values.serviceAccount.create }}
    {{- default (include "mealie.fullname" .) .Values.serviceAccount.name }}
  {{- else }}
    {{- default "default" .Values.serviceAccount.name }}
  {{- end }}
{{- end }}

{{/*
Container image reference. The tag defaults to the chart appVersion.
*/}}
{{- define "mealie.image" -}}
  {{- printf "%s:%s" .Values.image.repository (.Values.image.tag | default .Chart.AppVersion | toString) }}
{{- end }}

{{/*
Name of the PersistentVolumeClaim holding the data directory.
*/}}
{{- define "mealie.claimName" -}}
  {{- default (printf "%s-data" (include "mealie.fullname" .)) .Values.persistence.existingClaim }}
{{- end }}

{{/*
Convert a value to an environment variable string. Numbers are printed without an exponent, booleans as
"true"/"false", and a missing value as an empty string.
*/}}
{{- define "mealie.envString" -}}
  {{- if or (kindIs "float64" .) (kindIs "int64" .) (kindIs "int" .) }}
    {{- int64 . }}
  {{- else if kindIs "invalid" . }}
  {{- else }}
    {{- toString . }}
  {{- end }}
{{- end }}

{{/*
Public URL of Mealie (BASE_URL): mealie.baseUrl without a trailing slash, otherwise the first HTTPRoute hostname
(https), otherwise the first Ingress host (https when the Ingress has TLS). Empty when none is set.
*/}}
{{- define "mealie.baseUrl" -}}
  {{- if .Values.mealie.baseUrl }}
    {{- tpl .Values.mealie.baseUrl . | trimSuffix "/" }}
  {{- else if and .Values.httpRoute.enabled .Values.httpRoute.hostnames }}
    {{- printf "https://%s" (tpl (first .Values.httpRoute.hostnames) .) }}
  {{- else if and .Values.ingress.enabled .Values.ingress.hosts }}
    {{- printf "%s://%s" (ternary "https" "http" (not (empty .Values.ingress.tls))) (tpl (first .Values.ingress.hosts).host .) }}
  {{- end }}
{{- end }}

{{/*
Environment variables of a settings group, appended to a list. Each part is a list of
  name, value, key in the group's existing Secret ("" for none), sensitive
A part is read from the existing Secret when the group's existingSecret name and the part's key are both set.
Usage: include "mealie.envParts" (dict "env" $env "secretName" "..." "parts" (list ...))
The result is the YAML of the extended list.
*/}}
{{- define "mealie.envParts" -}}
  {{- $env := .env }}
  {{- $secretName := .secretName }}
  {{- range .parts }}
    {{- $key := ternary (index . 2) "" (not (empty $secretName)) }}
    {{- $env = append $env (dict
      "name" (index . 0)
      "value" (include "mealie.envString" (index . 1))
      "sensitive" (index . 3)
      "secretName" (ternary $secretName "" (not (empty $key)))
      "secretKey" $key) }}
  {{- end }}
  {{- toYaml $env }}
{{- end }}

{{/*
Every environment variable of the Mealie container, as a YAML list. Each entry has:
  name        the variable name
  value       the value from the chart values, as a string ("" when not set)
  sensitive   true if an inline value belongs in the chart's Secret instead of its ConfigMap
  secretName  the existing Secret to read the variable from, if any
  secretKey   the key in that Secret
The ConfigMap, the Secret and the secretKeyRef variables of the Deployment are rendered from this list.
*/}}
{{- define "mealie.env" -}}
  {{- $m := .Values.mealie }}
  {{- $env := list }}

  {{- /* General */}}
  {{- $env = append $env (dict "name" "BASE_URL" "value" (include "mealie.baseUrl" .)) }}
  {{- $env = append $env (dict "name" "TZ" "value" (include "mealie.envString" $m.timezone)) }}
  {{- $env = append $env (dict "name" "ALLOW_SIGNUP" "value" (include "mealie.envString" $m.allowSignup)) }}

  {{- /* Database */}}
  {{- $db := $m.database }}
  {{- $env = append $env (dict "name" "DB_ENGINE" "value" (include "mealie.envString" $db.engine)) }}
  {{- if eq $db.engine "postgres" }}
    {{- $dbSecret := $db.existingSecret.name }}
    {{- if or $db.uri (and $dbSecret $db.existingSecret.uriKey) }}
      {{- $env = include "mealie.envParts" (dict "env" $env "secretName" $dbSecret "parts" (list
        (list "POSTGRES_URL_OVERRIDE" $db.uri $db.existingSecret.uriKey true))) | fromYamlArray }}
    {{- else }}
      {{- $env = include "mealie.envParts" (dict "env" $env "secretName" $dbSecret "parts" (list
        (list "POSTGRES_SERVER" $db.host $db.existingSecret.hostKey false)
        (list "POSTGRES_PORT" $db.port $db.existingSecret.portKey false)
        (list "POSTGRES_DB" $db.name $db.existingSecret.nameKey false)
        (list "POSTGRES_USER" $db.username $db.existingSecret.usernameKey false)
        (list "POSTGRES_PASSWORD" $db.password $db.existingSecret.passwordKey true))) | fromYamlArray }}
    {{- end }}
  {{- end }}

  {{- /* SMTP */}}
  {{- $smtp := $m.smtp }}
  {{- if $smtp.enabled }}
    {{- $env = include "mealie.envParts" (dict "env" $env "secretName" $smtp.existingSecret.name "parts" (list
      (list "SMTP_HOST" $smtp.host "" false)
      (list "SMTP_PORT" $smtp.port "" false)
      (list "SMTP_AUTH_STRATEGY" $smtp.authStrategy "" false)
      (list "SMTP_FROM_NAME" $smtp.fromName "" false)
      (list "SMTP_FROM_EMAIL" $smtp.fromEmail "" false)
      (list "SMTP_USER" $smtp.username $smtp.existingSecret.usernameKey false)
      (list "SMTP_PASSWORD" $smtp.password $smtp.existingSecret.passwordKey true))) | fromYamlArray }}
  {{- end }}

  {{- /* OIDC */}}
  {{- $oidc := $m.oidc }}
  {{- if $oidc.enabled }}
    {{- $env = include "mealie.envParts" (dict "env" $env "secretName" $oidc.existingSecret.name "parts" (list
      (list "OIDC_AUTH_ENABLED" true "" false)
      (list "OIDC_CONFIGURATION_URL" $oidc.configurationUrl "" false)
      (list "OIDC_CLIENT_ID" $oidc.clientId $oidc.existingSecret.clientIdKey false)
      (list "OIDC_CLIENT_SECRET" $oidc.clientSecret $oidc.existingSecret.clientSecretKey true)
      (list "OIDC_PROVIDER_NAME" $oidc.providerName "" false)
      (list "OIDC_SIGNUP_ENABLED" $oidc.signupEnabled "" false)
      (list "OIDC_AUTO_REDIRECT" $oidc.autoRedirect "" false)
      (list "OIDC_USER_GROUP" $oidc.userGroup "" false)
      (list "OIDC_ADMIN_GROUP" $oidc.adminGroup "" false))) | fromYamlArray }}
  {{- end }}

  {{- /* LDAP */}}
  {{- $ldap := $m.ldap }}
  {{- if $ldap.enabled }}
    {{- $env = include "mealie.envParts" (dict "env" $env "secretName" $ldap.existingSecret.name "parts" (list
      (list "LDAP_AUTH_ENABLED" true "" false)
      (list "LDAP_SERVER_URL" $ldap.serverUrl "" false)
      (list "LDAP_BASE_DN" $ldap.baseDn "" false)
      (list "LDAP_QUERY_BIND" $ldap.queryBind "" false)
      (list "LDAP_QUERY_PASSWORD" $ldap.queryPassword $ldap.existingSecret.queryPasswordKey true)
      (list "LDAP_USER_FILTER" $ldap.userFilter "" false)
      (list "LDAP_ADMIN_FILTER" $ldap.adminFilter "" false)
      (list "LDAP_ID_ATTRIBUTE" $ldap.idAttribute "" false)
      (list "LDAP_NAME_ATTRIBUTE" $ldap.nameAttribute "" false)
      (list "LDAP_MAIL_ATTRIBUTE" $ldap.mailAttribute "" false)
      (list "LDAP_ENABLE_STARTTLS" $ldap.startTls "" false)
      (list "LDAP_TLS_INSECURE" $ldap.tlsInsecure "" false))) | fromYamlArray }}
  {{- end }}

  {{- toYaml $env }}
{{- end }}

{{/*
Return "true" if the chart needs to render its own Secret: at least one sensitive value is set inline.
*/}}
{{- define "mealie.secretNeeded" -}}
  {{- range (fromYamlArray (include "mealie.env" .)) }}
    {{- if and .sensitive (not .secretName) .value }}
true
      {{- break }}
    {{- end }}
  {{- end -}}
{{- end }}
