{{/*
Expand the name of the chart.
*/}}
{{- define "opencloud.name" -}}
  {{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "opencloud.fullname" -}}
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
{{- define "opencloud.chart" -}}
  {{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels, including commonLabels.
*/}}
{{- define "opencloud.labels" -}}
helm.sh/chart: {{ include "opencloud.chart" . }}
{{ include "opencloud.selectorLabels" . }}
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
{{- define "opencloud.selectorLabels" -}}
app.kubernetes.io/name: {{ include "opencloud.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Resource annotations: the resource's own annotations merged over commonAnnotations.
Usage: include "opencloud.annotations" (dict "annotations" .Values.foo.annotations "context" $)
*/}}
{{- define "opencloud.annotations" -}}
  {{- $annotations := merge (deepCopy (default (dict) .annotations)) (default (dict) .context.Values.commonAnnotations) }}
  {{- with $annotations }}
    {{- tpl (toYaml .) $.context }}
  {{- end }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "opencloud.serviceAccountName" -}}
  {{- if .Values.serviceAccount.create }}
    {{- default (include "opencloud.fullname" .) .Values.serviceAccount.name }}
  {{- else }}
    {{- default "default" .Values.serviceAccount.name }}
  {{- end }}
{{- end }}

{{/*
Container image reference. The tag defaults to the chart appVersion.
Usage: include "opencloud.image" (dict "image" .Values.image "context" $)
*/}}
{{- define "opencloud.image" -}}
  {{- printf "%s:%s" .image.repository (.image.tag | default .context.Chart.AppVersion | toString) }}
{{- end }}

{{/*
Name of a component's resources (Deployment, Service, PVC). The OpenCloud server itself uses the fullname.
Usage: include "opencloud.componentName" (dict "component" "tika" "context" $)
*/}}
{{- define "opencloud.componentName" -}}
  {{- printf "%s-%s" (include "opencloud.fullname" .context | trunc (int (sub 62 (len .component))) | trimSuffix "-") .component }}
{{- end }}

{{/*
Labels of a component's resources: the common labels plus app.kubernetes.io/component.
Usage: include "opencloud.componentLabels" (dict "component" "tika" "context" $)
*/}}
{{- define "opencloud.componentLabels" -}}
{{ include "opencloud.labels" .context }}
app.kubernetes.io/component: {{ .component }}
{{- end }}

{{/*
Selector labels of a component.
Usage: include "opencloud.componentSelectorLabels" (dict "component" "tika" "context" $)
*/}}
{{- define "opencloud.componentSelectorLabels" -}}
{{ include "opencloud.selectorLabels" .context }}
app.kubernetes.io/component: {{ .component }}
{{- end }}

{{/*
Internal URL of a component's Service.
Usage: include "opencloud.componentUrl" (dict "component" "tika" "port" .Values.tika.service.port "context" $)
*/}}
{{- define "opencloud.componentUrl" -}}
  {{- printf "%s://%s:%v" (default "http" .scheme) (include "opencloud.componentName" .) .port }}
{{- end }}

{{/*
Internal URL of the OpenCloud Service.
*/}}
{{- define "opencloud.serverUrl" -}}
  {{- printf "http://%s:%v" (include "opencloud.fullname" .) .Values.service.port }}
{{- end }}

{{/*
Origin (scheme://host[:port]) of a URL, with a trailing slash, as used in the Content Security Policy.
Usage: include "opencloud.origin" "https://keycloak.example.com/realms/opencloud"
*/}}
{{- define "opencloud.origin" -}}
  {{- $u := urlParse . }}
  {{- printf "%s://%s/" $u.scheme $u.host }}
{{- end }}

{{/*
Host (host[:port]) of a URL.
Usage: include "opencloud.host" .Values.opencloud.url
*/}}
{{- define "opencloud.host" -}}
  {{- (urlParse .).host }}
{{- end }}

{{/*
Name of the OpenCloud data PVC.
*/}}
{{- define "opencloud.claimName" -}}
  {{- default (printf "%s-data" (include "opencloud.fullname" .)) .Values.persistence.existingClaim }}
{{- end }}

{{/*
Return "true" if the built-in user directory (idm) is used.
*/}}
{{- define "opencloud.builtinIdm" -}}
  {{- if not .Values.opencloud.ldap.enabled }}
true
  {{- end -}}
{{- end }}

{{/*
Return "true" if the metrics Service is created.
*/}}
{{- define "opencloud.metricsServiceEnabled" -}}
  {{- if or .Values.metrics.service.enabled .Values.metrics.serviceMonitor.enabled }}
true
  {{- end -}}
{{- end }}

{{/*
Name of the Secret holding the Collabora admin credentials.
*/}}
{{- define "opencloud.collaboraSecretName" -}}
  {{- default (include "opencloud.componentName" (dict "component" "collabora" "context" .)) .Values.collabora.admin.existingSecret.name }}
{{- end }}

{{/*
Convert a value to an environment variable string. Numbers are printed without an exponent, lists are joined
with commas.
*/}}
{{- define "opencloud.envString" -}}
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
Services added to (OC_ADD_RUN_SERVICES) and excluded from (OC_EXCLUDE_RUN_SERVICES) the OpenCloud process, as a
YAML object with the keys "add" and "exclude".
*/}}
{{- define "opencloud.runServices" -}}
  {{- $oc := .Values.opencloud }}
  {{- $add := list }}
  {{- $exclude := list }}
  {{- if $oc.smtp.host }}
    {{- $add = append $add "notifications" }}
  {{- end }}
  {{- if .Values.clamav.enabled }}
    {{- $add = append $add "antivirus" }}
  {{- end }}
  {{- if .Values.collabora.enabled }}
    {{- $add = append $add "collaboration" }}
  {{- end }}
  {{- if $oc.ldap.enabled }}
    {{- $exclude = append $exclude "idm" }}
  {{- end }}
  {{- if $oc.oidc.enabled }}
    {{- $exclude = append $exclude "idp" }}
  {{- end }}
  {{- if or .Values.thumbnails.enabled .Values.imagor.enabled }}
    {{- $exclude = append $exclude "thumbnails" }}
  {{- end }}
add: {{ concat $add $oc.additionalServices | uniq | toJson }}
exclude: {{ concat $exclude $oc.excludedServices | uniq | toJson }}
{{- end }}

{{/*
Every OpenCloud environment variable, as a YAML list. Each entry has:
  name        the variable name
  value       the value from the chart values, as a string ("" when not set)
  sensitive   true if an inline value belongs in the chart's Secret instead of its ConfigMap
  secretName  the existing Secret to read the variable from, if any
  secretKey   the key in that Secret
The ConfigMap, the Secret and the secretKeyRef variables of the OpenCloud Deployment are rendered from this list.
*/}}
{{- define "opencloud.env" -}}
  {{- $oc := .Values.opencloud }}
  {{- $env := list }}
  {{- $run := fromYaml (include "opencloud.runServices" .) }}

  {{- /* General */}}
  {{- $env = append $env (dict "name" "OC_URL" "value" (include "opencloud.envString" $oc.url)) }}
  {{- $env = append $env (dict "name" "OC_INSECURE" "value" (include "opencloud.envString" $oc.insecure)) }}
  {{- $env = append $env (dict "name" "OC_LOG_LEVEL" "value" (include "opencloud.envString" $oc.logLevel)) }}
  {{- $env = append $env (dict "name" "OC_LOG_PRETTY" "value" (include "opencloud.envString" $oc.logPretty)) }}
  {{- $env = append $env (dict "name" "OC_LOG_COLOR" "value" (include "opencloud.envString" $oc.logPretty)) }}
  {{- $env = append $env (dict "name" "OC_DEFAULT_LANGUAGE" "value" (include "opencloud.envString" $oc.defaultLanguage)) }}
  {{- $env = append $env (dict "name" "OC_TRUSTED_PROXIES" "value" (include "opencloud.envString" $oc.trustedProxies)) }}
  {{- $env = append $env (dict "name" "OC_GRPC_MAX_RECEIVED_MESSAGE_SIZE" "value" (include "opencloud.envString" $oc.grpcMaxReceivedMessageSize)) }}
  {{- $env = append $env (dict "name" "OC_ADD_RUN_SERVICES" "value" (include "opencloud.envString" $run.add)) }}
  {{- $env = append $env (dict "name" "OC_EXCLUDE_RUN_SERVICES" "value" (include "opencloud.envString" $run.exclude)) }}
  {{- $env = append $env (dict "name" "FRONTEND_CHECK_FOR_UPDATES" "value" (include "opencloud.envString" $oc.checkForUpdates)) }}
  {{- $env = append $env (dict "name" "FRONTEND_ARCHIVER_MAX_SIZE" "value" (include "opencloud.envString" $oc.archiverMaxSize)) }}
  {{- $env = append $env (dict "name" "PROXY_ENABLE_BASIC_AUTH" "value" (include "opencloud.envString" $oc.enableBasicAuth)) }}

  {{- /* Proxy: plain HTTP behind the Ingress, debug server reachable for probes and metrics */}}
  {{- $env = append $env (dict "name" "PROXY_TLS" "value" "false") }}
  {{- $env = append $env (dict "name" "PROXY_HTTP_ADDR" "value" "0.0.0.0:9200") }}
  {{- $env = append $env (dict "name" "PROXY_DEBUG_ADDR" "value" "0.0.0.0:9205") }}
  {{- $env = append $env (dict "name" "PROXY_CSP_CONFIG_FILE_LOCATION" "value" "/etc/opencloud/csp.yaml") }}
  {{- $token := .Values.metrics.token }}
  {{- $env = append $env (dict "name" "PROXY_DEBUG_TOKEN" "value" (include "opencloud.envString" $token.value) "sensitive" true "secretName" $token.existingSecret.name "secretKey" $token.existingSecret.key) }}

  {{- /* IDs */}}
  {{- $ids := $oc.ids }}
  {{- $env = append $env (dict "name" "OC_SYSTEM_USER_ID" "value" (include "opencloud.envString" $ids.systemUser)) }}
  {{- $env = append $env (dict "name" "OC_SERVICE_ACCOUNT_ID" "value" (include "opencloud.envString" $ids.serviceAccount)) }}
  {{- $env = append $env (dict "name" "STORAGE_USERS_MOUNT_ID" "value" (include "opencloud.envString" $ids.storageUsersMount)) }}
  {{- $env = append $env (dict "name" "GATEWAY_STORAGE_USERS_MOUNT_ID" "value" (include "opencloud.envString" $ids.storageUsersMount)) }}
  {{- $env = append $env (dict "name" "GRAPH_APPLICATION_ID" "value" (include "opencloud.envString" $ids.graphApplication)) }}
  {{- $env = append $env (dict "name" "OC_ADMIN_USER_ID" "value" (include "opencloud.envString" $ids.adminUser)) }}

  {{- /* Internal secrets */}}
  {{- $s := $oc.secrets }}
  {{- $se := $s.existingSecret }}
  {{- $env = append $env (dict "name" "OC_JWT_SECRET" "value" (include "opencloud.envString" $s.jwtSecret) "sensitive" true "secretName" $se.name "secretKey" $se.jwtSecretKey) }}
  {{- $env = append $env (dict "name" "OC_TRANSFER_SECRET" "value" (include "opencloud.envString" $s.transferSecret) "sensitive" true "secretName" $se.name "secretKey" $se.transferSecretKey) }}
  {{- $env = append $env (dict "name" "OC_MACHINE_AUTH_API_KEY" "value" (include "opencloud.envString" $s.machineAuthApiKey) "sensitive" true "secretName" $se.name "secretKey" $se.machineAuthApiKeyKey) }}
  {{- $env = append $env (dict "name" "OC_SYSTEM_USER_API_KEY" "value" (include "opencloud.envString" $s.systemUserApiKey) "sensitive" true "secretName" $se.name "secretKey" $se.systemUserApiKeyKey) }}
  {{- $env = append $env (dict "name" "OC_SERVICE_ACCOUNT_SECRET" "value" (include "opencloud.envString" $s.serviceAccountSecret) "sensitive" true "secretName" $se.name "secretKey" $se.serviceAccountSecretKey) }}
  {{- $env = append $env (dict "name" "OC_URL_SIGNING_SECRET" "value" (include "opencloud.envString" $s.urlSigningSecret) "sensitive" true "secretName" $se.name "secretKey" $se.urlSigningSecretKey) }}
  {{- if .Values.collabora.enabled }}
    {{- $env = append $env (dict "name" "COLLABORATION_WOPI_SECRET" "value" (include "opencloud.envString" $s.wopiSecret) "sensitive" true "secretName" $se.name "secretKey" $se.wopiSecretKey) }}
  {{- end }}

  {{- /* Built-in user directory: the services bind to the embedded LDAP server with the idm service users */}}
  {{- if (include "opencloud.builtinIdm" .) }}
    {{- $idm := $oc.idm }}
    {{- $ie := $idm.existingSecret }}
    {{- $env = append $env (dict "name" "IDM_CREATE_DEMO_USERS" "value" (include "opencloud.envString" $idm.createDemoUsers)) }}
    {{- $env = append $env (dict "name" "IDM_ADMIN_PASSWORD" "value" (include "opencloud.envString" $idm.adminPassword) "sensitive" true "secretName" $ie.name "secretKey" $ie.adminPasswordKey) }}
    {{- range $name := list "IDM_SVC_PASSWORD" "GRAPH_LDAP_BIND_PASSWORD" }}
      {{- $env = append $env (dict "name" $name "value" (include "opencloud.envString" $idm.servicePassword) "sensitive" true "secretName" $ie.name "secretKey" $ie.servicePasswordKey) }}
    {{- end }}
    {{- range $name := list "IDM_REVASVC_PASSWORD" "USERS_LDAP_BIND_PASSWORD" "GROUPS_LDAP_BIND_PASSWORD" "AUTH_BASIC_LDAP_BIND_PASSWORD" }}
      {{- $env = append $env (dict "name" $name "value" (include "opencloud.envString" $idm.revaServicePassword) "sensitive" true "secretName" $ie.name "secretKey" $ie.revaServicePasswordKey) }}
    {{- end }}
    {{- range $name := list "IDM_IDPSVC_PASSWORD" "IDP_LDAP_BIND_PASSWORD" }}
      {{- $env = append $env (dict "name" $name "value" (include "opencloud.envString" $idm.idpServicePassword) "sensitive" true "secretName" $ie.name "secretKey" $ie.idpServicePasswordKey) }}
    {{- end }}
  {{- end }}

  {{- /* External LDAP */}}
  {{- $ldap := $oc.ldap }}
  {{- if $ldap.enabled }}
    {{- $env = append $env (dict "name" "OC_LDAP_URI" "value" (include "opencloud.envString" $ldap.uri)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_INSECURE" "value" (include "opencloud.envString" $ldap.insecure)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_CACERT" "value" (include "opencloud.envString" $ldap.caCert)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_BIND_DN" "value" (include "opencloud.envString" $ldap.bindDn)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_BIND_PASSWORD" "value" (include "opencloud.envString" $ldap.bindPassword) "sensitive" true "secretName" $ldap.existingSecret.name "secretKey" $ldap.existingSecret.key) }}
    {{- $env = append $env (dict "name" "OC_LDAP_USER_BASE_DN" "value" (include "opencloud.envString" $ldap.userBaseDn)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_GROUP_BASE_DN" "value" (include "opencloud.envString" $ldap.groupBaseDn)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_USER_FILTER" "value" (include "opencloud.envString" $ldap.userFilter)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_GROUP_FILTER" "value" (include "opencloud.envString" $ldap.groupFilter)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_USER_OBJECTCLASS" "value" (include "opencloud.envString" $ldap.userObjectClass)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_GROUP_OBJECTCLASS" "value" (include "opencloud.envString" $ldap.groupObjectClass)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_USER_SCHEMA_ID" "value" (include "opencloud.envString" $ldap.userIdAttribute)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_GROUP_SCHEMA_ID" "value" (include "opencloud.envString" $ldap.groupIdAttribute)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_USER_SCHEMA_USERNAME" "value" (include "opencloud.envString" $ldap.usernameAttribute)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_USER_SCHEMA_MAIL" "value" (include "opencloud.envString" $ldap.mailAttribute)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_USER_SCHEMA_DISPLAYNAME" "value" (include "opencloud.envString" $ldap.displayNameAttribute)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_SERVER_WRITE_ENABLED" "value" (include "opencloud.envString" $ldap.writeEnabled)) }}
    {{- $env = append $env (dict "name" "GRAPH_LDAP_GROUP_CREATE_BASE_DN" "value" (include "opencloud.envString" $ldap.groupCreateBaseDn)) }}
    {{- $env = append $env (dict "name" "OC_LDAP_DISABLE_USER_MECHANISM" "value" (include "opencloud.envString" $ldap.disableUserMechanism)) }}
    {{- $env = append $env (dict "name" "GRAPH_LDAP_SERVER_UUID" "value" (include "opencloud.envString" $ldap.serverUuid)) }}
    {{- $env = append $env (dict "name" "GRAPH_LDAP_REFINT_ENABLED" "value" (include "opencloud.envString" $ldap.refintEnabled)) }}
    {{- $env = append $env (dict "name" "FRONTEND_READONLY_USER_ATTRIBUTES" "value" (include "opencloud.envString" $ldap.readOnlyAttributes)) }}
  {{- end }}

  {{- /* External OIDC provider */}}
  {{- $oidc := $oc.oidc }}
  {{- if $oidc.enabled }}
    {{- $scopes := join " " $oidc.scopes }}
    {{- $env = append $env (dict "name" "OC_OIDC_ISSUER" "value" (include "opencloud.envString" $oidc.issuer)) }}
    {{- $env = append $env (dict "name" "WEB_OIDC_CLIENT_ID" "value" (include "opencloud.envString" $oidc.webClientId)) }}
    {{- $env = append $env (dict "name" "WEB_OIDC_SCOPE" "value" $scopes) }}
    {{- $env = append $env (dict "name" "WEBFINGER_WEB_OIDC_CLIENT_ID" "value" (include "opencloud.envString" $oidc.webClientId)) }}
    {{- $env = append $env (dict "name" "WEBFINGER_WEB_OIDC_CLIENT_SCOPES" "value" (join "," $oidc.scopes)) }}
    {{- range $client, $c := $oidc.clients }}
      {{- $prefix := printf "WEBFINGER_%s_OIDC_CLIENT" (upper $client) }}
      {{- $env = append $env (dict "name" (printf "%s_ID" $prefix) "value" (include "opencloud.envString" $c.id)) }}
      {{- $env = append $env (dict "name" (printf "%s_SCOPES" $prefix) "value" (include "opencloud.envString" $c.scopes)) }}
    {{- end }}
    {{- $env = append $env (dict "name" "PROXY_OIDC_REWRITE_WELLKNOWN" "value" (include "opencloud.envString" $oidc.rewriteWellKnown)) }}
    {{- $env = append $env (dict "name" "PROXY_OIDC_ACCESS_TOKEN_VERIFY_METHOD" "value" (include "opencloud.envString" $oidc.accessTokenVerifyMethod)) }}
    {{- $env = append $env (dict "name" "PROXY_USER_OIDC_CLAIM" "value" (include "opencloud.envString" $oidc.userClaim)) }}
    {{- $env = append $env (dict "name" "PROXY_USER_CS3_CLAIM" "value" (include "opencloud.envString" $oidc.userCs3Claim)) }}
    {{- $env = append $env (dict "name" "PROXY_AUTOPROVISION_ACCOUNTS" "value" (include "opencloud.envString" $oidc.autoprovisionAccounts)) }}
    {{- $env = append $env (dict "name" "PROXY_AUTOPROVISION_CLAIM_USERNAME" "value" (include "opencloud.envString" $oidc.autoprovisionClaimUsername)) }}
    {{- $env = append $env (dict "name" "GRAPH_USERNAME_MATCH" "value" (include "opencloud.envString" $oidc.usernameMatch)) }}
    {{- $env = append $env (dict "name" "WEB_OPTION_ACCOUNT_EDIT_LINK_HREF" "value" (include "opencloud.envString" $oidc.accountEditUrl)) }}
    {{- $env = append $env (dict "name" "PROXY_ROLE_ASSIGNMENT_DRIVER" "value" (include "opencloud.envString" $oidc.roleAssignment.driver)) }}
    {{- $env = append $env (dict "name" "PROXY_ROLE_ASSIGNMENT_OIDC_CLAIM" "value" (include "opencloud.envString" $oidc.roleAssignment.claim)) }}
    {{- $env = append $env (dict "name" "GRAPH_ASSIGN_DEFAULT_USER_ROLE" "value" (include "opencloud.envString" (and (eq $oidc.roleAssignment.driver "default") $oidc.roleAssignment.assignDefaultUserRole))) }}
    {{- /* Roles come from the provider, not from the default assignment of the built-in admin user */}}
    {{- $env = append $env (dict "name" "SETTINGS_SETUP_DEFAULT_ASSIGNMENTS" "value" "false") }}
  {{- end }}

  {{- /* S3 storage */}}
  {{- $s3 := $oc.storage.s3 }}
  {{- if $s3.enabled }}
    {{- $env = append $env (dict "name" "STORAGE_USERS_DRIVER" "value" "decomposeds3") }}
    {{- $env = append $env (dict "name" "STORAGE_SYSTEM_DRIVER" "value" "decomposed") }}
    {{- $env = append $env (dict "name" "STORAGE_USERS_DECOMPOSEDS3_ENDPOINT" "value" (include "opencloud.envString" $s3.endpoint)) }}
    {{- $env = append $env (dict "name" "STORAGE_USERS_DECOMPOSEDS3_REGION" "value" (include "opencloud.envString" $s3.region)) }}
    {{- $env = append $env (dict "name" "STORAGE_USERS_DECOMPOSEDS3_BUCKET" "value" (include "opencloud.envString" $s3.bucket)) }}
    {{- $env = append $env (dict "name" "STORAGE_USERS_DECOMPOSEDS3_ACCESS_KEY" "value" (include "opencloud.envString" $s3.accessKey) "sensitive" true "secretName" $s3.existingSecret.name "secretKey" $s3.existingSecret.accessKeyKey) }}
    {{- $env = append $env (dict "name" "STORAGE_USERS_DECOMPOSEDS3_SECRET_KEY" "value" (include "opencloud.envString" $s3.secretKey) "sensitive" true "secretName" $s3.existingSecret.name "secretKey" $s3.existingSecret.secretKeyKey) }}
  {{- end }}

  {{- /* OpenSearch */}}
  {{- $os := $oc.search.opensearch }}
  {{- if $os.enabled }}
    {{- $env = append $env (dict "name" "SEARCH_ENGINE_TYPE" "value" "open-search") }}
    {{- $env = append $env (dict "name" "SEARCH_ENGINE_OPEN_SEARCH_CLIENT_ADDRESSES" "value" (include "opencloud.envString" $os.addresses)) }}
    {{- $env = append $env (dict "name" "SEARCH_ENGINE_OPEN_SEARCH_RESOURCE_INDEX_NAME" "value" (include "opencloud.envString" $os.indexName)) }}
    {{- $env = append $env (dict "name" "SEARCH_ENGINE_OPEN_SEARCH_CLIENT_INSECURE" "value" (include "opencloud.envString" $os.insecure)) }}
    {{- $env = append $env (dict "name" "SEARCH_ENGINE_OPEN_SEARCH_CLIENT_CA_CERT" "value" (include "opencloud.envString" $os.caCert)) }}
    {{- $env = append $env (dict "name" "SEARCH_ENGINE_OPEN_SEARCH_CLIENT_USERNAME" "value" (include "opencloud.envString" $os.username) "secretName" $os.existingSecret.name "secretKey" $os.existingSecret.usernameKey) }}
    {{- $env = append $env (dict "name" "SEARCH_ENGINE_OPEN_SEARCH_CLIENT_PASSWORD" "value" (include "opencloud.envString" $os.password) "sensitive" true "secretName" $os.existingSecret.name "secretKey" $os.existingSecret.passwordKey) }}
  {{- end }}

  {{- /* SMTP */}}
  {{- $smtp := $oc.smtp }}
  {{- if $smtp.host }}
    {{- $env = append $env (dict "name" "NOTIFICATIONS_SMTP_HOST" "value" (include "opencloud.envString" $smtp.host)) }}
    {{- $env = append $env (dict "name" "NOTIFICATIONS_SMTP_PORT" "value" (include "opencloud.envString" $smtp.port)) }}
    {{- $env = append $env (dict "name" "NOTIFICATIONS_SMTP_SENDER" "value" (include "opencloud.envString" $smtp.sender)) }}
    {{- $env = append $env (dict "name" "NOTIFICATIONS_SMTP_ENCRYPTION" "value" (include "opencloud.envString" $smtp.encryption)) }}
    {{- $env = append $env (dict "name" "NOTIFICATIONS_SMTP_AUTHENTICATION" "value" (include "opencloud.envString" $smtp.authentication)) }}
    {{- $env = append $env (dict "name" "NOTIFICATIONS_SMTP_INSECURE" "value" (include "opencloud.envString" $smtp.insecure)) }}
    {{- $env = append $env (dict "name" "NOTIFICATIONS_SMTP_USERNAME" "value" (include "opencloud.envString" $smtp.username) "secretName" $smtp.existingSecret.name "secretKey" $smtp.existingSecret.usernameKey) }}
    {{- $env = append $env (dict "name" "NOTIFICATIONS_SMTP_PASSWORD" "value" (include "opencloud.envString" $smtp.password) "sensitive" true "secretName" $smtp.existingSecret.name "secretKey" $smtp.existingSecret.passwordKey) }}
  {{- end }}

  {{- /* Sharing and password policy */}}
  {{- $env = append $env (dict "name" "OC_SHARING_PUBLIC_SHARE_MUST_HAVE_PASSWORD" "value" (include "opencloud.envString" $oc.sharing.publicShareMustHavePassword)) }}
  {{- $env = append $env (dict "name" "OC_SHARING_PUBLIC_WRITEABLE_SHARE_MUST_HAVE_PASSWORD" "value" (include "opencloud.envString" $oc.sharing.publicWriteableShareMustHavePassword)) }}
  {{- $pp := $oc.passwordPolicy }}
  {{- $env = append $env (dict "name" "OC_PASSWORD_POLICY_DISABLED" "value" (include "opencloud.envString" $pp.disabled)) }}
  {{- $env = append $env (dict "name" "OC_PASSWORD_POLICY_MIN_CHARACTERS" "value" (include "opencloud.envString" $pp.minCharacters)) }}
  {{- $env = append $env (dict "name" "OC_PASSWORD_POLICY_MIN_LOWERCASE_CHARACTERS" "value" (include "opencloud.envString" $pp.minLowercaseCharacters)) }}
  {{- $env = append $env (dict "name" "OC_PASSWORD_POLICY_MIN_UPPERCASE_CHARACTERS" "value" (include "opencloud.envString" $pp.minUppercaseCharacters)) }}
  {{- $env = append $env (dict "name" "OC_PASSWORD_POLICY_MIN_DIGITS" "value" (include "opencloud.envString" $pp.minDigits)) }}
  {{- $env = append $env (dict "name" "OC_PASSWORD_POLICY_MIN_SPECIAL_CHARACTERS" "value" (include "opencloud.envString" $pp.minSpecialCharacters)) }}
  {{- if $pp.bannedPasswords }}
    {{- $env = append $env (dict "name" "OC_PASSWORD_POLICY_BANNED_PASSWORDS_LIST" "value" "/etc/opencloud/banned-password-list.txt") }}
  {{- end }}

  {{- /* Thumbnails */}}
  {{- if .Values.thumbnails.enabled }}
    {{- $env = append $env (dict "name" "WEBDAV_THUMBNAILS_GENERATOR_URL" "value" (include "opencloud.componentUrl" (dict "component" "thumbnails" "port" .Values.thumbnails.service.port "context" $))) }}
  {{- else if .Values.imagor.enabled }}
    {{- $env = append $env (dict "name" "WEBDAV_THUMBNAILS_GENERATOR_URL" "value" (include "opencloud.componentUrl" (dict "component" "imagor" "port" .Values.imagor.service.port "context" $))) }}
    {{- $env = append $env (dict "name" "OC_THUMBNAILS_ADDITIONAL_SOURCE_TYPES" "value" (include "opencloud.envString" .Values.imagor.additionalSourceTypes)) }}
  {{- end }}

  {{- /* Full-text search with Tika */}}
  {{- if .Values.tika.enabled }}
    {{- $env = append $env (dict "name" "SEARCH_EXTRACTOR_TYPE" "value" "tika") }}
    {{- $env = append $env (dict "name" "SEARCH_EXTRACTOR_TIKA_TIKA_URL" "value" (include "opencloud.componentUrl" (dict "component" "tika" "port" .Values.tika.service.port "context" $))) }}
    {{- $env = append $env (dict "name" "FRONTEND_FULL_TEXT_SEARCH_ENABLED" "value" "true") }}
  {{- end }}

  {{- /* Antivirus with ClamAV */}}
  {{- $av := .Values.clamav }}
  {{- if $av.enabled }}
    {{- $env = append $env (dict "name" "POSTPROCESSING_STEPS" "value" "virusscan") }}
    {{- $env = append $env (dict "name" "ANTIVIRUS_SCANNER_TYPE" "value" "clamav") }}
    {{- $env = append $env (dict "name" "ANTIVIRUS_CLAMAV_SOCKET" "value" (include "opencloud.componentUrl" (dict "component" "clamav" "scheme" "tcp" "port" $av.service.port "context" $))) }}
    {{- $env = append $env (dict "name" "ANTIVIRUS_MAX_SCAN_SIZE" "value" (include "opencloud.envString" $av.maxScanSize)) }}
    {{- $env = append $env (dict "name" "ANTIVIRUS_MAX_SCAN_SIZE_MODE" "value" (include "opencloud.envString" $av.maxScanSizeMode)) }}
    {{- $env = append $env (dict "name" "ANTIVIRUS_INFECTED_FILE_HANDLING" "value" (include "opencloud.envString" $av.infectedFileHandling)) }}
    {{- $env = append $env (dict "name" "ANTIVIRUS_WORKERS" "value" (include "opencloud.envString" $av.workers)) }}
  {{- end }}

  {{- /* Collabora */}}
  {{- $co := .Values.collabora }}
  {{- if $co.enabled }}
    {{- $env = append $env (dict "name" "COLLABORATION_WOPI_SRC" "value" (include "opencloud.envString" $oc.url)) }}
    {{- $env = append $env (dict "name" "COLLABORATION_APP_NAME" "value" "CollaboraOnline") }}
    {{- $env = append $env (dict "name" "COLLABORATION_APP_PRODUCT" "value" "Collabora") }}
    {{- $env = append $env (dict "name" "COLLABORATION_APP_ADDR" "value" (include "opencloud.envString" $co.url)) }}
    {{- $env = append $env (dict "name" "COLLABORATION_APP_ICON" "value" (printf "%s/favicon.ico" (trimSuffix "/" $co.url))) }}
    {{- $env = append $env (dict "name" "COLLABORATION_APP_INSECURE" "value" (include "opencloud.envString" $co.insecure)) }}
    {{- $env = append $env (dict "name" "COLLABORATION_CS3API_DATAGATEWAY_INSECURE" "value" (include "opencloud.envString" $oc.insecure)) }}
    {{- $env = append $env (dict "name" "COLLABORATION_DEBUG_ADDR" "value" "0.0.0.0:9304") }}
    {{- /* A generated proof key changes with every Collabora restart, and OpenCloud only refetches it when its cache expires */}}
    {{- $proofDuration := $co.proofKey.cacheDuration | default (ternary "" "5m" (not (empty $co.proofKey.existingSecret.name))) }}
    {{- with $proofDuration }}
      {{- $env = append $env (dict "name" "COLLABORATION_APP_PROOF_DURATION" "value" .) }}
    {{- end }}
    {{- if $co.secureView }}
      {{- $env = append $env (dict "name" "FRONTEND_APP_HANDLER_SECURE_VIEW_APP_ADDR" "value" "eu.opencloud.api.collaboration") }}
      {{- /* The default roles plus "Can view (secure)" (aa97fe03-...), as in the upstream Docker Compose setup */}}
      {{- $env = append $env (dict "name" "GRAPH_AVAILABLE_ROLES" "value" "b1e2218d-eef8-4d4c-b82d-0f1a1b48f3b5,a8d5fe5e-96e3-418d-825b-534dbdf22b99,fb6c3e19-e378-47e5-b277-9732f9de6e21,58c63c02-1d89-4572-916a-870abc5a1b7d,2d00ce52-1fc2-4dbc-8b95-a73b73395f5a,1c996275-f1c9-4e71-abdf-a42f6495e960,312c0871-5ef7-4b3a-85b6-0e4074c64049,aa97fe03-7980-45ac-9e50-b325749fd7e6") }}
    {{- end }}
  {{- end }}

  {{- /* Yjs */}}
  {{- if .Values.yjs.enabled }}
    {{- $u := urlParse $oc.url }}
    {{- $env = append $env (dict "name" "WEB_OPTION_YJS_SERVER_URL" "value" (printf "%s://%s/yjs" (ternary "wss" "ws" (eq $u.scheme "https")) $u.host)) }}
  {{- end }}

  {{- toYaml $env }}
{{- end }}

{{/*
Return "true" if the chart needs to render its own Secret: at least one sensitive value is set inline.
*/}}
{{- define "opencloud.secretNeeded" -}}
  {{- range (fromYamlArray (include "opencloud.env" .)) }}
    {{- if and .sensitive (not .secretName) .value }}
true
      {{- break }}
    {{- end }}
  {{- end -}}
{{- end }}

{{/*
Content of /etc/opencloud/csp.yaml: opencloud.csp plus the origins of Collabora and the OIDC provider.
*/}}
{{- define "opencloud.csp" -}}
  {{- $directives := deepCopy .Values.opencloud.csp }}
  {{- $extra := dict }}
  {{- if .Values.collabora.enabled }}
    {{- $origin := include "opencloud.origin" .Values.collabora.url }}
    {{- range $d := list "connect-src" "frame-src" "img-src" }}
      {{- $_ := set $extra $d (append (get $extra $d | default list) $origin) }}
    {{- end }}
  {{- end }}
  {{- if .Values.opencloud.oidc.enabled }}
    {{- $origin := include "opencloud.origin" .Values.opencloud.oidc.issuer }}
    {{- range $d := list "connect-src" "frame-src" "script-src" }}
      {{- $_ := set $extra $d (append (get $extra $d | default list) $origin) }}
    {{- end }}
  {{- end }}
  {{- range $d, $origins := $extra }}
    {{- $_ := set $directives $d (concat (get $directives $d | default list) $origins | uniq) }}
  {{- end }}
{{- toYaml (dict "directives" $directives) }}
{{- end }}

{{/*
Content of /etc/opencloud/proxy.yaml: extra routes (Radicale, Yjs, opencloud.extraProxyRoutes) and the OIDC role
mapping. Empty when there is nothing to configure.
*/}}
{{- define "opencloud.proxyConfig" -}}
  {{- $routes := list }}
  {{- if .Values.yjs.enabled }}
    {{- $routes = append $routes (dict "endpoint" "/yjs" "backend" (include "opencloud.componentUrl" (dict "component" "yjs" "port" .Values.yjs.service.port "context" $)) "unprotected" true) }}
  {{- end }}
  {{- if .Values.radicale.enabled }}
    {{- $backend := include "opencloud.componentUrl" (dict "component" "radicale" "port" .Values.radicale.service.port "context" $) }}
    {{- range $dav := list "caldav" "carddav" }}
      {{- range $endpoint := list (printf "/%s/" $dav) (printf "/.well-known/%s" $dav) }}
        {{- $routes = append $routes (dict "endpoint" $endpoint "backend" $backend "remote_user_header" "X-Remote-User" "skip_x_access_token" true "additional_headers" (list (dict "X-Script-Name" (printf "/%s" $dav)))) }}
      {{- end }}
    {{- end }}
  {{- end }}
  {{- $routes = concat $routes .Values.opencloud.extraProxyRoutes }}
  {{- $config := dict }}
  {{- if $routes }}
    {{- $_ := set $config "additional_policies" (list (dict "name" "default" "routes" $routes)) }}
  {{- end }}
  {{- $ra := .Values.opencloud.oidc.roleAssignment }}
  {{- if and .Values.opencloud.oidc.enabled $ra.mapping }}
    {{- $mapping := list }}
    {{- range $ra.mapping }}
      {{- $mapping = append $mapping (dict "role_name" .roleName "claim_value" .claimValue) }}
    {{- end }}
    {{- $_ := set $config "role_assignment" (dict "driver" $ra.driver "oidc_role_mapper" (dict "role_claim" $ra.claim "role_mapping" $mapping)) }}
  {{- end }}
  {{- with $config }}
{{- toYaml . }}
  {{- end }}
{{- end }}

{{/*
Content of the Radicale configuration file.
*/}}
{{- define "opencloud.radicaleConfig" -}}
  {{- if .Values.radicale.config }}
{{- tpl .Values.radicale.config . }}
  {{- else }}
[server]
hosts = 0.0.0.0:5232

[auth]
# OpenCloud authenticates the user and forwards the username in X-Remote-User.
type = http_x_remote_user

[storage]
filesystem_folder = /var/lib/radicale/collections
predefined_collections = {
    "def-addressbook": {
       "D:displayname": "Personal Address Book",
       "tag": "VADDRESSBOOK"
    },
    "def-calendar": {
       "C:supported-calendar-component-set": "VEVENT,VJOURNAL,VTODO",
       "D:displayname": "Personal Calendar",
       "tag": "VCALENDAR"
    }
  }

[web]
type = none
  {{- end }}
{{- end }}

{{/*
Deployment of an optional service. The pod settings come from the component's values; the container settings
specific to the service are passed in.
Usage: include "opencloud.componentDeployment" (dict
  "component"  "tika"                       component name
  "values"     .Values.tika                 component values
  "image"      "apache/tika:4.2.0"          image reference (default: from values.image)
  "pullPolicy" "IfNotPresent"               image pull policy (default: from values.image)
  "replicas"   1                            replicas (default: values.replicaCount or 1)
  "args"       (list ...)                   container args (optional)
  "env"        (list ...)                   container env (optional); add-ons in opencloud.componentsWithEnv also
                                            load their settings from their env ConfigMap
  "ports"      (list ...)                   container ports
  "volumeMounts" (list ...)                 container volume mounts (optional)
  "volumes"    (list ...)                   pod volumes (optional)
  "initContainers" (list ...)               init containers (optional)
  "podAnnotations" (dict ...)               extra pod annotations, e.g. checksums (optional)
  "terminationGracePeriodSeconds" 30        (optional)
  "context"    $)
*/}}
{{- define "opencloud.componentDeployment" -}}
{{- $c := .values }}
{{- $ := .context }}
{{- $component := dict "component" .component "context" $ }}
{{- $image := .image }}
{{- $pullPolicy := .pullPolicy }}
{{- $envConfigMap := has .component (fromYamlArray (include "opencloud.componentsWithEnv" $)) }}
{{- if not $image }}
  {{- $image = include "opencloud.image" (dict "image" $c.image "context" $) }}
  {{- $pullPolicy = $c.image.pullPolicy }}
{{- end }}
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ include "opencloud.componentName" $component }}
  namespace: {{ $.Release.Namespace }}
  labels:
    {{- include "opencloud.componentLabels" $component | nindent 4 }}
  {{- with (include "opencloud.annotations" (dict "annotations" $c.deploymentAnnotations "context" $)) }}
  annotations:
    {{- . | nindent 4 }}
  {{- end }}
spec:
  replicas: {{ .replicas | default $c.replicaCount | default 1 }}
  {{- with $c.strategy }}
  strategy:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  selector:
    matchLabels:
      {{- include "opencloud.componentSelectorLabels" $component | nindent 6 }}
  template:
    metadata:
      {{- $podAnnotations := merge (default (dict) .podAnnotations) (default (dict) $c.podAnnotations) }}
      {{- if $envConfigMap }}
        {{- $_ := set $podAnnotations "checksum/env" (include "opencloud.componentEnv" $component | sha256sum) }}
      {{- end }}
      {{- with $podAnnotations }}
      annotations:
        {{- tpl (toYaml .) $ | nindent 8 }}
      {{- end }}
      labels:
        {{- include "opencloud.componentLabels" $component | nindent 8 }}
        {{- with $c.podLabels }}
          {{- tpl (toYaml .) $ | nindent 8 }}
        {{- end }}
    spec:
      {{- with $.Values.imagePullSecrets }}
      imagePullSecrets:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      serviceAccountName: {{ include "opencloud.serviceAccountName" $ }}
      automountServiceAccountToken: {{ $.Values.serviceAccount.automount }}
      {{- with $c.priorityClassName }}
      priorityClassName: {{ . }}
      {{- end }}
      {{- with $c.runtimeClassName }}
      runtimeClassName: {{ . }}
      {{- end }}
      {{- with $c.podSecurityContext }}
      securityContext:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with .terminationGracePeriodSeconds }}
      terminationGracePeriodSeconds: {{ . }}
      {{- end }}
      {{- with .initContainers }}
      initContainers:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      containers:
        - name: {{ .component }}
          image: {{ $image }}
          imagePullPolicy: {{ $pullPolicy }}
          {{- with .args }}
          args:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- if or .env $c.extraEnv }}
          env:
            {{- with .env }}
              {{- toYaml . | nindent 12 }}
            {{- end }}
            {{- with $c.extraEnv }}
              {{- tpl (toYaml .) $ | nindent 12 }}
            {{- end }}
          {{- end }}
          {{- if or $envConfigMap $c.extraEnvFrom }}
          envFrom:
            {{- if $envConfigMap }}
            - configMapRef:
                name: {{ include "opencloud.componentName" $component }}-env
            {{- end }}
            {{- with $c.extraEnvFrom }}
              {{- tpl (toYaml .) $ | nindent 12 }}
            {{- end }}
          {{- end }}
          ports:
            {{- toYaml .ports | nindent 12 }}
          {{- with $c.livenessProbe }}
          livenessProbe:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with $c.readinessProbe }}
          readinessProbe:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with $c.startupProbe }}
          startupProbe:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with $c.resources }}
          resources:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with $c.securityContext }}
          securityContext:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- if or .volumeMounts $c.extraVolumeMounts }}
          volumeMounts:
            {{- with .volumeMounts }}
              {{- toYaml . | nindent 12 }}
            {{- end }}
            {{- with $c.extraVolumeMounts }}
              {{- tpl (toYaml .) $ | nindent 12 }}
            {{- end }}
          {{- end }}
      {{- if or .volumes $c.extraVolumes }}
      volumes:
        {{- with .volumes }}
          {{- toYaml . | nindent 8 }}
        {{- end }}
        {{- with $c.extraVolumes }}
          {{- tpl (toYaml .) $ | nindent 8 }}
        {{- end }}
      {{- end }}
      {{- with ($c.nodeSelector | default $.Values.nodeSelector) }}
      nodeSelector:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with ($c.affinity | default $.Values.affinity) }}
      affinity:
        {{- tpl (toYaml .) $ | nindent 8 }}
      {{- end }}
      {{- with ($c.tolerations | default $.Values.tolerations) }}
      tolerations:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $c.topologySpreadConstraints }}
      topologySpreadConstraints:
        {{- tpl (toYaml .) $ | nindent 8 }}
      {{- end }}
{{- end }}

{{/*
ClusterIP (or other type) Service of an optional service.
Usage: include "opencloud.componentService" (dict "component" "tika" "values" .Values.tika "portName" "http" "context" $)
*/}}
{{- define "opencloud.componentService" -}}
{{- $component := dict "component" .component "context" .context }}
apiVersion: v1
kind: Service
metadata:
  name: {{ include "opencloud.componentName" $component }}
  namespace: {{ .context.Release.Namespace }}
  labels:
    {{- include "opencloud.componentLabels" $component | nindent 4 }}
  {{- with (include "opencloud.annotations" (dict "annotations" .values.service.annotations "context" .context)) }}
  annotations:
    {{- . | nindent 4 }}
  {{- end }}
spec:
  type: {{ .values.service.type }}
  ports:
    - name: {{ .portName }}
      port: {{ .values.service.port }}
      targetPort: {{ .portName }}
      protocol: TCP
  selector:
    {{- include "opencloud.componentSelectorLabels" $component | nindent 4 }}
{{- end }}

{{/*
PersistentVolumeClaim of a component.
Usage: include "opencloud.pvc" (dict "name" "..." "persistence" .Values.persistence "labels" "..." "context" $)
*/}}
{{- define "opencloud.pvc" -}}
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
  {{- with (include "opencloud.annotations" (dict "annotations" $annotations "context" .context)) }}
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
Ingress for a Service.
Usage: include "opencloud.ingress" (dict "name" "..." "ingress" .Values.ingress "service" "..." "labels" "..." "context" $)
*/}}
{{- define "opencloud.ingress" -}}
{{- $ := .context }}
{{- $service := .service }}
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: {{ .name }}
  namespace: {{ $.Release.Namespace }}
  labels:
    {{- .labels | nindent 4 }}
  {{- with (include "opencloud.annotations" (dict "annotations" .ingress.annotations "context" $)) }}
  annotations:
    {{- . | nindent 4 }}
  {{- end }}
spec:
  {{- with .ingress.className }}
  ingressClassName: {{ . }}
  {{- end }}
  {{- with .ingress.tls }}
  tls:
    {{- range . }}
    - hosts:
        {{- range .hosts }}
        - {{ tpl . $ | quote }}
        {{- end }}
      secretName: {{ .secretName }}
    {{- end }}
  {{- end }}
  rules:
    {{- range .ingress.hosts }}
    - host: {{ tpl .host $ | quote }}
      http:
        paths:
          {{- range .paths }}
          - path: {{ .path }}
            pathType: {{ default "ImplementationSpecific" .pathType }}
            backend:
              service:
                name: {{ $service }}
                port:
                  name: http
          {{- end }}
    {{- end }}
{{- end }}

{{/*
Gateway API HTTPRoute for a Service.
Usage: include "opencloud.httpRoute" (dict "name" "..." "httpRoute" .Values.httpRoute "service" "..." "port" 9200 "labels" "..." "context" $)
*/}}
{{- define "opencloud.httpRoute" -}}
{{- $ := .context }}
{{- $service := .service }}
{{- $port := .port }}
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: {{ .name }}
  namespace: {{ $.Release.Namespace }}
  labels:
    {{- .labels | nindent 4 }}
  {{- with (include "opencloud.annotations" (dict "annotations" .httpRoute.annotations "context" $)) }}
  annotations:
    {{- . | nindent 4 }}
  {{- end }}
spec:
  {{- with .httpRoute.parentRefs }}
  parentRefs:
    {{- tpl (toYaml .) $ | nindent 4 }}
  {{- end }}
  {{- with .httpRoute.hostnames }}
  hostnames:
    {{- tpl (toYaml .) $ | nindent 4 }}
  {{- end }}
  rules:
    {{- range .httpRoute.rules }}
    - backendRefs:
        - name: {{ $service }}
          port: {{ $port }}
      {{- with .matches }}
      matches:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with .filters }}
      filters:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with .timeouts }}
      timeouts:
        {{- toYaml . | nindent 8 }}
      {{- end }}
    {{- end }}
{{- end }}

{{/*
Content of /etc/opencloud/app-registry.yaml: OpenCloud's default file types (services/app-registry, v9.3.0) with
the Office formats allowed in the "New" menu. Setting the list replaces OpenCloud's built-in one, so keep it complete.
*/}}
{{- define "opencloud.appRegistryConfig" -}}
{{- $office := and .Values.collabora.enabled .Values.collabora.officeFormats.allowCreation }}
{{- $types := list
  (list "application/pdf" "pdf" "PDF" "PDF document" false)
  (list "application/vnd.oasis.opendocument.text" "odt" "Document" "OpenDocument text document" true)
  (list "application/vnd.oasis.opendocument.spreadsheet" "ods" "Spreadsheet" "OpenDocument spreadsheet document" true)
  (list "application/vnd.oasis.opendocument.presentation" "odp" "Presentation" "OpenDocument presentation document" true)
  (list "application/vnd.openxmlformats-officedocument.wordprocessingml.document" "docx" "Microsoft Word" "Microsoft Word document" $office)
  (list "application/vnd.openxmlformats-officedocument.wordprocessingml.form" "docxf" "Form Document" "Form Document" false)
  (list "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" "xlsx" "Microsoft Excel" "Microsoft Excel document" $office)
  (list "application/vnd.openxmlformats-officedocument.presentationml.presentation" "pptx" "Microsoft PowerPoint" "Microsoft PowerPoint document" $office)
  (list "application/vnd.jupyter" "ipynb" "Jupyter Notebook" "Jupyter Notebook" false)
  (list "text/markdown" "md" "Markdown file" "Markdown file" true)
  (list "application/compressed-markdown" "zmd" "Compressed markdown file" "Compressed markdown file" false)
  (list "application/vnd.geogebra.slides" "ggs" "GeoGebra Slides" "GeoGebra Slides" false)
}}
{{- $mimetypes := list }}
{{- range $types }}
  {{- $mimetypes = append $mimetypes (dict "mime_type" (index . 0) "extension" (index . 1) "name" (index . 2) "description" (index . 3) "allow_creation" (index . 4)) }}
{{- end }}
{{- toYaml (dict "app_registry" (dict "mimetypes" $mimetypes)) }}
{{- end }}

{{/*
Script of the Collabora init container that installs the Microsoft core fonts. The SHA-256 sums are those of
Debian's ttf-mscorefonts-installer (cabfiles.sha256sums).
Usage: include "opencloud.msCoreFontsScript" .Values.collabora.fonts.msCoreFonts
*/}}
{{- define "opencloud.msCoreFontsScript" -}}
command -v cabextract >/dev/null || apk add --no-cache cabextract >/dev/null
cd "$(mktemp -d)"
cat > SHA256SUMS <<'SUMS'
0524fe42951adc3a7eb870e32f0920313c71f170c859b5f770d82b4ee111e970  andale32.exe
85297a4d146e9c87ac6f74822734bdee5f4b2a722d7eaa584b7f2cbf76f478f6  arial32.exe
a425f0ffb6a1a5ede5b979ed6177f4f4f4fdef6ae7c302a7b7720ef332fec0a8  arialb32.exe
9c6df3feefde26d4e41d4a4fe5db2a89f9123a772594d7f59afd062625cd204e  comic32.exe
bb511d861655dde879ae552eb86b134d6fae67cb58502e6ff73ec5d9151f3384  courie32.exe
2c2c7dcda6606ea5cf08918fb7cd3f3359e9e84338dc690013f20cd42e930301  georgi32.exe
6061ef3b7401d9642f5dfdb5f2b376aa14663f6275e60a51207ad4facf2fccfb  impact32.exe
db56595ec6ef5d3de5c24994f001f03b2a13e37cee27bc25c58f6f43e8f807ab  times32.exe
5a690d9bb8510be1b8b4fe49f1f2319651fe51bbe54775ddddd8ef0bd07fdac9  trebuc32.exe
c1cb61255e363166794e47664e2f21af8e3a26cb6346eb8d2ae2fa85dd5aad96  verdan32.exe
64595b5abc1080fba8610c5c34fab5863408e806aafe84653ca8575bed17d75a  webdin32.exe
SUMS
for f in $(awk '{print $2}' SHA256SUMS); do wget -q -O "$f" "{{ trimSuffix "/" .mirror }}/$f"; done
sha256sum -c SHA256SUMS
for f in *.exe; do cabextract -q -L -F '*.ttf' -d /fonts "$f"; done
chmod 0444 /fonts/*.ttf
ls /fonts
{{- end }}
