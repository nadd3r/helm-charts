# External Services

<img src="https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/png/kubernetes.png" align="right" width="92" alt="Kubernetes logo">

![Version: 0.7.0](https://img.shields.io/badge/Version-0.7.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: v0.0.7](https://img.shields.io/badge/AppVersion-v0.0.7-informational?style=flat-square)

Operator and CRD for ExternalService resources - expose servers that live outside the cluster through a Service, LoadBalancer, Ingress or HTTPRoute, with per-backend health checks that mark failing backends unready.

**Homepage:** <https://github.com/nadd3r/external-services-operator>

The operator source code lives in the [external-services-operator](https://github.com/CHANGEME/external-services-operator)
repository. This chart installs the operator, the `ExternalService` CRD, RBAC and optional Prometheus monitoring.

> [!NOTE]
> Report any issues with the chart [here](https://github.com/nadd3r/helm-charts/issues/new?assignees=nadd3r&labels=bug&template=bug_report.yaml&name=external-services&version=0.7.0).

## Prerequisites

- Helm 3.8+ (OCI registry support)
- Kubernetes `>=1.29.0-0`
- The Gateway API CRDs, if any ExternalService creates an HTTPRoute
- The Prometheus Operator CRDs (`monitoring.coreos.com`), if `metrics.serviceMonitor.enabled` or
  `metrics.prometheusRule.enabled` is true

## Installing the Chart

Charts are published as OCI artifacts to the GitHub Container Registry.
To install the chart with the release name `external-services`:

```console
helm install external-services oci://ghcr.io/nadd3r/helm-charts/external-services --version 0.7.0
```

### Verifying the Chart

Every release is signed with [Cosign](https://docs.sigstore.dev/cosign/) keyless signing.
To verify the signature before installing:

```console
cosign verify ghcr.io/nadd3r/helm-charts/external-services:0.7.0 \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity https://github.com/nadd3r/helm-charts/.github/workflows/release-charts.yaml@refs/heads/main
```

## Upgrading the Chart

```console
helm upgrade external-services oci://ghcr.io/nadd3r/helm-charts/external-services --version 0.7.0 -f values.yaml
```

While the chart is below `1.0.0`, a minor version bump (`0.x.0`) may rename or move values. Read the notes below
before upgrading across one.

The ExternalService CRD is part of the chart's templates (`crds.install`), so `helm upgrade` also upgrades it.

### To 0.7.0

- `watchNamespaces`, `leaderElection.enabled`, `logLevel`, `dnsRefreshInterval` and `resyncInterval` moved under
  `operator`, e.g. `operator.watchNamespaces`.
- `imagePullSecrets` and `healthCheckPods.imagePullSecrets` are now lists of objects (`- name: regcred`) instead of
  lists of names.
- The liveness and readiness probes are now configurable with `livenessProbe` and `readinessProbe`.
- The pod now has the full set of chart labels, and the `app.kubernetes.io/part-of` label was removed.
- New values: `commonLabels`, `commonAnnotations`, `extraObjects`, `strategy`, `deploymentAnnotations`,
  `serviceAccount.automount`, `dnsPolicy`, `dnsConfig`, `initContainers`, `extraVolumes`, `startupProbe`, `extraEnv`,
  `extraEnvFrom`, `extraVolumeMounts`, `topologySpreadConstraints` and `annotations` for the ServiceMonitor and
  PrometheusRule.

## Uninstalling the Chart

```console
helm uninstall external-services
```

This removes all the Kubernetes resources associated with the chart and deletes the release.

With `crds.keep` enabled (the default), the CRD and every ExternalService are kept. Delete the CRD to remove them:

```console
kubectl delete crd externalservices.externalservices.io
```

## Configuration

Every parameter is listed in the [Values](#values) section below. The [values.yaml](./values.yaml) file contains
the same documentation along with commented-out examples.

Specify each parameter using the `--set key=value[,key=value]` argument, or provide a YAML file with `-f`:

```console
helm install external-services oci://ghcr.io/nadd3r/helm-charts/external-services -f values.yaml
```

Values marked as _templated_ are rendered with Helm's `tpl` function, so they can reference other values or
release information such as `{{ .Release.Namespace }}`.

Every chart supports these common values:

| Value | Description |
| ----- | ----------- |
| `nameOverride` / `fullnameOverride` | Override the generated resource names. |
| `commonLabels` / `commonAnnotations` | Labels and annotations added to every resource. |
| `extraObjects` | Extra Kubernetes manifests deployed with the release. |

### Creating an ExternalService

Each backend is a server outside the cluster. The operator creates a Service and EndpointSlices for the backends and
runs a health-check CronJob per backend, marking failing backends unready.

```yaml
apiVersion: externalservices.io/v1alpha1
kind: ExternalService
metadata:
  name: legacy-api
spec:
  backends:
    - name: primary
      address: 10.0.0.10
    - name: secondary
      address: api.example.internal
  ports:
    - name: https
      port: 443
  healthCheck:
    type: TCP
  service:
    type: LoadBalancer
```

```console
kubectl get extsvc -A
kubectl describe extsvc legacy-api
```

### Watched Namespaces

By default the operator watches every namespace with a ClusterRoleBinding. Set `operator.watchNamespaces` to only
watch specific namespaces; the operator then gets a RoleBinding in each of them instead. The namespaces must already
exist.

### Health Check Pods

Health checks run as pods in each ExternalService's namespace, using the operator image unless
`healthCheckPods.image.repository` is set. `healthCheckPods.imagePullSecrets` and `healthCheckPods.defaultCABundle`
must exist in every namespace that has ExternalService resources.

### Metrics and Alerts

The operator serves metrics on `metrics.port`. `metrics.serviceMonitor.enabled` creates a ServiceMonitor (and the
metrics Service) and `metrics.prometheusRule.enabled` creates alerts for unhealthy, pending and stale backends,
unavailable services, reconcile errors and the operator being down. Each alert can be tuned or disabled under
`metrics.prometheusRule.alerts`.

## Limitations

- More than one replica requires `operator.leaderElection.enabled`.
- `crds.install` manages the CRD as a regular template. Disable it if the CRD is installed by other means.

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| David Nader | <noreply@sud0.net> | <https://github.com/nadd3r> |

## Source Code

* <https://github.com/nadd3r/external-services-operator>
* <https://github.com/nadd3r/helm-charts/tree/main/charts/external-services>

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
| replicaCount | int | `1` | Number of operator replicas. More than one requires `operator.leaderElection.enabled`. |
| strategy | object | `{}` | Deployment update strategy. |
| deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| image.repository | string | `"ghcr.io/nadd3r/external-services-operator"` | Operator image repository. The same image runs the health-check probes. |
| image.tag | string | `""` | Image tag. Defaults to the chart `appVersion`. |
| image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |
| imagePullSecrets | list | `[]` | Secrets for pulling images from a private registry, e.g. `[{name: regcred}]`. |

### Service Account

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| serviceAccount.create | bool | `true` | Create a ServiceAccount. |
| serviceAccount.automount | bool | `true` | Automatically mount the ServiceAccount's API credentials. The operator needs them to talk to the API server. |
| serviceAccount.annotations | object | `{}` | Annotations added to the ServiceAccount (templated). |
| serviceAccount.name | string | `""` | ServiceAccount name. Generated from the fullname template when empty and `create` is true. |

### RBAC

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| rbac.create | bool | `true` | Create the ClusterRole and bindings the operator needs. |

### Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| podLabels | object | `{}` | Labels added to the pod (templated). |
| podSecurityContext | object | `{"runAsGroup":65532,"runAsNonRoot":true,"runAsUser":65532,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security context. The image's nonroot user is 65532 (distroless). |
| priorityClassName | string | `""` | Priority class for the pod. |
| dnsPolicy | string | `""` | Pod DNS policy (templated). |
| dnsConfig | object | `{}` | Pod DNS config (templated). |
| initContainers | list | `[]` | Extra init containers (templated). |
| extraVolumes | list | `[]` | Extra volumes added to the pod (templated). |

### Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | Container security context. |
| resources | object | `{"limits":{"cpu":"500m","memory":"256Mi"},"requests":{"cpu":"50m","memory":"64Mi"}}` | Container resource requests and limits. |
| livenessProbe | object | `{"httpGet":{"path":"/healthz","port":"health"},"initialDelaySeconds":15,"periodSeconds":20}` | Container liveness probe. |
| readinessProbe | object | `{"httpGet":{"path":"/readyz","port":"health"},"initialDelaySeconds":5,"periodSeconds":10}` | Container readiness probe. |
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
| metrics.enabled | bool | `true` | Serve Prometheus metrics (operator and `externalservices_*` backend health metrics). |
| metrics.port | int | `8080` | Port the metrics server listens on. |
| metrics.service.enabled | bool | `false` | Create a Service for the metrics port. Always created when `metrics.serviceMonitor.enabled` is true. |
| metrics.service.type | string | `"ClusterIP"` | Metrics Service type. |
| metrics.service.annotations | object | `{}` | Annotations added to the metrics Service (templated). |
| metrics.serviceMonitor.enabled | bool | `false` | Create a Prometheus Operator ServiceMonitor. Requires the `monitoring.coreos.com` CRDs. |
| metrics.serviceMonitor.namespace | string | `""` | Namespace for the ServiceMonitor. Defaults to the release namespace. |
| metrics.serviceMonitor.labels | object | `{}` | Extra labels, e.g. to match your Prometheus `serviceMonitorSelector`. |
| metrics.serviceMonitor.annotations | object | `{}` | Annotations added to the ServiceMonitor (templated). |
| metrics.serviceMonitor.interval | string | `"30s"` | Scrape interval. |
| metrics.serviceMonitor.scrapeTimeout | string | `"10s"` | Scrape timeout. |
| metrics.serviceMonitor.relabelings | list | `[]` | Relabelings applied before scraping. |
| metrics.serviceMonitor.metricRelabelings | list | `[]` | Relabelings applied to scraped samples. |
| metrics.prometheusRule.enabled | bool | `false` | Create a Prometheus Operator PrometheusRule with alerts on backend health. |
| metrics.prometheusRule.namespace | string | `""` | Namespace for the PrometheusRule. Defaults to the release namespace. |
| metrics.prometheusRule.labels | object | `{}` | Extra labels, e.g. to match your Prometheus `ruleSelector`. |
| metrics.prometheusRule.annotations | object | `{}` | Annotations added to the PrometheusRule (templated). |
| metrics.prometheusRule.additionalAlertLabels | object | `{}` | Labels added to every alert, e.g. `team: platform`. |
| metrics.prometheusRule.alerts.backendUnhealthy.enabled | bool | `true` | Alert when a backend failed `failureThreshold` checks in a row and is out of rotation. |
| metrics.prometheusRule.alerts.backendUnhealthy.for | string | `"5m"` | How long the condition must hold before the alert fires. |
| metrics.prometheusRule.alerts.backendUnhealthy.severity | string | `"warning"` | Alert severity. |
| metrics.prometheusRule.alerts.serviceUnavailable.enabled | bool | `true` | Alert when no backend of an ExternalService can receive traffic. |
| metrics.prometheusRule.alerts.serviceUnavailable.for | string | `"2m"` | How long the condition must hold before the alert fires. |
| metrics.prometheusRule.alerts.serviceUnavailable.severity | string | `"critical"` | Alert severity. |
| metrics.prometheusRule.alerts.backendPending.enabled | bool | `true` | Alert when a backend hasn't passed its first check (e.g. never reachable, or probe pods can't start). |
| metrics.prometheusRule.alerts.backendPending.for | string | `"15m"` | How long the condition must hold before the alert fires. |
| metrics.prometheusRule.alerts.backendPending.severity | string | `"warning"` | Alert severity. |
| metrics.prometheusRule.alerts.healthChecksStale.enabled | bool | `true` | Alert when no health-check result arrived for `staleAfterSeconds`. |
| metrics.prometheusRule.alerts.healthChecksStale.for | string | `"5m"` | How long the condition must hold before the alert fires. |
| metrics.prometheusRule.alerts.healthChecksStale.staleAfterSeconds | int | `900` | Seconds without a result before a backend counts as stale. Raise it if any ExternalService uses a schedule slower than every few minutes. |
| metrics.prometheusRule.alerts.healthChecksStale.severity | string | `"warning"` | Alert severity. |
| metrics.prometheusRule.alerts.reconcileError.enabled | bool | `true` | Alert when the operator couldn't create or update an ExternalService's resources. |
| metrics.prometheusRule.alerts.reconcileError.for | string | `"10m"` | How long the condition must hold before the alert fires. |
| metrics.prometheusRule.alerts.reconcileError.severity | string | `"warning"` | Alert severity. |
| metrics.prometheusRule.alerts.operatorDown.enabled | bool | `true` | Alert when Prometheus can't scrape the operator, so the other alerts can't fire. |
| metrics.prometheusRule.alerts.operatorDown.for | string | `"10m"` | How long the condition must hold before the alert fires. |
| metrics.prometheusRule.alerts.operatorDown.severity | string | `"critical"` | Alert severity. |
| metrics.prometheusRule.additionalRules | list | `[]` | Extra Prometheus rules appended to the group, as a list of rules. Not templated. |

### CRDs

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| crds.install | bool | `true` | Install and upgrade the ExternalService CRD with the chart. |
| crds.keep | bool | `true` | Keep the CRD (and therefore every ExternalService) on `helm uninstall`. |

### Operator

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| operator.watchNamespaces | list | `[]` | Namespaces to watch for ExternalService resources. Empty watches every namespace with cluster-wide RBAC. When set, the operator only watches these namespaces and gets a RoleBinding in each one instead; the namespaces must already exist. |
| operator.leaderElection.enabled | bool | `true` | Enable leader election. Required when `replicaCount` is greater than 1; harmless with one replica. |
| operator.logLevel | string | `"info"` | Log level: `debug`, `info` or `error`. |
| operator.dnsRefreshInterval | string | `"60s"` | Default re-resolution interval for backends given as hostnames. Overridable per resource with `spec.dnsRefreshInterval`. |
| operator.resyncInterval | string | `"5m"` | Every ExternalService is reconciled at least this often. |

### Health Checks

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| healthCheckPods.image.repository | string | `""` | Health-check image repository. Defaults to the operator image. A custom image must provide the operator binary's `probe` subcommand. |
| healthCheckPods.image.tag | string | `""` | Health-check image tag. Defaults to the chart `appVersion`. |
| healthCheckPods.image.pullPolicy | string | `""` | Health-check image pull policy. Defaults to `image.pullPolicy`. |
| healthCheckPods.imagePullSecrets | list | `[]` | Secrets for pulling the health-check image, e.g. `[{name: regcred}]`. They must exist in every namespace that has ExternalService resources. |
| healthCheckPods.resources | object | `{"limits":{"cpu":"100m","memory":"64Mi"},"requests":{"cpu":"10m","memory":"16Mi"}}` | Health-check container resource requests and limits. |
| healthCheckPods.nodeSelector | object | `{}` | Node labels for health-check pod assignment. |
| healthCheckPods.tolerations | list | `[]` | Tolerations for health-check pod assignment. |
| healthCheckPods.affinity | object | `{}` | Affinity rules for health-check pod assignment. |
| healthCheckPods.priorityClassName | string | `""` | Priority class for health-check pods. |
| healthCheckPods.podLabels | object | `{}` | Labels added to health-check pods. |
| healthCheckPods.podAnnotations | object | `{}` | Annotations added to health-check pods. |
| healthCheckPods.serviceAccountName | string | `""` | ServiceAccount in the ExternalService namespace. Empty uses `default`. Its token is never mounted. |
| healthCheckPods.startingDeadlineSeconds | int | `60` | Seconds a missed schedule may still start late. |
| healthCheckPods.successfulJobsHistoryLimit | int | `1` | Successful health-check Jobs (and their pods) kept per backend. Minimum 1. Health is tracked in the ExternalService status, so this doesn't affect the thresholds. Overridable per resource under `spec.healthCheck`. |
| healthCheckPods.failedJobsHistoryLimit | int | `2` | Failed health-check Jobs kept per backend. Minimum 1. They are also deleted as soon as a backend passes `successThreshold` checks in a row again. Overridable per resource under `spec.healthCheck`. |
| healthCheckPods.defaultCABundle.configMapName | string | `""` | ConfigMap holding the CA bundle. Set this or `secretName`, not both. |
| healthCheckPods.defaultCABundle.secretName | string | `""` | Secret holding the CA bundle. Set this or `configMapName`, not both. |
| healthCheckPods.defaultCABundle.key | string | `"ca.crt"` | Key holding the PEM bundle. |

----------------------------------------------
Autogenerated from chart metadata using [helm-docs v1.15.1](https://github.com/norwoodj/helm-docs/releases/v1.15.1)
