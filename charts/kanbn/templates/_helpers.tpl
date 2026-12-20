{{/*
Expand the name of the chart.
*/}}
{{- define "kanbn.name" -}}
  {{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "kanbn.fullname" -}}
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
{{- define "kanbn.chart" -}}
  {{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels, including commonLabels.
*/}}
{{- define "kanbn.labels" -}}
helm.sh/chart: {{ include "kanbn.chart" . }}
{{ include "kanbn.selectorLabels" . }}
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
{{- define "kanbn.selectorLabels" -}}
app.kubernetes.io/name: {{ include "kanbn.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Resource annotations: the resource's own annotations merged over commonAnnotations.
Usage: include "kanbn.annotations" (dict "annotations" .Values.foo.annotations "context" $)
*/}}
{{- define "kanbn.annotations" -}}
  {{- $annotations := merge (deepCopy (default (dict) .annotations)) (default (dict) .context.Values.commonAnnotations) }}
  {{- with $annotations }}
    {{- tpl (toYaml .) $.context }}
  {{- end }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "kanbn.serviceAccountName" -}}
  {{- if .Values.serviceAccount.create }}
    {{- default (include "kanbn.fullname" .) .Values.serviceAccount.name }}
  {{- else }}
    {{- default "default" .Values.serviceAccount.name }}
  {{- end }}
{{- end }}

{{/*
Container image reference for a component. The tag defaults to the chart appVersion.
Usage: include "kanbn.image" (dict "image" .Values.web.image "context" $)
*/}}
{{- define "kanbn.image" -}}
  {{- printf "%s:%s" .image.repository (.image.tag | default .context.Chart.AppVersion | toString) }}
{{- end }}

{{/*
Name of a component's resources (Deployment and Service).
Usage: include "kanbn.componentName" (dict "component" "web" "context" $)
*/}}
{{- define "kanbn.componentName" -}}
  {{- printf "%s-%s" (include "kanbn.fullname" .context | trunc 59 | trimSuffix "-") .component }}
{{- end }}

{{/*
Labels of a component's resources: the common labels plus app.kubernetes.io/component.
Usage: include "kanbn.componentLabels" (dict "component" "web" "context" $)
*/}}
{{- define "kanbn.componentLabels" -}}
{{ include "kanbn.labels" .context }}
app.kubernetes.io/component: {{ .component }}
{{- end }}

{{/*
Selector labels of a component.
Usage: include "kanbn.componentSelectorLabels" (dict "component" "web" "context" $)
*/}}
{{- define "kanbn.componentSelectorLabels" -}}
{{ include "kanbn.selectorLabels" .context }}
app.kubernetes.io/component: {{ .component }}
{{- end }}

{{/*
Internal URL of the API Service, used by the web container (KAN_API_URL).
*/}}
{{- define "kanbn.apiUrl" -}}
  {{- printf "http://%s:%v" (include "kanbn.componentName" (dict "component" "api" "context" .)) .Values.api.service.port }}
{{- end }}

{{/*
Convert a value to an environment variable string. Numbers are printed without an exponent, lists are joined
with commas.
*/}}
{{- define "kanbn.envString" -}}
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
Every Kan environment variable, as a YAML list. Each entry has:
  name        the variable name
  value       the value from the chart values, as a string ("" when not set)
  sensitive   true if an inline value belongs in the chart's Secret instead of its ConfigMap
  secretName  the existing Secret to read the variable from, if any
  secretKey   the key in that Secret
The ConfigMap, the Secret and the secretKeyRef variables of both Deployments are rendered from this list.
*/}}
{{- define "kanbn.env" -}}
  {{- $k := .Values.kan }}
  {{- $env := list }}

  {{- /* General */}}
  {{- $env = append $env (dict "name" "NEXT_PUBLIC_BASE_URL" "value" (include "kanbn.envString" $k.baseUrl)) }}
  {{- $env = append $env (dict "name" "LOG_LEVEL" "value" (include "kanbn.envString" $k.logLevel)) }}
  {{- $env = append $env (dict "name" "DISABLE_REALTIME_UPDATES" "value" (include "kanbn.envString" $k.disableRealtimeUpdates)) }}
  {{- $env = append $env (dict "name" "WEBHOOK_ALLOW_PRIVATE_IPS" "value" (include "kanbn.envString" $k.webhookAllowPrivateIps)) }}
  {{- $env = append $env (dict "name" "NEXT_PUBLIC_WHITE_LABEL_HIDE_POWERED_BY" "value" (include "kanbn.envString" $k.whiteLabelHidePoweredBy)) }}
  {{- $env = append $env (dict "name" "RATE_LIMIT_IP_HEADER" "value" (include "kanbn.envString" $k.rateLimitIpHeader)) }}
  {{- $env = append $env (dict "name" "KAN_ADMIN_API_KEY" "value" (include "kanbn.envString" $k.adminApiKey.value) "sensitive" true "secretName" $k.adminApiKey.existingSecret.name "secretKey" $k.adminApiKey.existingSecret.key) }}

  {{- /* Database and Redis */}}
  {{- $env = append $env (dict "name" "POSTGRES_URL" "value" (include "kanbn.envString" $k.database.url) "sensitive" true "secretName" $k.database.existingSecret.name "secretKey" $k.database.existingSecret.key) }}
  {{- $env = append $env (dict "name" "REDIS_URL" "value" (include "kanbn.envString" $k.redis.url) "sensitive" true "secretName" $k.redis.existingSecret.name "secretKey" $k.redis.existingSecret.key) }}

  {{- /* Auth */}}
  {{- $auth := $k.auth }}
  {{- $env = append $env (dict "name" "BETTER_AUTH_SECRET" "value" (include "kanbn.envString" $auth.secret) "sensitive" true "secretName" $auth.existingSecret.name "secretKey" $auth.existingSecret.key) }}
  {{- $env = append $env (dict "name" "NEXT_PUBLIC_ALLOW_CREDENTIALS" "value" (include "kanbn.envString" $auth.allowCredentials)) }}
  {{- $env = append $env (dict "name" "NEXT_PUBLIC_DISABLE_SIGN_UP" "value" (include "kanbn.envString" $auth.disableSignUp)) }}
  {{- $env = append $env (dict "name" "BETTER_AUTH_TRUSTED_ORIGINS" "value" (include "kanbn.envString" $auth.trustedOrigins)) }}
  {{- $env = append $env (dict "name" "BETTER_AUTH_ALLOWED_DOMAINS" "value" (include "kanbn.envString" $auth.allowedDomains)) }}
  {{- $env = append $env (dict "name" "BETTER_AUTH_COOKIE_DOMAIN" "value" (include "kanbn.envString" $auth.cookieDomain)) }}
  {{- $env = append $env (dict "name" "BETTER_AUTH_COOKIE_PREFIX" "value" (include "kanbn.envString" $auth.cookiePrefix)) }}

  {{- /* OIDC */}}
  {{- $oidc := $k.oidc }}
  {{- $env = append $env (dict "name" "OIDC_DISCOVERY_URL" "value" (include "kanbn.envString" $oidc.discoveryUrl)) }}
  {{- $env = append $env (dict "name" "OIDC_CLIENT_ID" "value" (include "kanbn.envString" $oidc.clientId) "secretName" $oidc.existingSecret.name "secretKey" $oidc.existingSecret.clientIdKey) }}
  {{- $env = append $env (dict "name" "OIDC_CLIENT_SECRET" "value" (include "kanbn.envString" $oidc.clientSecret) "sensitive" true "secretName" $oidc.existingSecret.name "secretKey" $oidc.existingSecret.clientSecretKey) }}

  {{- /* Social providers */}}
  {{- range $provider, $p := $k.providers }}
    {{- $prefix := upper $provider }}
    {{- $env = append $env (dict "name" (printf "%s_CLIENT_ID" $prefix) "value" (include "kanbn.envString" $p.clientId) "secretName" $p.existingSecret.name "secretKey" $p.existingSecret.clientIdKey) }}
    {{- $env = append $env (dict "name" (printf "%s_CLIENT_SECRET" $prefix) "value" (include "kanbn.envString" $p.clientSecret) "sensitive" true "secretName" $p.existingSecret.name "secretKey" $p.existingSecret.clientSecretKey) }}
    {{- if hasKey $p "appBundleIdentifier" }}
      {{- $env = append $env (dict "name" (printf "%s_APP_BUNDLE_IDENTIFIER" $prefix) "value" (include "kanbn.envString" $p.appBundleIdentifier)) }}
    {{- end }}
    {{- if hasKey $p "issuer" }}
      {{- $env = append $env (dict "name" (printf "%s_ISSUER" $prefix) "value" (include "kanbn.envString" $p.issuer)) }}
    {{- end }}
    {{- if hasKey $p "clientKey" }}
      {{- $env = append $env (dict "name" (printf "%s_CLIENT_KEY" $prefix) "value" (include "kanbn.envString" $p.clientKey)) }}
    {{- end }}
  {{- end }}

  {{- /* Email */}}
  {{- $email := $k.email }}
  {{- $smtp := $email.smtp }}
  {{- $env = append $env (dict "name" "NEXT_PUBLIC_DISABLE_EMAIL" "value" (include "kanbn.envString" $email.disabled)) }}
  {{- $env = append $env (dict "name" "EMAIL_FROM" "value" (include "kanbn.envString" $email.from)) }}
  {{- $env = append $env (dict "name" "SMTP_HOST" "value" (include "kanbn.envString" $smtp.host)) }}
  {{- $env = append $env (dict "name" "SMTP_PORT" "value" (include "kanbn.envString" $smtp.port)) }}
  {{- $env = append $env (dict "name" "SMTP_SECURE" "value" (include "kanbn.envString" $smtp.secure)) }}
  {{- $env = append $env (dict "name" "SMTP_REJECT_UNAUTHORIZED" "value" (include "kanbn.envString" $smtp.rejectUnauthorized)) }}
  {{- $env = append $env (dict "name" "SMTP_USER" "value" (include "kanbn.envString" $smtp.user) "secretName" $smtp.existingSecret.name "secretKey" $smtp.existingSecret.userKey) }}
  {{- $env = append $env (dict "name" "SMTP_PASSWORD" "value" (include "kanbn.envString" $smtp.password) "sensitive" true "secretName" $smtp.existingSecret.name "secretKey" $smtp.existingSecret.passwordKey) }}

  {{- /* Storage */}}
  {{- $s3 := $k.storage }}
  {{- $env = append $env (dict "name" "S3_REGION" "value" (include "kanbn.envString" $s3.region)) }}
  {{- $env = append $env (dict "name" "S3_ENDPOINT" "value" (include "kanbn.envString" $s3.endpoint)) }}
  {{- $env = append $env (dict "name" "S3_FORCE_PATH_STYLE" "value" (include "kanbn.envString" $s3.forcePathStyle)) }}
  {{- $env = append $env (dict "name" "S3_AVATAR_UPLOAD_LIMIT" "value" (include "kanbn.envString" $s3.avatarUploadLimit)) }}
  {{- $env = append $env (dict "name" "NEXT_PUBLIC_USE_VIRTUAL_HOSTED_URLS" "value" (include "kanbn.envString" $s3.useVirtualHostedUrls)) }}
  {{- $env = append $env (dict "name" "NEXT_PUBLIC_STORAGE_URL" "value" (include "kanbn.envString" $s3.publicUrl)) }}
  {{- $env = append $env (dict "name" "NEXT_PUBLIC_STORAGE_DOMAIN" "value" (include "kanbn.envString" $s3.domain)) }}
  {{- $env = append $env (dict "name" "NEXT_PUBLIC_AVATAR_BUCKET_NAME" "value" (include "kanbn.envString" $s3.avatarBucket)) }}
  {{- $env = append $env (dict "name" "NEXT_PUBLIC_ATTACHMENTS_BUCKET_NAME" "value" (include "kanbn.envString" $s3.attachmentsBucket)) }}
  {{- $env = append $env (dict "name" "S3_ACCESS_KEY_ID" "value" (include "kanbn.envString" $s3.accessKeyId) "sensitive" true "secretName" $s3.existingSecret.name "secretKey" $s3.existingSecret.accessKeyIdKey) }}
  {{- $env = append $env (dict "name" "S3_SECRET_ACCESS_KEY" "value" (include "kanbn.envString" $s3.secretAccessKey) "sensitive" true "secretName" $s3.existingSecret.name "secretKey" $s3.existingSecret.secretAccessKeyKey) }}

  {{- /* Trello */}}
  {{- $env = append $env (dict "name" "TRELLO_APP_API_KEY" "value" (include "kanbn.envString" $k.trello.apiKey) "sensitive" true "secretName" $k.trello.existingSecret.name "secretKey" $k.trello.existingSecret.key) }}

  {{- toYaml $env }}
{{- end }}

{{/*
Return "true" if the chart needs to render its own Secret: at least one sensitive value is set inline.
*/}}
{{- define "kanbn.secretNeeded" -}}
  {{- range (fromYamlArray (include "kanbn.env" .)) }}
    {{- if and .sensitive (not .secretName) .value }}
true
      {{- break }}
    {{- end }}
  {{- end -}}
{{- end }}
