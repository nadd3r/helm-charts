{{/*
Environment of the add-on services. Each add-on's settings are rendered into its own ConfigMap
(<fullname>-<component>-env, templates/configmap-components.yaml) and loaded with envFrom, so a variable in the
add-on's extraEnv overrides the chart's value instead of duplicating it.

Usage: include "opencloud.componentEnv" (dict "component" "imagor" "context" $)
Returns a YAML list of name/value pairs, empty when the add-on has no settings.
*/}}
{{- define "opencloud.componentEnv" -}}
{{- $tpl := printf "opencloud.componentEnv.%s" .component }}
{{- include $tpl .context }}
{{- end }}

{{/* Add-ons that have an env ConfigMap. */}}
{{- define "opencloud.componentsWithEnv" -}}
{{- toYaml (list "thumbnails" "imagor" "clamav" "collabora" "yjs") }}
{{- end }}

{{- define "opencloud.componentEnv.thumbnails" -}}
{{- $oc := .Values.opencloud }}
{{- toYaml (list
  (dict "name" "THUMBNAILS_HTTP_ADDR" "value" "0.0.0.0:9186")
  (dict "name" "THUMBNAILS_DEBUG_ADDR" "value" "0.0.0.0:9189")
  (dict "name" "MICRO_REGISTRY" "value" "memory")
  (dict "name" "OC_LOG_LEVEL" "value" (include "opencloud.envString" $oc.logLevel))
  (dict "name" "OC_LOG_PRETTY" "value" (include "opencloud.envString" $oc.logPretty))
  (dict "name" "OC_LOG_COLOR" "value" (include "opencloud.envString" $oc.logPretty))
) }}
{{- end }}

{{- define "opencloud.componentEnv.imagor" -}}
{{- toYaml (list
  (dict "name" "PORT" "value" "8000")
  (dict "name" "IMAGOR_UNSAFE" "value" "true")
  (dict "name" "UPLOAD_LOADER_ENABLE" "value" "true")
  (dict "name" "UPLOAD_LOADER_MAX_ALLOWED_SIZE" "value" (include "opencloud.envString" .Values.imagor.maxSourceSize))
  (dict "name" "HTTP_LOADER_DISABLE" "value" "true")
  (dict "name" "VIPS_MAX_WIDTH" "value" "7680")
  (dict "name" "VIPS_MAX_HEIGHT" "value" "7680")
  (dict "name" "VIPS_MAX_ANIMATION_FRAMES" "value" "100")
) }}
{{- end }}

{{- define "opencloud.componentEnv.clamav" -}}
{{- /* clamd takes K, M or G without the B that OpenCloud's ANTIVIRUS_MAX_SCAN_SIZE uses */}}
{{- $size := regexReplaceAll "(?i)([KMG])B$" (toString .Values.clamav.maxScanSize) "${1}" }}
{{- $bytes := include "opencloud.clamdBytes" $size | int64 }}
{{- $env := list (dict "name" "CLAMD_CONF_StreamMaxLength" "value" $size) }}
{{- /* clamd stops reading a file at MaxFileSize (100M) and an archive's contents at MaxScanSize (400M): raise them
       only when the scan size is larger, so smaller sizes keep clamd's defaults */}}
{{- if gt $bytes (mul 100 1024 1024) }}
  {{- $env = append $env (dict "name" "CLAMD_CONF_MaxFileSize" "value" $size) }}
{{- end }}
{{- if gt $bytes (mul 400 1024 1024) }}
  {{- $env = append $env (dict "name" "CLAMD_CONF_MaxScanSize" "value" $size) }}
{{- end }}
{{- toYaml $env }}
{{- end }}

{{/*
Bytes of a clamd size: a number with an optional K, M or G suffix (powers of 1024).
*/}}
{{- define "opencloud.clamdBytes" -}}
{{- $m := regexFindAll "^([0-9]+)([KkMmGg]?)$" . -1 }}
{{- if not $m }}
  {{- fail (printf "clamav.maxScanSize %q is not a size like 100MB" .) }}
{{- end }}
{{- $n := regexReplaceAll "[^0-9]" . "" | int64 }}
{{- $unit := regexReplaceAll "[0-9]" . "" | upper }}
{{- $factor := dict "" 1 "K" 1024 "M" 1048576 "G" 1073741824 }}
{{- mul $n (get $factor $unit) }}
{{- end }}

{{- define "opencloud.componentEnv.collabora" -}}
{{- $co := .Values.collabora }}
{{- $oc := urlParse .Values.opencloud.url }}
{{- $collabora := urlParse $co.url }}
{{- $params := list
  "--o:ssl.enable=false"
  (printf "--o:ssl.termination=%t" (eq $collabora.scheme "https"))
  (printf "--o:server_name=%s" $collabora.host)
  "--o:welcome.enable=false"
  "--o:remote_links.enable=true"
  (printf "--o:net.frame_ancestors=%s" $oc.host)
  (printf "--o:net.lok_allow.host[14]=%s" $oc.host)
  (printf "--o:home_mode.enable=%t" $co.homeMode)
}}
{{- with $co.fonts.remoteConfigUrl }}
  {{- $params = append $params (printf "--o:remote_font_config.url=%s" .) }}
{{- end }}
{{- $sc := $co.securityContext | default dict }}
{{- $caps := (($sc.capabilities | default dict).add | default list) }}
{{- /* coolforkit-caps needs SYS_CHROOT for its chroot jails; without it, use the unprivileged sandbox */}}
{{- if not (or (has "SYS_CHROOT" $caps) (has "CAP_SYS_CHROOT" $caps) $sc.privileged) }}
  {{- $params = append $params "--o:security.capabilities=false" }}
{{- end }}
{{- /* Bind-mounting the jails needs CAP_SYS_ADMIN; without it Collabora links or copies them instead */}}
{{- if not (or (has "SYS_ADMIN" $caps) (has "CAP_SYS_ADMIN" $caps) $sc.privileged) }}
  {{- $params = append $params "--o:mount_jail_tree=false" }}
{{- end }}
{{- toYaml (list
  (dict "name" "aliasgroup1" "value" (printf "%s://%s" $oc.scheme $oc.host))
  (dict "name" "extra_params" "value" (concat $params $co.extraParams | join " "))
  (dict "name" "DONT_GEN_SSL_CERT" "value" "true")
) }}
{{- end }}

{{- define "opencloud.componentEnv.yjs" -}}
{{- toYaml (list
  (dict "name" "PORT" "value" "1234")
  (dict "name" "OPENCLOUD_URL" "value" (include "opencloud.serverUrl" .))
  (dict "name" "SHUTDOWN_GRACE_PERIOD_MS" "value" (include "opencloud.envString" .Values.yjs.shutdownGracePeriodMs))
) }}
{{- end }}
