# SillyTavern

<img src="https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/png/sillytavern.png" align="right" width="92" alt="SillyTavern logo">

![Version: 0.3.0](https://img.shields.io/badge/Version-0.3.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 1.19.0](https://img.shields.io/badge/AppVersion-1.19.0-informational?style=flat-square)

A local interface for text generation LLMs.

**Homepage:** <https://sillytavern.app>

> [!NOTE]
> This chart is not maintained by the upstream project. Report any issues with the chart
> [here](https://github.com/nadd3r/helm-charts/issues/new?assignees=nadd3r&labels=bug&template=bug_report.yaml&name=sillytavern&version=0.3.0).

## Prerequisites

- Helm 3.8+ (OCI registry support)
- A PersistentVolume provisioner, if `persistence.enabled` is true
- The Gateway API CRDs and a Gateway controller, if `httpRoute.enabled` is true

## Installing the Chart

Charts are published as OCI artifacts to the GitHub Container Registry.
To install the chart with the release name `sillytavern`:

```console
helm install sillytavern oci://ghcr.io/nadd3r/helm-charts/sillytavern --version 0.3.0 \
  --set sillytavern.basicAuthMode=true \
  --set sillytavern.basicAuthUser.password=<password>
```

### Verifying the Chart

Every release is signed with [Cosign](https://docs.sigstore.dev/cosign/) keyless signing.
To verify the signature before installing:

```console
cosign verify ghcr.io/nadd3r/helm-charts/sillytavern:0.3.0 \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity https://github.com/nadd3r/helm-charts/.github/workflows/release-charts.yaml@refs/heads/main
```

## Upgrading the Chart

```console
helm upgrade sillytavern oci://ghcr.io/nadd3r/helm-charts/sillytavern --version 0.3.0 -f values.yaml
```

While the chart is below `1.0.0`, a minor version bump (`0.x.0`) may rename or move values. Read the notes below
before upgrading across one.

### To 0.3.0

- `additionalVolumes` and `additionalVolumeMounts` were renamed to `extraVolumes` and `extraVolumeMounts`.
- The pod volumes were renamed to `config` and `data`. The data directory is now always mounted: from the PVC when
  `persistence.enabled` is true, otherwise from an `emptyDir`.
- `persistence.existingClaim` is now used by the Deployment. Previously the chart always mounted its own claim name.
- `initContainers` are now added to the pod, after the chart's own init container.
- `livenessProbe` and `readinessProbe` default to `{}` instead of `[]`.
- `replicaCount` must be 1.
- New values: `commonLabels`, `commonAnnotations`, `priorityClassName`, `startupProbe`, `extraEnvFrom`,
  `topologySpreadConstraints`, `service.annotations` and `persistence.annotations`.

## Uninstalling the Chart

```console
helm uninstall sillytavern
```

This removes all the Kubernetes resources associated with the chart and deletes the release.

When `persistence.enabled` is true and `persistence.existingClaim` is not set, uninstalling the chart also deletes
the PersistentVolumeClaim and all SillyTavern data.

## Configuration

Every parameter is listed in the [Values](#values) section below. The [values.yaml](./values.yaml) file contains
the same documentation along with commented-out examples.

Specify each parameter using the `--set key=value[,key=value]` argument, or provide a YAML file with `-f`:

```console
helm install sillytavern oci://ghcr.io/nadd3r/helm-charts/sillytavern -f values.yaml
```

Values marked as _templated_ are rendered with Helm's `tpl` function, so they can reference other values or
release information such as `{{ .Release.Namespace }}`.

Every chart supports these common values:

| Value | Description |
| ----- | ----------- |
| `nameOverride` / `fullnameOverride` | Override the generated resource names. |
| `commonLabels` / `commonAnnotations` | Labels and annotations added to every resource. |
| `extraObjects` | Extra Kubernetes manifests deployed with the release. |

### Authentication

SillyTavern refuses to start without some form of authentication or whitelisting. At least one of the following
must be enabled, otherwise the chart fails to render:

- `sillytavern.basicAuthMode`: a single username and password, from `sillytavern.basicAuthUser`
- `sillytavern.enableUserAccounts`: multi-user mode. The chart sets the password of `default-user` from
  `sillytavern.defaultUser` with an init container on every start
- `sillytavern.whitelistMode`: only allow the IP addresses in `sillytavern.whitelist`
- `sillytavern.securityOverride`: disable the security checks (not recommended)

Credentials can be read from an existing Secret instead of values:

```yaml
sillytavern:
  basicAuthMode: true
  basicAuthUser:
    existingSecret:
      name: sillytavern-basic-auth
      usernameKey: username
      passwordKey: password
```

### Exposing SillyTavern

The Service listens on `service.port`. Expose it with an Ingress (`ingress.enabled`) or a Gateway API HTTPRoute
(`httpRoute.enabled`):

```yaml
httpRoute:
  enabled: true
  parentRefs:
    - name: gateway
      namespace: network
      sectionName: https
  hostnames:
    - sillytavern.example.com

sillytavern:
  hostWhitelist:
    enabled: true
    hosts:
      - sillytavern.example.com
```

When SillyTavern runs behind a reverse proxy, enable only the `sillytavern.forwardedHeaders` your proxy sets.

### Storing Data

By default the data directory (users, chats, characters, extensions) is an `emptyDir` and is lost when the pod is
replaced. Set `persistence.enabled` to store it on a PersistentVolumeClaim, or `persistence.existingClaim` to use
one you manage yourself.

## Limitations

- Only one replica is supported, because SillyTavern stores its data on disk.
- If `sillytavern.enableUserAccounts` is enabled, every admin user must have a password. Otherwise SillyTavern
  crashes on startup unless `sillytavern.securityOverride` is `true`.

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| David Nader | <noreply@sud0.net> | <https://github.com/nadd3r> |

## Source Code

* <https://github.com/SillyTavern/SillyTavern/tree/release>
* <https://github.com/nadd3r/helm-charts/tree/main/charts/sillytavern>

## Values

### Common

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| nameOverride | string | `""` | Override the chart name. |
| fullnameOverride | string | `""` | Override the fully qualified app name. |
| commonLabels | object | `{}` | Labels added to every resource (templated). |
| commonAnnotations | object | `{}` | Annotations added to every resource (templated). |
| extraObjects | list | `[]` | Extra Kubernetes manifests to deploy alongside the chart (templated). |

### Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| replicaCount | int | `1` | Number of replicas. SillyTavern stores its data on disk, so only one replica is supported. |
| strategy | object | `{"type":"Recreate"}` | Deployment update strategy. `Recreate` avoids two pods mounting the same volume. |
| deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| image.repository | string | `"ghcr.io/sillytavern/sillytavern"` | Image repository. |
| image.tag | string | `""` | Image tag. Defaults to the chart `appVersion`. |
| image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |
| imagePullSecrets | list | `[]` | Secrets for pulling images from a private registry, e.g. `[{name: regcred}]`. |

### Service Account

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| serviceAccount.create | bool | `false` | Create a ServiceAccount. |
| serviceAccount.automount | bool | `true` | Automatically mount the ServiceAccount's API credentials. |
| serviceAccount.annotations | object | `{}` | Annotations added to the ServiceAccount (templated). |
| serviceAccount.name | string | `""` | ServiceAccount name. Generated from the fullname template when empty and `create` is true. |

### Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| podLabels | object | `{}` | Labels added to the pod (templated). |
| podSecurityContext | object | `{}` | Pod security context. |
| priorityClassName | string | `""` | Priority class for the pod. |
| dnsPolicy | string | `""` | Pod DNS policy (templated). |
| dnsConfig | object | `{}` | Pod DNS config (templated). |
| initContainers | list | `[]` | Extra init containers (templated). They run after the chart's own init container. |
| extraVolumes | list | `[]` | Extra volumes added to the pod (templated). |

### Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| securityContext | object | `{}` | Container security context. |
| resources | object | `{}` | Container resource requests and limits. |
| livenessProbe | object | `{}` | Container liveness probe. |
| readinessProbe | object | `{}` | Container readiness probe. |
| startupProbe | object | `{}` | Container startup probe. |
| extraEnv | list | `[]` | Extra environment variables (templated). |
| extraEnvFrom | list | `[]` | Extra environment variable sources (templated). |
| extraVolumeMounts | list | `[]` | Extra volume mounts added to the container (templated). |

### Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| nodeSelector | object | `{}` | Node labels for pod assignment. |
| tolerations | list | `[]` | Tolerations for pod assignment. |
| affinity | object | `{}` | Affinity rules for pod assignment (templated). |
| topologySpreadConstraints | list | `[]` | Topology spread constraints for the pod (templated). |

### Networking

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| service.type | string | `"ClusterIP"` | Service type. |
| service.port | int | `8000` | Service port. SillyTavern also listens on this port inside the pod. |
| service.annotations | object | `{}` | Annotations added to the Service (templated). |
| ingress.enabled | bool | `false` | Create an Ingress. |
| ingress.className | string | `""` | IngressClass name. |
| ingress.annotations | object | `{}` | Annotations added to the Ingress (templated). |
| ingress.hosts | list | `[{"host":"sillytavern.example.com","paths":[{"path":"/","pathType":"ImplementationSpecific"}]}]` | Ingress hosts and paths. |
| ingress.tls | list | `[]` | Ingress TLS configuration. |
| httpRoute.enabled | bool | `false` | Create a Gateway API HTTPRoute. |
| httpRoute.annotations | object | `{}` | Annotations added to the HTTPRoute (templated). |
| httpRoute.parentRefs | list | `[{"name":"gateway","sectionName":"http"}]` | Gateways the HTTPRoute is attached to. |
| httpRoute.hostnames | list | `["sillytavern.example.com"]` | Hostnames matched by the HTTPRoute. |
| httpRoute.rules | list | `[{"matches":[{"path":{"type":"PathPrefix","value":"/"}}]}]` | HTTPRoute rules. Each rule is routed to the chart's Service. |

### Persistence

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| persistence.enabled | bool | `false` | Persist the SillyTavern data directory (users, chats, characters, plugins). When disabled, an emptyDir is used and all data is lost when the pod is replaced. |
| persistence.existingClaim | string | `""` | Use an existing PVC instead of creating one. |
| persistence.storageClass | string | `""` | StorageClass for the PVC. Empty uses the cluster default. |
| persistence.accessMode | string | `"ReadWriteOnce"` | PVC access mode. |
| persistence.size | string | `"1Gi"` | PVC size. |
| persistence.annotations | object | `{}` | Annotations added to the PVC (templated). |

### SillyTavern

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| sillytavern.enableKeepAlive | bool | `false` | Enable HTTP/HTTPS keep-alive globally. Disabling restores the old Node 18 behavior, which can help if ECONNRESET and other network errors occur. |
| sillytavern.whitelistMode | bool | `false` | Only allow connections from the IP addresses in `whitelist`. |
| sillytavern.enableForwardedWhitelist | bool | `true` | Also verify the IP addresses in the headers enabled in `forwardedHeaders` against the whitelist. |
| sillytavern.whitelist | list | `["::1","127.0.0.1"]` | IP addresses allowed when `whitelistMode` is enabled. |
| sillytavern.basicAuthMode | bool | `false` | Require basic authentication. |
| sillytavern.basicAuthUser.username | string | `"admin"` | Basic auth username. Ignored when `existingSecret.name` is set. |
| sillytavern.basicAuthUser.password | string | `""` | Basic auth password. Ignored when `existingSecret.name` is set. |
| sillytavern.basicAuthUser.existingSecret.name | string | `""` | Use an existing Secret for the basic auth credentials. |
| sillytavern.basicAuthUser.existingSecret.usernameKey | string | `"username"` | Key in the existing Secret holding the username. |
| sillytavern.basicAuthUser.existingSecret.passwordKey | string | `"password"` | Key in the existing Secret holding the password. |
| sillytavern.enableUserAccounts | bool | `false` | Enable multi-user mode. This creates `default-user`, which must have a password. |
| sillytavern.defaultUser.password | string | `""` | Password for `default-user`. Ignored when `existingSecret.name` is set. |
| sillytavern.defaultUser.existingSecret.name | string | `""` | Use an existing Secret for the `default-user` password. |
| sillytavern.defaultUser.existingSecret.key | string | `"password"` | Key in the existing Secret holding the password. |
| sillytavern.enableDiscreetLogin | bool | `false` | Hide the user list on the login screen. |
| sillytavern.perUserBasicAuth | bool | `false` | Use the account usernames and passwords for basic auth when `basicAuthMode` is also enabled. |
| sillytavern.sso.autheliaAuth | bool | `false` | Log in automatically with the [Authelia](https://www.authelia.com/) username. Only enable this when Authelia runs as middleware on your reverse proxy. Usernames must match exactly, in lowercase. |
| sillytavern.sso.authentikAuth | bool | `false` | Log in automatically with the [Authentik](https://goauthentik.io/) username. Only enable this when Authentik runs as middleware on your reverse proxy. Usernames must match exactly, in lowercase. |
| sillytavern.sso.trustedProxies | list | `["::1","127.0.0.1"]` | Trusted proxy IPs for SSO authentication. Supports wildcards and CIDR notation. `['*']` trusts every proxy and is NOT RECOMMENDED. |
| sillytavern.hostWhitelist.enabled | bool | `false` | Only allow requests for the hosts in `hosts`. Recommended when SillyTavern is exposed. |
| sillytavern.hostWhitelist.scan | bool | `true` | Scan incoming requests for potential host header spoofing. |
| sillytavern.hostWhitelist.hosts | list | `["sillytavern.example.com"]` | Allowed hosts. Localhost and IP addresses are always allowed. Start a host with a dot to allow subdomains, e.g. `.trycloudflare.com`. |
| sillytavern.privateAddressWhitelist.enabled | bool | `true` | Block server-side requests to private IP ranges that are not in `allowedRanges`. |
| sillytavern.privateAddressWhitelist.allowUnresolvedHosts | bool | `false` | Allow requests to hosts that cannot be resolved instead of blocking them. |
| sillytavern.privateAddressWhitelist.log.blockedRequests | bool | `true` | Log blocked requests with a warning. |
| sillytavern.privateAddressWhitelist.log.allowedRequests | bool | `false` | Log allowed requests. |
| sillytavern.privateAddressWhitelist.allowedRanges | list | `["127.0.0.0/8","::1/128"]` | Private IP ranges that are allowed (CIDR or wildcard format). |
| sillytavern.sessionTimeout | int | `-1` | User session timeout in seconds. A positive number expires the session after that much inactivity, `0` expires it when the browser is closed and a negative number disables expiration. |
| sillytavern.disableCsrfProtection | bool | `false` | Disable CSRF protection. NOT RECOMMENDED. |
| sillytavern.securityOverride | bool | `false` | Disable the startup security checks. NOT RECOMMENDED. |
| sillytavern.logging.enableAccessLog | bool | `true` | Log new connections (timestamp, IP address and user agent) to access.log and the console. |
| sillytavern.logging.minLogLevel | int | `0` | Minimum console log level: `0` (DEBUG), `1` (INFO), `2` (WARN) or `3` (ERROR). |
| sillytavern.rateLimiting.preferRealIpHeader | bool | `false` | Identify the client IP from the headers enabled in `forwardedHeaders` for rate limiting. When disabled, only the socket IP is used, which may not work behind a reverse proxy. |
| sillytavern.rateLimiting.basicAuthMaxAttempts | int | `5` | Failed basic auth attempts before rate limiting applies. `0` disables it. |
| sillytavern.rateLimiting.accountsLoginMaxAttempts | int | `5` | Failed account login attempts before rate limiting applies. `0` disables it. |
| sillytavern.rateLimiting.accountsRecoverMaxAttempts | int | `5` | Failed account recovery attempts before rate limiting applies. `0` disables it. |
| sillytavern.rateLimiting.accountsResetMaxAttempts | int | `5` | Failed account reset attempts before rate limiting applies. `0` disables it. |
| sillytavern.forwardedHeaders.xRealIp | bool | `true` | Trust the `X-Real-IP` header (common with Nginx and Caddy). |
| sillytavern.forwardedHeaders.xForwardedFor | bool | `true` | Trust the `X-Forwarded-For` header. Only the first IP address is used. |
| sillytavern.forwardedHeaders.cfConnectingIp | bool | `false` | Trust the `CF-Connecting-IP` header (used by Cloudflare Tunnels). |
| sillytavern.backups.allowFullDataBackup | bool | `true` | Allow users to create a full backup archive of their data. |
| sillytavern.backups.common.numberOfBackups | int | `50` | Number of backups to keep for each chat and settings file. |
| sillytavern.backups.chat.enabled | bool | `true` | Enable automatic chat backups. |
| sillytavern.backups.chat.checkIntegrity | bool | `true` | Verify the integrity of chat files before saving. |
| sillytavern.backups.chat.maxTotalBackups | int | `-1` | Maximum chat backups to keep per user, starting from the most recent. `-1` keeps all backups. |
| sillytavern.backups.chat.throttleInterval | int | `10000` | Interval in milliseconds to throttle chat backups per user. |
| sillytavern.thumbnails.enabled | bool | `true` | Enable thumbnail generation. |
| sillytavern.thumbnails.format | string | `"jpg"` | Avatar thumbnail format: `jpg` (best compression, no transparency) or `png` (transparency, about twice the size). Only affects new thumbnails. |
| sillytavern.thumbnails.quality | int | `95` | JPG thumbnail quality (0-100). |
| sillytavern.thumbnails.dimensions | string | `"'bg': [160, 90], 'avatar': [96, 144], 'persona': [96, 144]"` | Maximum thumbnail dimensions per type, as `[width, height]`. |
| sillytavern.performance.lazyLoadCharacters | bool | `false` | Lazy load character cards. Improves performance with large card libraries but may be incompatible with some extensions. |
| sillytavern.performance.memoryCacheCapacity | string | `"100mb"` | Maximum memory used by parsed character cards. `0` disables memory caching. |
| sillytavern.performance.useDiskCache | bool | `true` | Cache character cards on disk. Improves performance with large card libraries. |
| sillytavern.performance.requestCompression.enabled | bool | `false` | Enable request compression. |
| sillytavern.performance.requestCompression.minPayloadSize | string | `"256kb"` | Minimum payload size to compress. `0` compresses every request. |
| sillytavern.performance.requestCompression.maxPayloadSize | string | `"8mb"` | Maximum payload size to compress. `0` removes the limit. |
| sillytavern.performance.requestCompression.timeout | int | `4000` | Request compression timeout in milliseconds. |
| sillytavern.cacheBuster.enabled | bool | `false` | Clear the browser cache on first load or after uploading image files. |
| sillytavern.cacheBuster.userAgentPattern | string | `""` | Only clear the cache for user agents matching this regex, e.g. `firefox|safari` (case-insensitive). |
| sillytavern.allowKeysExposure | bool | `false` | Allow secret keys to be exposed through the API. |
| sillytavern.skipContentCheck | bool | `false` | Skip the checks for new default content. |
| sillytavern.whitelistImportDomains | list | `["localhost","cdn.discordapp.moe","files.catbox.moe","raw.githubusercontent.com"]` | Hosts allowed for card downloads. |
| sillytavern.requestOverrides | list | `[]` | Header overrides for API requests (KoboldAI and Text Completion APIs). The host includes the port when it is not 80 or 443. |
| sillytavern.extensions.enabled | bool | `true` | Enable UI extensions. |
| sillytavern.extensions.autoUpdate | bool | `true` | Update extensions automatically when a release version changes. |
| sillytavern.extensions.models.autoDownload | bool | `true` | Download extension models from HuggingFace automatically. |
| sillytavern.extensions.models.classification | string | `"Cohee/distilbert-base-uncased-go-emotions-onnx"` | Classification model (HuggingFace model ID, ONNX format). |
| sillytavern.extensions.models.captioning | string | `"Xenova/vit-gpt2-image-captioning"` | Captioning model (HuggingFace model ID, ONNX format). |
| sillytavern.extensions.models.embedding | string | `"Cohee/jina-embeddings-v2-base-en"` | Embedding model (HuggingFace model ID, ONNX format). |
| sillytavern.extensions.models.speechToText | string | `"Xenova/whisper-small"` | Speech-to-text model (HuggingFace model ID, ONNX format). |
| sillytavern.extensions.models.textToSpeech | string | `"Xenova/speecht5_tts"` | Text-to-speech model (HuggingFace model ID, ONNX format). |
| sillytavern.git.backend | string | `"auto"` | Git backend for plugin and extension repositories: `auto` (system git, falling back to the integrated backend), `system` or `builtin`. |
| sillytavern.enableDownloadableTokenizers | bool | `true` | Download additional model tokenizers on demand. When disabled, another local tokenizer is used. |
| sillytavern.promptPlaceholder | string | `"[Start a new chat]"` | Placeholder message used in strict prompt post-processing mode when the prompt doesn't start with a user message. |
| sillytavern.openai.randomizeUserId | bool | `false` | Send a random user ID to the OpenAI completion API. |
| sillytavern.openai.captionSystemPrompt | string | `""` | System message added to the start of every caption completion prompt, e.g. `Perform the instructions to the best of your ability.\n` (for LLaVA). Not used in image inlining mode. |
| sillytavern.deepl.formality | string | `"default"` | DeepL formality: `default`, `more`, `less`, `prefer_more` or `prefer_less`. |
| sillytavern.mistral.enablePrefix | bool | `false` | Prefill the reply with the last assistant message in the prompt. The prefix is echoed into the completion. |
| sillytavern.ollama.keepAlive | int | `-1` | How long the model stays loaded after a request: `-1` (indefinitely), `0` (unload immediately) or a number of seconds. |
| sillytavern.ollama.batchSize | int | `-1` | Batch size (`num_batch`) of generation requests: `-1` uses the model default, otherwise a power of 2. |
| sillytavern.claude.enableSystemPromptCache | bool | `false` | Cache the system prompt (if supported). Only useful when the prompt before the chat history is static, otherwise cache misses cost more. See https://platform.claude.com/docs/en/build-with-claude/prompt-caching |
| sillytavern.claude.cachingAtDepth | int | `-1` | Cache the message history at this depth (if supported). `0` should suit most use cases; a negative number disables it. Use with caution. |
| sillytavern.claude.extendedTTL | bool | `false` | Use a 1h cache TTL (base price x 2) instead of the default 5m (base price x 1.25). |
| sillytavern.claude.enableAdaptiveThinking | bool | `false` | Enable adaptive thinking for supported models. Disable to enforce legacy thinking with a thinking budget. See https://platform.claude.com/docs/en/build-with-claude/adaptive-thinking |
| sillytavern.gemini.apiVersion | string | `"v1beta"` | API endpoint version: `v1beta` or `v1alpha`. |
| sillytavern.gemini.thoughtSignatures | bool | `true` | Add thought signatures to requests (if available). Gemini 3 and above only. |
| sillytavern.gemini.enableSystemPromptCache | bool | `false` | Cache the system prompt (if supported). OpenRouter only. Only useful when the prompt before the chat history is static. |
| sillytavern.gemini.image.personGeneration | string | `"allow_adult"` | Imagen person generation setting. Empty uses the API default. See https://ai.google.dev/gemini-api/docs/imagen#imagen-configuration |
| sillytavern.enableServerPlugins | bool | `false` | Enable server plugins. |
| sillytavern.enableServerPluginsAutoUpdate | bool | `true` | Update server plugins automatically on startup. |

----------------------------------------------
Autogenerated from chart metadata using [helm-docs v1.15.1](https://github.com/norwoodj/helm-docs/releases/v1.15.1)
