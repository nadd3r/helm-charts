# Cloudflare Tunnel

<img src="https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/png/cloudflared.png" align="right" width="92" alt="cloudflared logo">

![Version: 0.2.0](https://img.shields.io/badge/Version-0.2.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 2026.12.0](https://img.shields.io/badge/AppVersion-2026.12.0-informational?style=flat-square)

Provides a secure way to connect your resources to Cloudflare.

**Homepage:** <https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/>

> [!NOTE]
> This chart is not maintained by the upstream project. Report any issues with the chart
> [here](https://github.com/nadd3r/helm-charts/issues/new?assignees=nadd3r&labels=bug&template=bug_report.yaml&name=cloudflare-tunnel&version=0.2.0).

## Prerequisites

- Helm 3.8+ (OCI registry support)
- A Cloudflare Tunnel: a tunnel token for `token` mode, or a tunnel ID and credentials file for `local` mode

## Installing the Chart

Charts are published as OCI artifacts to the GitHub Container Registry.
To install the chart with the release name `cloudflare-tunnel`:

```console
helm install cloudflare-tunnel oci://ghcr.io/nadd3r/helm-charts/cloudflare-tunnel --version 0.2.0 \
  --set cloudflared.token.value=<tunnel-token>
```

### Verifying the Chart

Every release is signed with [Cosign](https://docs.sigstore.dev/cosign/) keyless signing.
To verify the signature before installing:

```console
cosign verify ghcr.io/nadd3r/helm-charts/cloudflare-tunnel:0.2.0 \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity https://github.com/nadd3r/helm-charts/.github/workflows/release-charts.yaml@refs/heads/main
```

## Upgrading the Chart

```console
helm upgrade cloudflare-tunnel oci://ghcr.io/nadd3r/helm-charts/cloudflare-tunnel --version 0.2.0 -f values.yaml
```

While the chart is below `1.0.0`, a minor version bump (`0.x.0`) may rename or move values. Read the notes below
before upgrading across one.

### To 0.2.0

- `additionalVolumes` and `additionalVolumeMounts` were renamed to `extraVolumes` and `extraVolumeMounts`.
- `metrics.serviceMonitor.enabled` now creates the metrics Service itself instead of requiring
  `metrics.service.enabled`. The metrics Service has the `app.kubernetes.io/component: metrics` label and the
  ServiceMonitor selects on it.
- New values: `commonLabels`, `commonAnnotations`, `priorityClassName`, `startupProbe`, `extraEnvFrom` and
  `metrics.serviceMonitor.namespace`, `relabelings` and `metricRelabelings`.

## Uninstalling the Chart

```console
helm uninstall cloudflare-tunnel
```

This removes all the Kubernetes resources associated with the chart and deletes the release.

## Configuration

Every parameter is listed in the [Values](#values) section below. The [values.yaml](./values.yaml) file contains
the same documentation along with commented-out examples.

Specify each parameter using the `--set key=value[,key=value]` argument, or provide a YAML file with `-f`:

```console
helm install cloudflare-tunnel oci://ghcr.io/nadd3r/helm-charts/cloudflare-tunnel -f values.yaml
```

Values marked as _templated_ are rendered with Helm's `tpl` function, so they can reference other values or
release information such as `{{ .Release.Namespace }}`.

Every chart supports these common values:

| Value | Description |
| ----- | ----------- |
| `nameOverride` / `fullnameOverride` | Override the generated resource names. |
| `commonLabels` / `commonAnnotations` | Labels and annotations added to every resource. |
| `extraObjects` | Extra Kubernetes manifests deployed with the release. |

### Tunnel Modes

The tunnel mode is selected with `cloudflared.mode`.

#### `token` (default)

For tunnels managed remotely from the Cloudflare dashboard. Only the tunnel token is required.

```yaml
cloudflared:
  mode: token
  token:
    existingSecret:
      name: cloudflare-tunnel-secret
      key: TUNNEL_TOKEN
```

#### `local`

For tunnels managed locally with `cloudflared tunnel create`. Requires the tunnel ID, the contents of the
credentials JSON file and ingress rules.

```yaml
cloudflared:
  mode: local
  tunnelId: 6ff42ae2-765d-4adf-8112-31c55c1551ef
  credentials:
    existingSecret:
      name: cloudflare-tunnel-credentials
      key: credentials.json
  config:
    ingress:
      - hostname: app.example.com
        service: http://app.{{ .Release.Namespace }}.svc.cluster.local:80
      - service: http_status:404
```

Ingress rules can also be supplied with `cloudflared.config.existingConfigMap`.

### Metrics and Probes

The metrics server always runs in the pod because it also serves the `/ready` endpoint, which can be used for
liveness and readiness probes:

```yaml
livenessProbe:
  httpGet:
    path: /ready
    port: metrics
readinessProbe:
  httpGet:
    path: /ready
    port: metrics
```

`metrics.service.enabled` creates a Service for it and `metrics.serviceMonitor.enabled` creates a Prometheus
Operator ServiceMonitor. Enabling the ServiceMonitor also creates the Service.

## Limitations

- The last ingress rule must be a catch-all (e.g. `service: http_status:404`), otherwise cloudflared will fail to start.
- `cloudflared.postQuantum` is not supported when `cloudflared.protocol` is `http2`.

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| David Nader | <noreply@sud0.net> | <https://github.com/nadd3r> |

## Source Code

* <https://github.com/cloudflare/cloudflared>
* <https://hub.docker.com/r/cloudflare/cloudflared>
* <https://github.com/nadd3r/helm-charts/tree/main/charts/cloudflare-tunnel>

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
| replicaCount | int | `2` | Number of replicas. |
| strategy | object | `{"rollingUpdate":{"maxSurge":1,"maxUnavailable":1},"type":"RollingUpdate"}` | Deployment update strategy. cloudflared is stateless, so replicas can be rolled one at a time. |
| deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| image.repository | string | `"docker.io/cloudflare/cloudflared"` | Image repository. |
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
| initContainers | list | `[]` | Extra init containers (templated). |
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

### Metrics

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| metrics.port | int | `2000` | Port the metrics server listens on. |
| metrics.service.enabled | bool | `false` | Create a Service for the metrics port. Always created when `metrics.serviceMonitor.enabled` is true. |
| metrics.service.type | string | `"ClusterIP"` | Metrics Service type. |
| metrics.service.annotations | object | `{}` | Annotations added to the metrics Service (templated). |
| metrics.serviceMonitor.enabled | bool | `false` | Create a Prometheus Operator ServiceMonitor. |
| metrics.serviceMonitor.namespace | string | `""` | Namespace for the ServiceMonitor. Defaults to the release namespace. |
| metrics.serviceMonitor.labels | object | `{}` | Extra labels, e.g. to match your Prometheus `serviceMonitorSelector`. |
| metrics.serviceMonitor.annotations | object | `{}` | Annotations added to the ServiceMonitor (templated). |
| metrics.serviceMonitor.interval | string | `"30s"` | Scrape interval. |
| metrics.serviceMonitor.scrapeTimeout | string | `"10s"` | Scrape timeout. |
| metrics.serviceMonitor.relabelings | list | `[]` | Relabelings applied before scraping. |
| metrics.serviceMonitor.metricRelabelings | list | `[]` | Relabelings applied to scraped samples. |

### Cloudflared

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| cloudflared.mode | string | `"token"` | Tunnel mode. `token` for a remotely-managed tunnel (configured in the Cloudflare dashboard) or `local` for a locally-managed tunnel (credentials file and ingress rules). |
| cloudflared.token.value | string | `""` | Tunnel token. Required when `mode` is `token`. |
| cloudflared.token.existingSecret.name | string | `""` | Use an existing Secret for the tunnel token instead of `token.value`. |
| cloudflared.token.existingSecret.key | string | `"TUNNEL_TOKEN"` | Key in the existing Secret holding the tunnel token. |
| cloudflared.tunnelId | string | `""` | Tunnel ID (UUID). Required when `mode` is `local`. |
| cloudflared.credentials.value | string | `""` | Contents of the tunnel credentials JSON file, as a string or a YAML object. Required when `mode` is `local`. |
| cloudflared.credentials.existingSecret.name | string | `""` | Use an existing Secret for the credentials instead of `credentials.value`. |
| cloudflared.credentials.existingSecret.key | string | `"credentials.json"` | Key in the existing Secret holding the credentials JSON. |
| cloudflared.config.existingConfigMap.name | string | `""` | Use an existing ConfigMap for config.yaml. When set, `ingress` and `originRequest` are ignored. |
| cloudflared.config.existingConfigMap.key | string | `"config.yaml"` | Key in the existing ConfigMap holding config.yaml. |
| cloudflared.config.ingress | list | `[]` | Ingress rules (templated). The last rule must be a catch-all. |
| cloudflared.config.originRequest | object | `{}` | Default origin request settings applied to all ingress rules (templated). |
| cloudflared.protocol | string | `"auto"` | Transport protocol: `auto`, `quic` or `http2`. |
| cloudflared.postQuantum | bool | `false` | Enable post-quantum encryption. Not supported with `http2`. |
| cloudflared.logLevel | string | `"info"` | Log level: `debug`, `info`, `warn`, `error` or `fatal`. |

----------------------------------------------
Autogenerated from chart metadata using [helm-docs v1.15.1](https://github.com/norwoodj/helm-docs/releases/v1.15.1)
