# Kan

<img src="https://raw.githubusercontent.com/kanbn/kan/main/apps/web/public/icon-512.png" align="right" width="92" alt="Kan logo">

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 0.9.0](https://img.shields.io/badge/AppVersion-0.9.0-informational?style=flat-square)

Kan, an open-source project management tool and Trello alternative.

**Homepage:** <https://kan.bn>

> [!NOTE]
> This chart is not maintained by the upstream project. Report any issues with the chart
> [here](https://github.com/nadd3r/helm-charts/issues/new?assignees=nadd3r&labels=bug&template=bug_report.yaml&name=kanbn&version=0.1.0).

## Prerequisites

- Helm 3.8+ (OCI registry support)
- A PostgreSQL database, e.g. from [CloudNativePG](https://cloudnative-pg.io) or a managed provider. The chart
  does not deploy one
- Optional: Redis, to share rate limits between replicas
- Optional: S3 or S3-compatible storage for avatars and attachments, and an SMTP server for email
- The Gateway API CRDs and a Gateway controller, if `httpRoute.enabled` is true

## Installing the Chart

Charts are published as OCI artifacts to the GitHub Container Registry.
To install the chart with the release name `kanbn`:

```console
helm install kanbn oci://ghcr.io/nadd3r/helm-charts/kanbn --version 0.1.0 \
  --set kan.baseUrl=https://kan.example.com \
  --set kan.auth.secret=$(openssl rand -base64 32) \
  --set kan.database.url=postgresql://<user>:<password>@<host>:5432/<database>
```

### Verifying the Chart

Every release is signed with [Cosign](https://docs.sigstore.dev/cosign/) keyless signing.
To verify the signature before installing:

```console
cosign verify ghcr.io/nadd3r/helm-charts/kanbn:0.1.0 \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity https://github.com/nadd3r/helm-charts/.github/workflows/release-charts.yaml@refs/heads/main
```

## Upgrading the Chart

```console
helm upgrade kanbn oci://ghcr.io/nadd3r/helm-charts/kanbn --version 0.1.0 -f values.yaml
```

While the chart is below `1.0.0`, a minor version bump (`0.x.0`) may rename or move values. Read the notes below
before upgrading across one.

With `api.runMigrations` enabled (the default), the API applies the database migrations of the new version when
it starts. Back up the database before upgrading: Kan migrations cannot always be rolled back. Read the
[Kan release notes](https://github.com/kanbn/kan/releases) before upgrading, especially between minor versions.

## Uninstalling the Chart

```console
helm uninstall kanbn
```

This removes all the Kubernetes resources associated with the chart and deletes the release.

Kan's data lives in the external database and storage, which are not deleted.

## Configuration

Every parameter is listed in the [Values](#values) section below. The [values.yaml](./values.yaml) file contains
the same documentation along with commented-out examples.

Specify each parameter using the `--set key=value[,key=value]` argument, or provide a YAML file with `-f`:

```console
helm install kanbn oci://ghcr.io/nadd3r/helm-charts/kanbn -f values.yaml
```

Values marked as _templated_ are rendered with Helm's `tpl` function, so they can reference other values or
release information such as `{{ .Release.Namespace }}`.

Every chart supports these common values:

| Value | Description |
| ----- | ----------- |
| `nameOverride` / `fullnameOverride` | Override the generated resource names. |
| `commonLabels` / `commonAnnotations` | Labels and annotations added to every resource. |
| `extraObjects` | Extra Kubernetes manifests deployed with the release. |

### Architecture

The chart runs Kan as two Deployments, using the split images from the upstream project:

| Component | Image                   | Port | Exposed                                        |
| --------- | ----------------------- | ---- | ---------------------------------------------- |
| `web`     | `ghcr.io/kanbn/kan-web` | 3000 | Yes, through `ingress` or `httpRoute`          |
| `api`     | `ghcr.io/kanbn/kan-api` | 4000 | No, the api Service is internal to the cluster |

The web container serves the UI and forwards `/api/auth` and `/api/v1` requests to the api Service, so only the
web Service needs to be exposed. Scale `web.replicaCount` to serve more users; every web pod uses the same api
Service.

Both containers receive the whole Kan configuration from the `kan` values: settings in a ConfigMap, credentials
in a Secret, and values from existing Secrets as `secretKeyRef` environment variables. Empty values are not
set, so Kan's own defaults apply.

### External Database

Kan needs PostgreSQL. Give the connection URL inline or from an existing Secret. For example, with a
[CloudNativePG](https://cloudnative-pg.io) cluster named `kan-db`, whose `kan-db-app` Secret holds the URL in
the `uri` key:

```yaml
kan:
  database:
    existingSecret:
      name: kan-db-app
      key: uri
```

Add `?sslmode=require` to the URL to connect over TLS.

### Database Migrations

By default the API runs the database migrations when it starts (`RUN_MIGRATIONS=true`), and its startup probe
allows up to 10 minutes for them. The API Deployment rolls out one pod at a time, so only one pod applies them.

To run the migrations yourself instead, disable `api.runMigrations` and run them before every upgrade, for
example with the upstream `ghcr.io/kanbn/kan-migrate` image in `initContainers`. Init containers run in the pods
of both Deployments.

### Secrets

Every credential can be set inline, in which case the chart stores it in a Secret, or read from an existing
Secret with `existingSecret.name` and the matching key(s):

| Values                 | Variables                                  |
| ---------------------- | ------------------------------------------ |
| `kan.auth`             | `BETTER_AUTH_SECRET`                       |
| `kan.database`         | `POSTGRES_URL`                             |
| `kan.redis`            | `REDIS_URL`                                |
| `kan.adminApiKey`      | `KAN_ADMIN_API_KEY`                        |
| `kan.oidc`             | `OIDC_CLIENT_ID`, `OIDC_CLIENT_SECRET`     |
| `kan.providers.<name>` | `<NAME>_CLIENT_ID`, `<NAME>_CLIENT_SECRET` |
| `kan.email.smtp`       | `SMTP_USER`, `SMTP_PASSWORD`               |
| `kan.storage`          | `S3_ACCESS_KEY_ID`, `S3_SECRET_ACCESS_KEY` |
| `kan.trello`           | `TRELLO_APP_API_KEY`                       |

The default keys match the variable names, so one Secret can hold every credential:

```yaml
kan:
  auth:
    existingSecret:
      name: kan-secrets
  database:
    existingSecret:
      name: kan-secrets
  email:
    smtp:
      existingSecret:
        name: kan-secrets
```

### Exposing Kan

Expose the web Service with an Ingress (`ingress.enabled`) or a Gateway API HTTPRoute (`httpRoute.enabled`), and
set `kan.baseUrl` to the same public URL. Sign-in fails on any other URL.

```yaml
httpRoute:
  enabled: true
  parentRefs:
    - name: gateway
      namespace: network
      sectionName: https
  hostnames:
    - kan.example.com

kan:
  baseUrl: https://kan.example.com
  rateLimitIpHeader: x-real-ip
```

Set `kan.rateLimitIpHeader` to the header your proxy sets with the client IP; otherwise clients can spoof the
`X-Forwarded-For` header to avoid rate limits.

### Sign-In

Email and password sign-in is enabled by default (`kan.auth.allowCredentials`). Anyone who can reach Kan can sign
up until `kan.auth.disableSignUp` is enabled; invited users can still join afterwards.

To sign in with an OpenID Connect provider such as Authentik, Authelia, Keycloak or Pocket ID, register
`<baseUrl>/api/auth/callback/oidc` as the redirect URI:

```yaml
kan:
  auth:
    allowCredentials: false
    disableSignUp: true
  oidc:
    discoveryUrl: https://auth.example.com/application/o/kan/.well-known/openid-configuration
    existingSecret:
      name: kan-oidc
      clientIdKey: client-id
      clientSecretKey: client-secret
```

The social providers under `kan.providers` (Apple, Discord, Dropbox, GitHub, GitLab, Google, Kick, LinkedIn,
Microsoft, Reddit, Roblox, Spotify, TikTok, Twitch, Twitter, VK and Zoom) are enabled when both their client ID
and secret are set. Their redirect URI is `<baseUrl>/api/auth/callback/<provider>`.

### Email and Storage

Email (invitations, sign-in codes, password resets) needs an SMTP server:

```yaml
kan:
  email:
    from: Kan <kan@example.com>
    smtp:
      host: smtp.example.com
      port: 587
      secure: false
      existingSecret:
        name: kan-smtp
```

Avatars and attachments need S3 or S3-compatible storage. For example, with MinIO:

```yaml
kan:
  storage:
    endpoint: https://minio.example.com
    publicUrl: https://minio.example.com
    forcePathStyle: true
    avatarBucket: kan-avatars
    attachmentsBucket: kan-attachments
    existingSecret:
      name: kan-s3
```

## Limitations

- The chart does not deploy PostgreSQL or Redis.
- The web container writes its runtime settings to `public/__ENV.js` when it starts, so its root filesystem
  cannot be read-only.
- With `api.runMigrations` enabled, a first install with more than one API replica starts several pods that apply
  the migrations at the same time. The pods that fail restart and recover, but installing with one replica and
  scaling up afterwards avoids it.
- Kan's releases are all marked as pre-releases. When overriding `web.image.tag` or `api.image.tag`, use the same
  version for both.

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| David Nader | <noreply@sud0.net> | <https://github.com/nadd3r> |

## Source Code

* <https://github.com/kanbn/kan>
* <https://github.com/nadd3r/helm-charts/tree/main/charts/kanbn>

## Values

### Common

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| nameOverride | string | `""` | Override the chart name. |
| fullnameOverride | string | `""` | Override the fully qualified app name. |
| commonLabels | object | `{}` | Labels added to every resource (templated). |
| commonAnnotations | object | `{}` | Annotations added to every resource (templated). |
| extraObjects | list | `[]` | Extra Kubernetes manifests to deploy alongside the chart (templated). |

### Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| imagePullSecrets | list | `[]` | Secrets for pulling images from a private registry, e.g. `[{name: regcred}]`. Used by both Deployments. |

### Service Account

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| serviceAccount.create | bool | `false` | Create a ServiceAccount, used by both Deployments. |
| serviceAccount.automount | bool | `false` | Automatically mount the ServiceAccount's API credentials. |
| serviceAccount.annotations | object | `{}` | Annotations added to the ServiceAccount (templated). |
| serviceAccount.name | string | `""` | ServiceAccount name. Generated from the fullname template when empty and `create` is true. |

### Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| podSecurityContext | object | `{"fsGroup":1000,"runAsGroup":1000,"runAsNonRoot":true,"runAsUser":1000,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security context, used by both Deployments. The Kan images run as UID and GID 1000. |
| initContainers | list | `[]` | Init containers (templated), added to the pods of both Deployments. |

### Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| nodeSelector | object | `{}` | Node labels for pod assignment. Used by both Deployments unless `web.nodeSelector` or `api.nodeSelector` is set. |
| tolerations | list | `[]` | Tolerations for pod assignment. Used by both Deployments unless `web.tolerations` or `api.tolerations` is set. |
| affinity | object | `{}` | Affinity rules for pod assignment (templated). Used by both Deployments unless `web.affinity` or `api.affinity` is set. |
| topologySpreadConstraints | list | `[]` | Topology spread constraints for the pods (templated). Used by both Deployments unless `web.topologySpreadConstraints` or `api.topologySpreadConstraints` is set. |

### Web Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| web.replicaCount | int | `1` | Number of web replicas. Scale this up to serve more users; every replica uses the same api Service. |
| web.strategy | object | `{"rollingUpdate":{"maxSurge":1,"maxUnavailable":0},"type":"RollingUpdate"}` | Deployment update strategy. |
| web.deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Web Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| web.image.repository | string | `"ghcr.io/kanbn/kan-web"` | Image repository. |
| web.image.tag | string | `""` | Image tag. Defaults to the chart `appVersion`. |
| web.image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |

### Web Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| web.podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| web.podLabels | object | `{}` | Labels added to the pod (templated). |
| web.priorityClassName | string | `""` | Priority class for the pod. |
| web.dnsPolicy | string | `""` | Pod DNS policy (templated). |
| web.dnsConfig | object | `{}` | Pod DNS config (templated). |
| web.extraVolumes | list | `[]` | Extra volumes added to the pod (templated). |

### Web Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| web.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":false}` | Container security context. The root filesystem is writable because the web container writes the runtime `NEXT_PUBLIC_*` settings to `public/__ENV.js` when it starts. |
| web.resources | object | `{}` | Container resource requests and limits. |
| web.livenessProbe | object | `{"failureThreshold":6,"httpGet":{"path":"/api/health","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container liveness probe. `/api/health` returns 503 when Kan cannot reach the database. |
| web.readinessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/api/health","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container readiness probe. |
| web.startupProbe | object | `{"failureThreshold":30,"httpGet":{"path":"/api/health","port":"http"},"periodSeconds":5,"timeoutSeconds":5}` | Container startup probe. |
| web.extraEnv | list | `[]` | Extra environment variables (templated). They take precedence over the variables set by the chart. |
| web.extraEnvFrom | list | `[]` | Extra environment variable sources (templated). |
| web.extraVolumeMounts | list | `[]` | Extra volume mounts added to the container (templated). |

### Web Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| web.nodeSelector | object | `{}` | Node labels for pod assignment. Overrides the top-level `nodeSelector`. |
| web.tolerations | list | `[]` | Tolerations for pod assignment. Overrides the top-level `tolerations`. |
| web.affinity | object | `{}` | Affinity rules for pod assignment (templated). Overrides the top-level `affinity`. |
| web.topologySpreadConstraints | list | `[]` | Topology spread constraints for the pod (templated). Overrides the top-level `topologySpreadConstraints`. |

### Web Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| web.service.type | string | `"ClusterIP"` | Service type. |
| web.service.port | int | `3000` | Service port. The container listens on port 3000. |
| web.service.annotations | object | `{}` | Annotations added to the Service (templated). |

### API Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| api.runMigrations | bool | `true` | Run the database migrations when the API starts (`RUN_MIGRATIONS`). When disabled, run them yourself before upgrading, e.g. with the `ghcr.io/kanbn/kan-migrate` image in `initContainers`. |
| api.replicaCount | int | `1` | Number of api replicas. |
| api.strategy | object | `{"rollingUpdate":{"maxSurge":1,"maxUnavailable":0},"type":"RollingUpdate"}` | Deployment update strategy. With `runMigrations`, new pods should start one at a time, so that only one pod applies the migrations. |
| api.deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### API Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| api.image.repository | string | `"ghcr.io/kanbn/kan-api"` | Image repository. |
| api.image.tag | string | `""` | Image tag. Defaults to the chart `appVersion`. |
| api.image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |

### API Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| api.podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| api.podLabels | object | `{}` | Labels added to the pod (templated). |
| api.priorityClassName | string | `""` | Priority class for the pod. |
| api.dnsPolicy | string | `""` | Pod DNS policy (templated). |
| api.dnsConfig | object | `{}` | Pod DNS config (templated). |
| api.extraVolumes | list | `[]` | Extra volumes added to the pod (templated). |

### API Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| api.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | Container security context. |
| api.resources | object | `{}` | Container resource requests and limits. |
| api.livenessProbe | object | `{"failureThreshold":6,"httpGet":{"path":"/health","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container liveness probe. `/health` returns 503 when the API cannot reach the database. |
| api.readinessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/health","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container readiness probe. |
| api.startupProbe | object | `{"failureThreshold":60,"httpGet":{"path":"/health","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container startup probe. Allows up to 10 minutes for the migrations to run on startup. |
| api.extraEnv | list | `[]` | Extra environment variables (templated). They take precedence over the variables set by the chart. |
| api.extraEnvFrom | list | `[]` | Extra environment variable sources (templated). |
| api.extraVolumeMounts | list | `[]` | Extra volume mounts added to the container (templated). |

### API Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| api.nodeSelector | object | `{}` | Node labels for pod assignment. Overrides the top-level `nodeSelector`. |
| api.tolerations | list | `[]` | Tolerations for pod assignment. Overrides the top-level `tolerations`. |
| api.affinity | object | `{}` | Affinity rules for pod assignment (templated). Overrides the top-level `affinity`. |
| api.topologySpreadConstraints | list | `[]` | Topology spread constraints for the pod (templated). Overrides the top-level `topologySpreadConstraints`. |

### API Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| api.service.port | int | `4000` | Service port. The Service is always `ClusterIP`; the container listens on port 4000. |
| api.service.annotations | object | `{}` | Annotations added to the Service (templated). |

### Networking

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| ingress.enabled | bool | `false` | Create an Ingress for the web Service. |
| ingress.className | string | `""` | IngressClass name. |
| ingress.annotations | object | `{}` | Annotations added to the Ingress (templated). |
| ingress.hosts | list | `[{"host":"kan.example.com","paths":[{"path":"/","pathType":"Prefix"}]}]` | Ingress hosts and paths. |
| ingress.tls | list | `[]` | Ingress TLS configuration. |
| httpRoute.enabled | bool | `false` | Create a Gateway API HTTPRoute for the web Service. |
| httpRoute.annotations | object | `{}` | Annotations added to the HTTPRoute (templated). |
| httpRoute.parentRefs | list | `[{"name":"gateway","sectionName":"http"}]` | Gateways the HTTPRoute is attached to. |
| httpRoute.hostnames | list | `["kan.example.com"]` | Hostnames matched by the HTTPRoute. |
| httpRoute.rules | list | `[{"matches":[{"path":{"type":"PathPrefix","value":"/"}}]}]` | HTTPRoute rules. Each rule is routed to the web Service. |

### Kan

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.baseUrl | string | `""` | Public URL of Kan, e.g. `https://kan.example.com` (`NEXT_PUBLIC_BASE_URL`). Required. |
| kan.logLevel | string | `""` | Log level: `debug`, `info`, `warn` or `error` (`LOG_LEVEL`). Kan defaults to `info`. |
| kan.disableRealtimeUpdates | bool | `false` | Stop open boards from updating in real time (`DISABLE_REALTIME_UPDATES`). |
| kan.webhookAllowPrivateIps | bool | `false` | Let webhooks reach private network addresses, such as a service on your LAN (`WEBHOOK_ALLOW_PRIVATE_IPS`). Loopback and link-local addresses stay blocked. Never enable this on an instance other people can sign up to. |
| kan.whiteLabelHidePoweredBy | bool | `false` | Hide the "Powered by Kan" branding on public boards and emails (`NEXT_PUBLIC_WHITE_LABEL_HIDE_POWERED_BY`). |
| kan.rateLimitIpHeader | string | `""` | The only header trusted for the client IP when rate limiting (`RATE_LIMIT_IP_HEADER`), e.g. `cf-connecting-ip` behind Cloudflare or `x-real-ip` behind nginx. When empty, the first `X-Forwarded-For` entry is used, which clients can spoof. |
| kan.adminApiKey.value | string | `""` | Admin API key (`KAN_ADMIN_API_KEY`). Ignored when `existingSecret.name` is set. |
| kan.adminApiKey.existingSecret.name | string | `""` | Use an existing Secret for the admin API key. |
| kan.adminApiKey.existingSecret.key | string | `"KAN_ADMIN_API_KEY"` | Key in the existing Secret holding the admin API key. |

### Database

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.database.url | string | `""` | Postgres connection URL (`POSTGRES_URL`), e.g. `postgresql://kan:password@postgres:5432/kan`. Add `?sslmode=require` to connect over TLS. Required unless `existingSecret.name` is set. |
| kan.database.existingSecret.name | string | `""` | Use an existing Secret for the connection URL, e.g. the `<cluster>-app` Secret of a CloudNativePG cluster. |
| kan.database.existingSecret.key | string | `"POSTGRES_URL"` | Key in the existing Secret holding the connection URL. CloudNativePG uses `uri`. |

### Redis

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.redis.url | string | `""` | Redis connection URL (`REDIS_URL`), e.g. `redis://default:password@redis:6379`. Ignored when `existingSecret.name` is set. |
| kan.redis.existingSecret.name | string | `""` | Use an existing Secret for the connection URL. |
| kan.redis.existingSecret.key | string | `"REDIS_URL"` | Key in the existing Secret holding the connection URL. |

### Auth

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.auth.secret | string | `""` | Secret used to sign sessions (`BETTER_AUTH_SECRET`), at least 32 random characters, e.g. from `openssl rand -base64 32`. Required unless `existingSecret.name` is set. |
| kan.auth.existingSecret.name | string | `""` | Use an existing Secret for the auth secret. |
| kan.auth.existingSecret.key | string | `"BETTER_AUTH_SECRET"` | Key in the existing Secret holding the auth secret. |
| kan.auth.allowCredentials | bool | `true` | Allow sign in and sign up with email and password (`NEXT_PUBLIC_ALLOW_CREDENTIALS`). Only disable this when an OIDC or social provider is configured, otherwise nobody can create the first account. |
| kan.auth.disableSignUp | bool | `false` | Stop new sign-ups (`NEXT_PUBLIC_DISABLE_SIGN_UP`). Invited users can still join. Enable it after the first account is created. |
| kan.auth.trustedOrigins | list | `[]` | Extra origins trusted for authentication requests (`BETTER_AUTH_TRUSTED_ORIGINS`). `baseUrl` is always trusted. |
| kan.auth.allowedDomains | list | `[]` | Restrict OIDC and social sign-ins to these email domains (`BETTER_AUTH_ALLOWED_DOMAINS`). With Google, the first domain is also sent as the hosted domain. |
| kan.auth.cookieDomain | string | `""` | Domain the auth cookies are set for (`BETTER_AUTH_COOKIE_DOMAIN`), e.g. `example.com` to share sign-in across subdomains. |
| kan.auth.cookiePrefix | string | `""` | Auth cookie name prefix (`BETTER_AUTH_COOKIE_PREFIX`). Kan defaults to `kan`. Give each instance its own prefix when they share `cookieDomain`. |

### OIDC

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.oidc.discoveryUrl | string | `""` | OIDC discovery URL (`OIDC_DISCOVERY_URL`), e.g. `https://auth.example.com/application/o/kan/.well-known/openid-configuration`. Enables OIDC sign-in. |
| kan.oidc.clientId | string | `""` | OIDC client ID (`OIDC_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.oidc.clientSecret | string | `""` | OIDC client secret (`OIDC_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.oidc.existingSecret.name | string | `""` | Use an existing Secret for the OIDC client ID and secret. |
| kan.oidc.existingSecret.clientIdKey | string | `"OIDC_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.oidc.existingSecret.clientSecretKey | string | `"OIDC_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### Apple

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.apple.clientId | string | `""` | Apple client ID (`APPLE_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.apple.clientSecret | string | `""` | Apple client secret (`APPLE_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.apple.appBundleIdentifier | string | `""` | Apple app bundle identifier (`APPLE_APP_BUNDLE_IDENTIFIER`). |
| kan.providers.apple.existingSecret.name | string | `""` | Use an existing Secret for the Apple client ID and secret. |
| kan.providers.apple.existingSecret.clientIdKey | string | `"APPLE_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.apple.existingSecret.clientSecretKey | string | `"APPLE_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### Discord

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.discord.clientId | string | `""` | Discord client ID (`DISCORD_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.discord.clientSecret | string | `""` | Discord client secret (`DISCORD_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.discord.existingSecret.name | string | `""` | Use an existing Secret for the Discord client ID and secret. |
| kan.providers.discord.existingSecret.clientIdKey | string | `"DISCORD_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.discord.existingSecret.clientSecretKey | string | `"DISCORD_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### Dropbox

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.dropbox.clientId | string | `""` | Dropbox client ID (`DROPBOX_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.dropbox.clientSecret | string | `""` | Dropbox client secret (`DROPBOX_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.dropbox.existingSecret.name | string | `""` | Use an existing Secret for the Dropbox client ID and secret. |
| kan.providers.dropbox.existingSecret.clientIdKey | string | `"DROPBOX_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.dropbox.existingSecret.clientSecretKey | string | `"DROPBOX_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### GitHub

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.github.clientId | string | `""` | GitHub client ID (`GITHUB_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.github.clientSecret | string | `""` | GitHub client secret (`GITHUB_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.github.existingSecret.name | string | `""` | Use an existing Secret for the GitHub client ID and secret. |
| kan.providers.github.existingSecret.clientIdKey | string | `"GITHUB_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.github.existingSecret.clientSecretKey | string | `"GITHUB_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### GitLab

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.gitlab.clientId | string | `""` | GitLab client ID (`GITLAB_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.gitlab.clientSecret | string | `""` | GitLab client secret (`GITLAB_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.gitlab.issuer | string | `""` | GitLab issuer URL for self-managed GitLab (`GITLAB_ISSUER`), e.g. `https://gitlab.example.com`. |
| kan.providers.gitlab.existingSecret.name | string | `""` | Use an existing Secret for the GitLab client ID and secret. |
| kan.providers.gitlab.existingSecret.clientIdKey | string | `"GITLAB_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.gitlab.existingSecret.clientSecretKey | string | `"GITLAB_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### Google

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.google.clientId | string | `""` | Google client ID (`GOOGLE_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.google.clientSecret | string | `""` | Google client secret (`GOOGLE_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.google.existingSecret.name | string | `""` | Use an existing Secret for the Google client ID and secret. |
| kan.providers.google.existingSecret.clientIdKey | string | `"GOOGLE_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.google.existingSecret.clientSecretKey | string | `"GOOGLE_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### Kick

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.kick.clientId | string | `""` | Kick client ID (`KICK_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.kick.clientSecret | string | `""` | Kick client secret (`KICK_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.kick.existingSecret.name | string | `""` | Use an existing Secret for the Kick client ID and secret. |
| kan.providers.kick.existingSecret.clientIdKey | string | `"KICK_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.kick.existingSecret.clientSecretKey | string | `"KICK_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### LinkedIn

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.linkedin.clientId | string | `""` | LinkedIn client ID (`LINKEDIN_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.linkedin.clientSecret | string | `""` | LinkedIn client secret (`LINKEDIN_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.linkedin.existingSecret.name | string | `""` | Use an existing Secret for the LinkedIn client ID and secret. |
| kan.providers.linkedin.existingSecret.clientIdKey | string | `"LINKEDIN_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.linkedin.existingSecret.clientSecretKey | string | `"LINKEDIN_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### Microsoft

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.microsoft.clientId | string | `""` | Microsoft client ID (`MICROSOFT_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.microsoft.clientSecret | string | `""` | Microsoft client secret (`MICROSOFT_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.microsoft.existingSecret.name | string | `""` | Use an existing Secret for the Microsoft client ID and secret. |
| kan.providers.microsoft.existingSecret.clientIdKey | string | `"MICROSOFT_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.microsoft.existingSecret.clientSecretKey | string | `"MICROSOFT_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### Reddit

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.reddit.clientId | string | `""` | Reddit client ID (`REDDIT_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.reddit.clientSecret | string | `""` | Reddit client secret (`REDDIT_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.reddit.existingSecret.name | string | `""` | Use an existing Secret for the Reddit client ID and secret. |
| kan.providers.reddit.existingSecret.clientIdKey | string | `"REDDIT_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.reddit.existingSecret.clientSecretKey | string | `"REDDIT_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### Roblox

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.roblox.clientId | string | `""` | Roblox client ID (`ROBLOX_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.roblox.clientSecret | string | `""` | Roblox client secret (`ROBLOX_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.roblox.existingSecret.name | string | `""` | Use an existing Secret for the Roblox client ID and secret. |
| kan.providers.roblox.existingSecret.clientIdKey | string | `"ROBLOX_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.roblox.existingSecret.clientSecretKey | string | `"ROBLOX_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### Spotify

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.spotify.clientId | string | `""` | Spotify client ID (`SPOTIFY_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.spotify.clientSecret | string | `""` | Spotify client secret (`SPOTIFY_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.spotify.existingSecret.name | string | `""` | Use an existing Secret for the Spotify client ID and secret. |
| kan.providers.spotify.existingSecret.clientIdKey | string | `"SPOTIFY_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.spotify.existingSecret.clientSecretKey | string | `"SPOTIFY_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### TikTok

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.tiktok.clientId | string | `""` | TikTok client ID (`TIKTOK_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.tiktok.clientSecret | string | `""` | TikTok client secret (`TIKTOK_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.tiktok.clientKey | string | `""` | TikTok client key (`TIKTOK_CLIENT_KEY`). |
| kan.providers.tiktok.existingSecret.name | string | `""` | Use an existing Secret for the TikTok client ID and secret. |
| kan.providers.tiktok.existingSecret.clientIdKey | string | `"TIKTOK_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.tiktok.existingSecret.clientSecretKey | string | `"TIKTOK_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### Twitch

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.twitch.clientId | string | `""` | Twitch client ID (`TWITCH_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.twitch.clientSecret | string | `""` | Twitch client secret (`TWITCH_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.twitch.existingSecret.name | string | `""` | Use an existing Secret for the Twitch client ID and secret. |
| kan.providers.twitch.existingSecret.clientIdKey | string | `"TWITCH_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.twitch.existingSecret.clientSecretKey | string | `"TWITCH_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### Twitter

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.twitter.clientId | string | `""` | Twitter (X) client ID (`TWITTER_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.twitter.clientSecret | string | `""` | Twitter (X) client secret (`TWITTER_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.twitter.existingSecret.name | string | `""` | Use an existing Secret for the Twitter client ID and secret. |
| kan.providers.twitter.existingSecret.clientIdKey | string | `"TWITTER_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.twitter.existingSecret.clientSecretKey | string | `"TWITTER_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### VK

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.vk.clientId | string | `""` | VK client ID (`VK_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.vk.clientSecret | string | `""` | VK client secret (`VK_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.vk.existingSecret.name | string | `""` | Use an existing Secret for the VK client ID and secret. |
| kan.providers.vk.existingSecret.clientIdKey | string | `"VK_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.vk.existingSecret.clientSecretKey | string | `"VK_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### Zoom

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.providers.zoom.clientId | string | `""` | Zoom client ID (`ZOOM_CLIENT_ID`). Ignored when `existingSecret.name` is set. |
| kan.providers.zoom.clientSecret | string | `""` | Zoom client secret (`ZOOM_CLIENT_SECRET`). Ignored when `existingSecret.name` is set. |
| kan.providers.zoom.existingSecret.name | string | `""` | Use an existing Secret for the Zoom client ID and secret. |
| kan.providers.zoom.existingSecret.clientIdKey | string | `"ZOOM_CLIENT_ID"` | Key in the existing Secret holding the client ID. |
| kan.providers.zoom.existingSecret.clientSecretKey | string | `"ZOOM_CLIENT_SECRET"` | Key in the existing Secret holding the client secret. |

### Email

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.email.disabled | bool | `false` | Turn every email feature off (`NEXT_PUBLIC_DISABLE_EMAIL`). |
| kan.email.from | string | `""` | Sender address (`EMAIL_FROM`), e.g. `Kan <kan@example.com>`. |
| kan.email.smtp.host | string | `""` | SMTP server host (`SMTP_HOST`). |
| kan.email.smtp.port | int | `465` | SMTP server port (`SMTP_PORT`). |
| kan.email.smtp.secure | bool | `true` | Connect with TLS from the start (`SMTP_SECURE`). Disable it for STARTTLS, e.g. on port 587. |
| kan.email.smtp.rejectUnauthorized | bool | `true` | Reject SMTP servers with invalid TLS certificates (`SMTP_REJECT_UNAUTHORIZED`). |
| kan.email.smtp.user | string | `""` | SMTP username (`SMTP_USER`). Ignored when `existingSecret.name` is set. |
| kan.email.smtp.password | string | `""` | SMTP password (`SMTP_PASSWORD`). Ignored when `existingSecret.name` is set. |
| kan.email.smtp.existingSecret.name | string | `""` | Use an existing Secret for the SMTP username and password. |
| kan.email.smtp.existingSecret.userKey | string | `"SMTP_USER"` | Key in the existing Secret holding the username. |
| kan.email.smtp.existingSecret.passwordKey | string | `"SMTP_PASSWORD"` | Key in the existing Secret holding the password. |

### Storage

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.storage.region | string | `""` | S3 region (`S3_REGION`). Kan defaults to `us-east-1`; most S3-compatible providers ignore it. |
| kan.storage.endpoint | string | `""` | S3 endpoint for S3-compatible providers (`S3_ENDPOINT`), e.g. `https://minio.example.com`. Leave empty for AWS S3 and set `publicUrl` instead. |
| kan.storage.forcePathStyle | bool | `false` | Use path-style URLs (`S3_FORCE_PATH_STYLE`). Most self-hosted providers such as MinIO need it. |
| kan.storage.useVirtualHostedUrls | bool | `false` | Use virtual-hosted-style URLs (`bucket.domain`) for files in the browser (`NEXT_PUBLIC_USE_VIRTUAL_HOSTED_URLS`). |
| kan.storage.publicUrl | string | `""` | Public base URL of the storage (`NEXT_PUBLIC_STORAGE_URL`). Required for attachment downloads; with `endpoint` it also forms the download allowlist. |
| kan.storage.domain | string | `""` | Storage domain used to build file URLs (`NEXT_PUBLIC_STORAGE_DOMAIN`). |
| kan.storage.avatarBucket | string | `""` | Bucket for avatars (`NEXT_PUBLIC_AVATAR_BUCKET_NAME`). |
| kan.storage.attachmentsBucket | string | `""` | Bucket for attachments (`NEXT_PUBLIC_ATTACHMENTS_BUCKET_NAME`). |
| kan.storage.avatarUploadLimit | string | `""` | Avatar upload size limit in bytes (`S3_AVATAR_UPLOAD_LIMIT`). Kan defaults to 2 MiB. |
| kan.storage.accessKeyId | string | `""` | S3 access key ID (`S3_ACCESS_KEY_ID`). Ignored when `existingSecret.name` is set. |
| kan.storage.secretAccessKey | string | `""` | S3 secret access key (`S3_SECRET_ACCESS_KEY`). Ignored when `existingSecret.name` is set. |
| kan.storage.existingSecret.name | string | `""` | Use an existing Secret for the S3 credentials. |
| kan.storage.existingSecret.accessKeyIdKey | string | `"S3_ACCESS_KEY_ID"` | Key in the existing Secret holding the access key ID. |
| kan.storage.existingSecret.secretAccessKeyKey | string | `"S3_SECRET_ACCESS_KEY"` | Key in the existing Secret holding the secret access key. |

### Trello

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| kan.trello.apiKey | string | `""` | Trello API key (`TRELLO_APP_API_KEY`). Enables importing boards from Trello. Ignored when `existingSecret.name` is set. |
| kan.trello.existingSecret.name | string | `""` | Use an existing Secret for the Trello API key. |
| kan.trello.existingSecret.key | string | `"TRELLO_APP_API_KEY"` | Key in the existing Secret holding the API key. |

----------------------------------------------
Autogenerated from chart metadata using [helm-docs v1.16.1](https://github.com/norwoodj/helm-docs/releases/v1.16.1)
