# Cloudflare Tunnel

<img src="https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/png/cloudflared.png" align="right" width="92" alt="cloudflared logo">

![Version: 0.0.1](https://img.shields.io/badge/Version-0.0.1-informational?style=flat-square)
![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square)
![AppVersion: 2026.12.0](https://img.shields.io/badge/AppVersion-2026.12.0-informational?style=flat-square)

Provides a secure way to connect your resources to Cloudflare.

**Homepage:** <https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/>

**This chart is not maintained by the upstream project and any issues with the chart should be raised
[here](https://github.com/nadd3r/helm-charts/issues/new?assignees=nadd3r&labels=bug&template=bug_report.yaml&name=cloudflare-tunnel&version=0.0.1)**

## Maintainers

| Name | Email | Url |
| ---- | ------ | --- |
| David Nader | <noreply@sud0.net> | <https://github.com/nadd3r> |

## Source Code

* <https://github.com/cloudflare/cloudflared>
* <https://hub.docker.com/r/cloudflare/cloudflared>
* <https://github.com/nadd3r/helm-charts>

## Installing the Chart

To install the chart with the release name `cloudflare-tunnel`

### OCI

```console
helm install cloudflare-tunnel oci://ghcr.io/nadd3r/helm-charts/cloudflare-tunnel \
  --set cloudflared.token.value=<tunnel-token>
```

### Uninstalling the Chart

To uninstall the `cloudflare-tunnel` deployment

```console
helm uninstall cloudflare-tunnel
```

The command removes all the Kubernetes components associated with the chart and deletes the release.

## Configuration

Read through the [values.yaml](./values.yaml) file. It has several commented out suggested values.

Specify each parameter using the `--set key=value[,key=value]` argument to `helm install`.

```console
helm install cloudflare-tunnel \
  --set cloudflared.token.existingSecret.name=cloudflare-tunnel-secret \
    oci://ghcr.io/nadd3r/helm-charts/cloudflare-tunnel
```

Alternatively, a YAML file that specifies the values for the above parameters can be provided while installing the chart.

```console
helm install cloudflare-tunnel oci://ghcr.io/nadd3r/helm-charts/cloudflare-tunnel -f values.yaml
```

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

For tunnels managed locally with `cloudflared tunnel create`. Requires the tunnel ID, the contents of the credentials JSON file and ingress rules.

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

### Metrics

The metrics server always runs in the pod because it also serves the `/ready` endpoint used by the liveness and readiness probes.
`metrics.service.enabled` creates a Service for it and `metrics.serviceMonitor.enabled` creates a Prometheus Operator ServiceMonitor.

## Limitations

- The last ingress rule must be a catch-all (e.g. `service: http_status:404`), otherwise cloudflared will fail to start.
- `cloudflared.postQuantum` is not supported when `cloudflared.protocol` is `http2`.
- `metrics.serviceMonitor.enabled` requires `metrics.service.enabled`.

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| additionalVolumeMounts | list | `[]` |  |
| additionalVolumes | list | `[]` |  |
| affinity | object | `{}` |  |
| cloudflared.config.existingConfigMap.key | string | `"config.yaml"` | Key in the existing ConfigMap holding config.yaml. |
| cloudflared.config.existingConfigMap.name | string | `""` | Use an existing ConfigMap for config.yaml. When set, `ingress` and `originRequest` are ignored. |
| cloudflared.config.ingress | list | `[]` | Ingress rules (templated). The last rule must be a catch-all. |
| cloudflared.config.originRequest | object | `{}` | Default origin request settings applied to all ingress rules. |
| cloudflared.credentials.existingSecret.key | string | `"credentials.json"` | Key in the existing Secret holding the credentials JSON. |
| cloudflared.credentials.existingSecret.name | string | `""` | Use an existing Secret for the credentials instead of `credentials.value`. |
| cloudflared.credentials.value | string | `""` | Contents of the tunnel credentials JSON file. Required when `mode` is `local`. |
| cloudflared.logLevel | string | `"info"` | Log level: `debug`, `info`, `warn`, `error` or `fatal`. |
| cloudflared.mode | string | `"token"` | Tunnel mode. `token` for a remotely-managed tunnel (configured in the Cloudflare dashboard) or `local` for a locally-managed tunnel (credentials file and ingress rules). |
| cloudflared.postQuantum | bool | `false` | Enable post-quantum encryption. Not supported with `http2`. |
| cloudflared.protocol | string | `"auto"` | Transport protocol: `auto`, `quic` or `http2`. |
| cloudflared.token.existingSecret.key | string | `"TUNNEL_TOKEN"` | Key in the existing Secret holding the tunnel token. |
| cloudflared.token.existingSecret.name | string | `""` | Use an existing Secret for the tunnel token instead of `token.value`. |
| cloudflared.token.value | string | `""` | Tunnel token. Required when `mode` is `token`. |
| cloudflared.tunnelId | string | `""` | Tunnel ID (UUID). Required when `mode` is `local`. |
| deploymentAnnotations | object | `{}` | Annotations to add to the Deployment. |
| dnsConfig | object | `{}` |  |
| dnsPolicy | string | `""` |  |
| extraEnv | list | `[]` | Extra environment variables. |
| extraObjects | list | `[]` | Extra Kubernetes manifests to deploy alongside the chart (templated). |
| fullnameOverride | string | `""` |  |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"docker.io/cloudflare/cloudflared"` |  |
| image.tag | string | `""` |  |
| imagePullSecrets | list | `[]` |  |
| initContainers | list | `[]` | Extra initContainers added to the pod. |
| livenessProbe | object | `{}` |  |
| metrics.port | int | `2000` | Port the metrics server listens on. |
| metrics.service.annotations | object | `{}` |  |
| metrics.service.enabled | bool | `false` | Create a Service for the metrics server. |
| metrics.service.type | string | `"ClusterIP"` |  |
| metrics.serviceMonitor.annotations | object | `{}` |  |
| metrics.serviceMonitor.enabled | bool | `false` | Create a Prometheus Operator ServiceMonitor. Requires `metrics.service.enabled`. |
| metrics.serviceMonitor.interval | string | `"30s"` |  |
| metrics.serviceMonitor.labels | object | `{}` | Additional labels, e.g. to match your Prometheus `serviceMonitorSelector`. |
| metrics.serviceMonitor.scrapeTimeout | string | `"10s"` |  |
| nameOverride | string | `""` |  |
| nodeSelector | object | `{}` |  |
| podAnnotations | object | `{}` |  |
| podLabels | object | `{}` |  |
| podSecurityContext | object | `{}` |  |
| readinessProbe | object | `{}` |  |
| replicaCount | int | `2` |  |
| resources | object | `{}` |  |
| securityContext | object | `{}` |  |
| serviceAccount.annotations | object | `{}` |  |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `false` |  |
| serviceAccount.name | string | `""` |  |
| strategy | object | `{"rollingUpdate":{"maxSurge":1,"maxUnavailable":1},"type":"RollingUpdate"}` | Deployment update strategy. cloudflared is stateless so replicas can be rolled one at a time. |
| tolerations | list | `[]` |  |
| topologySpreadConstraints | list | `[]` |  |

----------------------------------------------
Autogenerated from chart metadata using [helm-docs v1.14.2](https://github.com/norwoodj/helm-docs/releases/v1.14.2)
