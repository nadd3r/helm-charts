# SearXNG

<img src="https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/png/searxng.png" align="right" width="92" alt="SearXNG logo">

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 2026.12.20-7338ddb46](https://img.shields.io/badge/AppVersion-2026.12.20--7338ddb46-informational?style=flat-square)

A privacy-respecting metasearch engine that aggregates results from many search services.

**Homepage:** <https://docs.searxng.org>

> [!NOTE]
> This chart is not maintained by the upstream project. Report any issues with the chart
> [here](https://github.com/nadd3r/helm-charts/issues/new?assignees=nadd3r&labels=bug&template=bug_report.yaml&name=searxng&version=0.1.0).

## Prerequisites

- Helm 3.8+ (OCI registry support)
- Optional: a Valkey or Redis instance, required by the limiter and public instance mode. The chart does not
  deploy one
- The Gateway API CRDs and a Gateway controller, if `httpRoute.enabled` is true
- The Prometheus Operator CRDs, if `metrics.serviceMonitor.enabled` is true

## Installing the Chart

Charts are published as OCI artifacts to the GitHub Container Registry.
To install the chart with the release name `searxng`:

```console
helm install searxng oci://ghcr.io/nadd3r/helm-charts/searxng --version 0.1.0 \
  --set searxng.secretKey.value=$(openssl rand -hex 32) \
  --set searxng.contactUrl=mailto:admin@example.com
```

### Verifying the Chart

Every release is signed with [Cosign](https://docs.sigstore.dev/cosign/) keyless signing.
To verify the signature before installing:

```console
cosign verify ghcr.io/nadd3r/helm-charts/searxng:0.1.0 \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity https://github.com/nadd3r/helm-charts/.github/workflows/release-charts.yaml@refs/heads/main
```

## Upgrading the Chart

```console
helm upgrade searxng oci://ghcr.io/nadd3r/helm-charts/searxng --version 0.1.0 -f values.yaml
```

While the chart is below `1.0.0`, a minor version bump (`0.x.0`) may rename or move values. Read the notes below
before upgrading across one.

SearXNG publishes a new image for every commit, tagged with the date and commit (e.g. `2026.12.20-7338ddb46`).
Read the [SearXNG changelog](https://github.com/searxng/searxng/commits/master) before overriding `image.tag`.

## Uninstalling the Chart

```console
helm uninstall searxng
```

This removes all the Kubernetes resources associated with the chart and deletes the release.

## Configuration

Every parameter is listed in the [Values](#values) section below. The [values.yaml](./values.yaml) file contains
the same documentation along with commented-out examples.

Specify each parameter using the `--set key=value[,key=value]` argument, or provide a YAML file with `-f`:

```console
helm install searxng oci://ghcr.io/nadd3r/helm-charts/searxng -f values.yaml
```

Values marked as _templated_ are rendered with Helm's `tpl` function, so they can reference other values or
release information such as `{{ .Release.Namespace }}`.

Every chart supports these common values:

| Value | Description |
| ----- | ----------- |
| `nameOverride` / `fullnameOverride` | Override the generated resource names. |
| `commonLabels` / `commonAnnotations` | Labels and annotations added to every resource. |
| `extraObjects` | Extra Kubernetes manifests deployed with the release. |

### How SearXNG Is Configured

SearXNG reads its configuration from three files in `/etc/searxng`. The chart renders all three from the
`searxng` values and mounts them read-only:

| File            | Stored in | Rendered from                                                              |
| --------------- | --------- | -------------------------------------------------------------------------- |
| `settings.yml`  | Secret    | The named `searxng` values and the free-form `searxng.settings`            |
| `limiter.toml`  | ConfigMap | `searxng.limiter.trustedProxies` and the free-form `searxng.limiter.config` |
| `favicons.toml` | ConfigMap | The free-form `searxng.favicons.config`                                    |

`settings.yml` starts with `use_default_settings: true`, so SearXNG merges it over its
[default settings](https://github.com/searxng/searxng/blob/master/searx/settings.yml): only set what you want to
change. The named values (`instanceName`, `contactUrl`, `baseUrl`, `limiter.enabled`, `publicInstance`, `imageProxy`,
`favicons.resolver` and `metrics.enabled`) always take precedence over the same settings in `searxng.settings`.
`settings.yml` is stored in a Secret, so `searxng.settings` can hold engine API keys and proxy credentials.

The secret key and the Valkey URL are passed as the `SEARXNG_SECRET` and `SEARXNG_VALKEY_URL` environment
variables, either from the chart's Secret or from an existing one. Pods restart when any of the files change.

```yaml
searxng:
  instanceName: Search
  contactUrl: mailto:admin@example.com
  baseUrl: https://search.example.com/
  secretKey:
    existingSecret:
      name: searxng-secrets
      key: SEARXNG_SECRET
  settings:
    search:
      safe_search: 1
      autocomplete: duckduckgo
      formats:
        - html
        - json
    ui:
      query_in_title: true
```

### Engines

Engines from `searxng.settings.engines` are merged with the default engines by `name`. To remove engines, or to
keep only some of them, use `use_default_settings.engines`:

```yaml
searxng:
  settings:
    use_default_settings:
      engines:
        remove:
          - wikidata
    engines:
      - name: bing
        disabled: false
      - name: brave
        disabled: true
```

See the [engine settings](https://docs.searxng.org/admin/settings/settings_engines.html) for every option.

### Limiter and Valkey

The [limiter](https://docs.searxng.org/admin/searx.limiter.html) blocks bots and rate limits clients. Enable it
for any instance reachable from the internet. It stores its state in an external Valkey or Redis instance, which
also lets several replicas share the same limits. `searxng.publicInstance` enables the limiter's `link_token`
method and the image proxy, and also requires Valkey.

```yaml
searxng:
  valkey:
    existingSecret:
      name: searxng-valkey
      key: url # e.g. valkey://:password@valkey.database.svc:6379/0
  limiter:
    enabled: true
    trustedProxies:
      - 127.0.0.0/8
      - ::1
      - 10.42.0.0/16 # the pod network of your Ingress controller or Gateway
```

The limiter identifies clients by IP address. Behind an Ingress or a Gateway, SearXNG only reads the client IP
from the `X-Forwarded-For` and `X-Real-IP` headers of requests sent by a trusted proxy. Add the addresses of your
proxy to `searxng.limiter.trustedProxies`, otherwise every client shares the proxy's rate limit. Only add the
addresses of proxies you control: any client in the list can choose the IP address the limiter sees.

Other `limiter.toml` settings go in `searxng.limiter.config`:

```yaml
searxng:
  limiter:
    config:
      botdetection:
        ip_limit:
          link_token: true
        ip_lists:
          pass_ip:
            - 192.168.0.0/16
```

### Favicons

Set `searxng.favicons.resolver` to show site icons next to results. Favicons are cached in an `emptyDir` mounted
at `/var/cache/searxng`, so the cache is rebuilt when a pod is replaced. Limit its size with
`searxng.cache.sizeLimit`, and set the cache settings of `favicons.toml` in `searxng.favicons.config`:

```yaml
searxng:
  favicons:
    resolver: duckduckgo
    config:
      favicons:
        cache:
          LIMIT_TOTAL_BYTES: 104857600 # 100 MB
  cache:
    sizeLimit: 128Mi
```

### Exposing SearXNG

Expose the Service with an Ingress (`ingress.enabled`) or a Gateway API HTTPRoute (`httpRoute.enabled`), and set
`searxng.baseUrl` to the same public URL:

```yaml
httpRoute:
  enabled: true
  parentRefs:
    - name: gateway
      namespace: network
      sectionName: https
  hostnames:
    - search.example.com

searxng:
  baseUrl: https://search.example.com/
```

### Metrics

`metrics.enabled` serves Prometheus metrics on `/metrics`. SearXNG protects them with HTTP basic auth: the
username is ignored and the password is `metrics.password`. When it is empty, the chart generates a password and
reads it back from its Secret on every upgrade, so it does not change. `metrics.serviceMonitor.enabled` creates a
ServiceMonitor that reads the credentials from the same Secret.

```yaml
metrics:
  enabled: true
  serviceMonitor:
    enabled: true
    labels:
      release: prometheus
```

Retrieve the password for other scrapers with:

```console
kubectl get secret <release>-searxng-secrets -o jsonpath='{.data.metrics-password}' | base64 -d
```

The release notes warn when an upgrade changes the password.

### Security Context

By default the pod runs as the image's `searxng` user (UID and GID 977) with a read-only root filesystem and no
capabilities. SearXNG only writes to `/tmp` and `/var/cache/searxng`, which are `emptyDir` volumes. To run the
image as root, as upstream does by default, clear the security contexts:

```yaml
podSecurityContext: {}
securityContext: {}
```

## Limitations

- The chart does not deploy Valkey or Redis.
- The generated metrics password is read back from the cluster with `lookup`, which does not work with
  `helm template` or tools that render with it, such as Argo CD. They generate a new password on every render.
  Set `metrics.password` when using them.
- The entrypoint warns that `/etc/searxng` and `/var/cache/searxng` are not owned by `searxng:searxng`. The volumes
  are owned by root with the `searxng` group from `fsGroup`, which SearXNG can use, so the warning is harmless.
- As a non-root user, the entrypoint cannot run `update-ca-certificates`. To trust a private CA, mount a CA bundle
  with `extraVolumes` and `extraVolumeMounts` and point `SSL_CERT_FILE` at it with `extraEnv`.
- The favicon cache is not persisted.

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| David Nader | <noreply@sud0.net> | <https://github.com/nadd3r> |

## Source Code

* <https://github.com/searxng/searxng>
* <https://github.com/nadd3r/helm-charts/tree/main/charts/searxng>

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
| replicaCount | int | `1` | Number of replicas. SearXNG is stateless, so it can run several replicas. Enable the limiter with a shared Valkey instance so rate limits apply across all of them. |
| strategy | object | `{}` | Deployment update strategy. |
| deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| image.repository | string | `"ghcr.io/searxng/searxng"` | Image repository. |
| image.tag | string | `""` | Image tag. Defaults to the chart `appVersion`. |
| image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |
| imagePullSecrets | list | `[]` | Secrets for pulling images from a private registry, e.g. `[{name: regcred}]`. |

### Service Account

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| serviceAccount.create | bool | `false` | Create a ServiceAccount. |
| serviceAccount.automount | bool | `false` | Automatically mount the ServiceAccount's API credentials. SearXNG does not use the Kubernetes API. |
| serviceAccount.annotations | object | `{}` | Annotations added to the ServiceAccount (templated). |
| serviceAccount.name | string | `""` | ServiceAccount name. Generated from the fullname template when empty and `create` is true. |

### Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| podLabels | object | `{}` | Labels added to the pod (templated). |
| podSecurityContext | object | `{"fsGroup":977,"runAsGroup":977,"runAsNonRoot":true,"runAsUser":977,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security context. The image's `searxng` user and group are UID and GID 977. |
| priorityClassName | string | `""` | Priority class for the pod. |
| dnsPolicy | string | `""` | Pod DNS policy (templated). |
| dnsConfig | object | `{}` | Pod DNS config (templated). |
| initContainers | list | `[]` | Extra init containers (templated). |
| extraVolumes | list | `[]` | Extra volumes added to the pod (templated). |

### Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | Container security context. The root filesystem is read-only: SearXNG writes only to `/tmp` and `/var/cache/searxng`, which are `emptyDir` volumes. |
| resources | object | `{}` | Container resource requests and limits. |
| livenessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/healthz","port":"http"},"initialDelaySeconds":10,"periodSeconds":10}` | Container liveness probe. `/healthz` is never rate limited. |
| readinessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/healthz","port":"http"},"periodSeconds":10}` | Container readiness probe. |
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
| service.port | int | `8080` | Service port. SearXNG listens on port 8080 inside the pod. |
| service.annotations | object | `{}` | Annotations added to the Service (templated). |
| ingress.enabled | bool | `false` | Create an Ingress. |
| ingress.className | string | `""` | IngressClass name. |
| ingress.annotations | object | `{}` | Annotations added to the Ingress (templated). |
| ingress.hosts | list | `[{"host":"searxng.example.com","paths":[{"path":"/","pathType":"ImplementationSpecific"}]}]` | Ingress hosts and paths. |
| ingress.tls | list | `[]` | Ingress TLS configuration. |
| httpRoute.enabled | bool | `false` | Create a Gateway API HTTPRoute. |
| httpRoute.annotations | object | `{}` | Annotations added to the HTTPRoute (templated). |
| httpRoute.parentRefs | list | `[{"name":"gateway","sectionName":"http"}]` | Gateways the HTTPRoute is attached to. |
| httpRoute.hostnames | list | `["searxng.example.com"]` | Hostnames matched by the HTTPRoute. |
| httpRoute.rules | list | `[{"matches":[{"path":{"type":"PathPrefix","value":"/"}}]}]` | HTTPRoute rules. Each rule is routed to the chart's Service. |

### Metrics

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| metrics.enabled | bool | `false` | Serve Prometheus metrics on `/metrics`, protected by HTTP basic auth with `metrics.password`. Sets `general.open_metrics` in settings.yml. |
| metrics.password | string | `""` | Password for `/metrics`; any username is accepted. When empty, the chart generates one and keeps it across upgrades. It is stored in the chart's Secret under the `metrics-password` key. |
| metrics.service.enabled | bool | `false` | Create a Service for the metrics endpoint. Always created when `metrics.serviceMonitor.enabled` is true. |
| metrics.service.type | string | `"ClusterIP"` | Metrics Service type. |
| metrics.service.port | int | `8080` | Metrics Service port. |
| metrics.service.annotations | object | `{}` | Annotations added to the metrics Service (templated). |
| metrics.serviceMonitor.enabled | bool | `false` | Create a Prometheus Operator ServiceMonitor. It reads the basic auth credentials from the chart's Secret. |
| metrics.serviceMonitor.namespace | string | `""` | Namespace for the ServiceMonitor. Defaults to the release namespace. |
| metrics.serviceMonitor.labels | object | `{}` | Extra labels, e.g. to match your Prometheus `serviceMonitorSelector`. |
| metrics.serviceMonitor.annotations | object | `{}` | Annotations added to the ServiceMonitor (templated). |
| metrics.serviceMonitor.interval | string | `"30s"` | Scrape interval. |
| metrics.serviceMonitor.scrapeTimeout | string | `"10s"` | Scrape timeout. |
| metrics.serviceMonitor.relabelings | list | `[]` | Relabelings applied before scraping. |
| metrics.serviceMonitor.metricRelabelings | list | `[]` | Relabelings applied to scraped samples. |

### SearXNG

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| searxng.instanceName | string | `"SearXNG"` | Name of the instance, shown in the page title and header (`general.instance_name`). |
| searxng.baseUrl | string | `""` | Public URL of the instance, e.g. `https://searxng.example.com/` (`server.base_url`). Used to build absolute links, such as the OpenSearch description. Empty lets SearXNG use the request URL. |
| searxng.contactUrl | string | `""` | Contact address of the instance's administrator (`general.contact_url`), e.g. `mailto:admin@example.com` or `https://example.com/contact`. The Wikipedia, Wikidata and OpenStreetMap engines are disabled without it, to comply with the Wikimedia and OSM API policies. |
| searxng.secretKey.value | string | `""` | Secret key used to sign cookies and image proxy URLs (`SEARXNG_SECRET`). Required unless `existingSecret.name` is set. Generate one with `openssl rand -hex 32`. |
| searxng.secretKey.existingSecret.name | string | `""` | Use an existing Secret for the secret key instead of `secretKey.value`. |
| searxng.secretKey.existingSecret.key | string | `"SEARXNG_SECRET"` | Key in the existing Secret holding the secret key. |
| searxng.valkey.url | string | `""` | URL of an external Valkey or Redis instance (`SEARXNG_VALKEY_URL`), e.g. `valkey://:password@valkey.database.svc:6379/0`. Required by `limiter.enabled` and `publicInstance`. Supported schemes: `valkey://`, `valkeys://` (TLS), `redis://`, `rediss://` (TLS) and `unix://`. |
| searxng.valkey.existingSecret.name | string | `""` | Use an existing Secret for the Valkey URL instead of `valkey.url`. |
| searxng.valkey.existingSecret.key | string | `"SEARXNG_VALKEY_URL"` | Key in the existing Secret holding the Valkey URL. |
| searxng.limiter.enabled | bool | `false` | Enable the limiter, which blocks bots and rate limits clients (`server.limiter`). Requires Valkey. |
| searxng.limiter.trustedProxies | list | `["127.0.0.0/8","::1"]` | Proxies trusted to set the `X-Forwarded-For` and `X-Real-IP` headers (`botdetection.trusted_proxies` in limiter.toml). Add the addresses of your Ingress controller or Gateway, otherwise every client appears to come from the proxy and shares one rate limit. Replaces the default list, so keep the loopback entries. |
| searxng.limiter.config | object | `{}` | Extra limiter.toml settings, merged over the chart's. `trustedProxies` always sets `botdetection.trusted_proxies`. See https://docs.searxng.org/admin/searx.limiter.html |
| searxng.publicInstance | bool | `false` | Run as a public instance (`server.public_instance`): enables the limiter's `link_token` method and the image proxy. Requires Valkey. |
| searxng.imageProxy | bool | `false` | Proxy result images through SearXNG so the user's browser never contacts the image hosts (`server.image_proxy`). Uses more bandwidth and memory. |
| searxng.favicons.resolver | string | `""` | Favicon resolver used to show site icons next to results (`search.favicon_resolver`): `duckduckgo`, `allesedv`, `google`, `kagi` or `yandex`. Empty disables favicons. |
| searxng.favicons.config | object | `{}` | Extra favicons.toml settings, merged over the chart's. The chart stores the favicon cache in `/var/cache/searxng/faviconcache.db`. See https://docs.searxng.org/admin/searx.favicons.html |
| searxng.cache.sizeLimit | string | `""` | Size limit of the `emptyDir` mounted in `/var/cache/searxng`, which holds the favicon cache. Empty means no limit. The cache is rebuilt when the pod is replaced. |
| searxng.settings | object | `{}` | Extra settings.yml settings, merged over SearXNG's defaults with `use_default_settings: true`. The values above always take precedence over the same settings here. Engines are merged by `name`. Stored in a Secret, so it can hold engine API keys. See https://docs.searxng.org/admin/settings/ |
