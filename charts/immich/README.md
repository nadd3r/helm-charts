# Immich

<img src="https://raw.githubusercontent.com/immich-app/immich/main/design/immich-logo.svg" align="right" width="92" alt="Immich logo">

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: v4.0.1](https://img.shields.io/badge/AppVersion-v4.0.1-informational?style=flat-square)

Immich, a self-hosted photo and video management solution.

**Homepage:** <https://immich.app>

> [!NOTE]
> This chart is not maintained by the upstream project. Report any issues with the chart
> [here](https://github.com/nadd3r/helm-charts/issues/new?assignees=nadd3r&labels=bug&template=bug_report.yaml&name=immich&version=0.1.0).

## Prerequisites

- Helm 3.8+ (OCI registry support)
- Kubernetes `>=1.29.0-0`
- A PostgreSQL database with the [VectorChord](https://github.com/tensorchord/VectorChord) extension (0.4 or
  later), e.g. the `ghcr.io/immich-app/postgres` image or a [CloudNativePG](https://cloudnative-pg.io) cluster with
  the `ghcr.io/tensorchord/cloudnative-vectorchord` image. The chart does not deploy one and does not check it
- Redis or a Redis-compatible server such as Valkey or Dragonfly. The chart does not deploy one
- A PersistentVolume provisioner for the library, or an existing PVC
- The Gateway API CRDs and a Gateway controller, if `httpRoute.enabled` is true

## Installing the Chart

Charts are published as OCI artifacts to the GitHub Container Registry.
To install the chart with the release name `immich`:

```console
helm install immich oci://ghcr.io/nadd3r/helm-charts/immich --version 0.1.0 \
  --set immich.database.host=<postgres-host> \
  --set immich.database.username=<user> \
  --set immich.database.password=<password> \
  --set immich.redis.host=<redis-host>
```

### Verifying the Chart

Every release is signed with [Cosign](https://docs.sigstore.dev/cosign/) keyless signing.
To verify the signature before installing:

```console
cosign verify ghcr.io/nadd3r/helm-charts/immich:0.1.0 \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity https://github.com/nadd3r/helm-charts/.github/workflows/release-charts.yaml@refs/heads/main
```

## Upgrading the Chart

```console
helm upgrade immich oci://ghcr.io/nadd3r/helm-charts/immich --version 0.1.0 -f values.yaml
```

While the chart is below `1.0.0`, a minor version bump (`0.x.0`) may rename or move values. Read the notes below
before upgrading across one.

The server applies the database migrations of the new version when it starts, and its startup probe allows up to
10 minutes for them. Back up the database before upgrading, and read the
[Immich release notes](https://github.com/immich-app/immich/releases) first: Immich releases often change the
database or VectorChord requirements.

## Uninstalling the Chart

```console
helm uninstall immich
```

This removes all the Kubernetes resources associated with the chart and deletes the release.

The library PVC is kept (`persistence.library.keep`), so your photos survive an uninstall; delete it yourself when
you no longer need it. The cache PVCs are deleted. The database and Redis are outside the chart and are not
touched.

## Configuration

Every parameter is listed in the [Values](#values) section below. The [values.yaml](./values.yaml) file contains
the same documentation along with commented-out examples.

Specify each parameter using the `--set key=value[,key=value]` argument, or provide a YAML file with `-f`:

```console
helm install immich oci://ghcr.io/nadd3r/helm-charts/immich -f values.yaml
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

The chart runs Immich as two Deployments:

| Component          | Image                                        | Port | Exposed                                    |
| ------------------ | -------------------------------------------- | ---- | ------------------------------------------ |
| `server`           | `ghcr.io/immich-app/immich-server`           | 2283 | Yes, through `ingress` or `httpRoute`      |
| `machine-learning` | `ghcr.io/immich-app/immich-machine-learning` | 3003 | No, the Service is internal to the cluster |

The server serves the web UI and the API and runs the background jobs. Both containers run as UID and GID 1000 with
a read-only root filesystem, like the upstream rootless Compose file.

The server receives its settings from the `immich` values: settings in a ConfigMap, credentials in a Secret, and
values from existing Secrets as `secretKeyRef` environment variables. Any other
[environment variable](https://docs.immich.app/install/environment-variables) can be set with `server.extraEnv`.

### Database

Immich needs PostgreSQL with VectorChord. Connect with a URL (`immich.database.uri`) or with the separate settings
(`host`, `port`, `name`, `username`, `password`). Every setting can be read from an existing Secret by naming its
key. For example, with a [CloudNativePG](https://cloudnative-pg.io) cluster named `immich-db`:

```yaml
immich:
  database:
    existingSecret:
      name: immich-db-app
      uriKey: uri
```

Or with the separate settings from the same Secret:

```yaml
immich:
  database:
    existingSecret:
      name: immich-db-app
      hostKey: host
      portKey: port
      nameKey: dbname
      usernameKey: username
      passwordKey: password
```

Immich expects a superuser, so that it can create and update the VectorChord extension. To run it as a regular
database owner instead, as CloudNativePG does, load VectorChord and create the extensions when the database is
created:

```yaml
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
metadata:
  name: immich-db
spec:
  instances: 1
  imageName: ghcr.io/tensorchord/cloudnative-vectorchord:18.6-1.1.1
  postgresql:
    shared_preload_libraries:
      - vchord.so
  bootstrap:
    initdb:
      database: immich
      owner: immich
      postInitApplicationSQL:
        - CREATE EXTENSION IF NOT EXISTS vchord CASCADE;
        - CREATE EXTENSION IF NOT EXISTS earthdistance CASCADE;
  storage:
    size: 10Gi
```

Without a superuser, VectorChord upgrades must be applied by hand (`ALTER EXTENSION vchord UPDATE;`), and Postgres
logs harmless `permission denied to vacuum` warnings for the system tables. See
[Immich's guide to standalone Postgres](https://docs.immich.app/administration/postgres-standalone).

### Redis

Connect with the separate settings, optionally reading the password from an existing Secret:

```yaml
immich:
  redis:
    host: valkey.cache.svc
    existingSecret:
      name: valkey-auth
      passwordKey: password
```

Or with a URL. Immich only accepts its own `ioredis://` format (base64-encoded JSON ioredis options), so the chart
converts an inline `redis://` or `rediss://` URL for you:

```yaml
immich:
  redis:
    uri: redis://default:password@valkey.cache.svc:6379/0
```

A URL read from an existing Secret (`existingSecret.uriKey`) is passed to Immich as is, so it must already be in
the `ioredis://` format, e.g. for Redis Sentinel:

```console
echo "ioredis://$(echo -n '{"sentinels":[{"host":"sentinel","port":26379}],"name":"mymaster"}' | base64 -w0)"
```

### Machine Learning

The machine learning server is deployed by default, and the server is pointed at it. Immich tries the URLs in
`machineLearning.externalUrls` first, in order, and the in-cluster server last. For example, to use a GPU machine
outside the cluster and fall back to the CPU pod when it is off:

```yaml
machineLearning:
  externalUrls:
    - http://gpu-desktop.lan:3003
```

Set `machineLearning.enabled: false` to remove the in-cluster server. Without any URL, machine learning is turned
off in Immich: smart search, facial recognition and OCR are not available.

The chart sets the URLs with `IMMICH_CONFIG_MACHINE_LEARNING_URLS`, so they are read-only in the administration UI
and cannot be set in the config file.

Models are downloaded to `/cache` on first use. Enable `machineLearning.persistence` to keep them when the pod is
replaced.

### Hardware Acceleration

`machineLearning.image.variant` selects an image built for a GPU or NPU (`cuda`, `rocm`, `openvino`, `armnn` or
`rknn`). The chart only changes the image: giving the pod access to the device is up to you, and depends on your
cluster. For example, with the NVIDIA GPU Operator:

```yaml
machineLearning:
  image:
    variant: cuda
  runtimeClassName: nvidia
  resources:
    limits:
      nvidia.com/gpu: 1
```

Or for an Intel GPU with OpenVINO, through `/dev/dri` and the group that owns it on the node:

```yaml
machineLearning:
  image:
    variant: openvino
  podSecurityContext:
    runAsNonRoot: true
    runAsUser: 1000
    runAsGroup: 1000
    fsGroup: 1000
    supplementalGroups:
      - 44 # video, or render, depending on the node
  extraVolumes:
    - name: dri
      hostPath:
        path: /dev/dri
  extraVolumeMounts:
    - name: dri
      mountPath: /dev/dri
```

A device plugin such as the Intel or AMD GPU plugin, requested in `resources`, avoids the `hostPath`. See
[Immich's hardware acceleration guide](https://docs.immich.app/features/ml-hardware-acceleration) for each
variant. The `server` values accept the same settings for hardware video transcoding.

### Config File

Settings can be changed in the administration UI and are stored in the database. To manage them as code instead,
and reuse the same settings in every deployment, put them in `immich.config.settings`. The chart writes them as
JSON to a ConfigMap and mounts it as Immich's [config file](https://docs.immich.app/install/config-file):

```yaml
immich:
  config:
    settings:
      ffmpeg:
        crf: 23
        transcode: required
      newVersionCheck:
        enabled: false
      storageTemplate:
        enabled: true
        template: "{{y}}/{{y}}-{{MM}}-{{dd}}/{{filename}}"
```

Only the settings in the file are applied and locked in the UI; every other setting can still be changed there.
An invalid setting stops the server from starting. The pod restarts when `settings` change.

To use a config file you already have, e.g. exported from the UI, read it from an existing ConfigMap or Secret. The
key's extension (`.json`, `.yaml` or `.yml`) says how Immich reads it:

```yaml
immich:
  config:
    existingSecret:
      name: immich-config
      key: immich-config.yaml
```

A Secret suits settings with credentials such as OAuth or SMTP. Alternatively, keep the file in a ConfigMap and set
a single setting from a Secret with an `IMMICH_CONFIG_*` environment variable, which takes precedence over the
file:

```yaml
server:
  extraEnv:
    - name: IMMICH_CONFIG_OAUTH_CLIENT_SECRET
      valueFrom:
        secretKeyRef:
          name: immich-oauth
          key: client-secret
```

### Storage

The library PVC (`persistence.library`) is mounted at `/data` and holds the uploaded originals, thumbnails,
encoded videos, profile pictures and database backups. Use `existingClaim` to bring your own volume. More than one
server replica needs a `ReadWriteMany` volume.

The server cache (`/cache`) and the machine learning model cache use an emptyDir by default; enable
`persistence.cache` and `machineLearning.persistence` to keep them.

To add an [external library](https://docs.immich.app/features/libraries) of photos that Immich reads but does not
manage, mount it into the server and add its path in the UI:

```yaml
server:
  extraVolumes:
    - name: nas-photos
      persistentVolumeClaim:
        claimName: nas-photos
  extraVolumeMounts:
    - name: nas-photos
      mountPath: /mnt/photos
      readOnly: true
```

The containers run as UID 1000, so the files must be readable by that user or by GID 1000.

### Exposing Immich

Expose the server Service with an Ingress (`ingress.enabled`) or a Gateway API HTTPRoute (`httpRoute.enabled`).
Uploads can be several gigabytes: raise the request body size limit and timeouts of your proxy.

```yaml
ingress:
  enabled: true
  className: nginx
  annotations:
    nginx.ingress.kubernetes.io/proxy-body-size: "0"
    nginx.ingress.kubernetes.io/proxy-read-timeout: "600"
    nginx.ingress.kubernetes.io/proxy-send-timeout: "600"
  hosts:
    - host: immich.example.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: immich-tls
      hosts:
        - immich.example.com
```

The first user to sign up becomes the administrator, so create it right after installing.

### Metrics

Enable `metrics.serviceMonitor` to scrape Immich with the Prometheus Operator. It turns on Immich's metrics and
creates a Service and a ServiceMonitor for both metrics ports: 8081 for the API and 8082 for the background jobs.
The machine learning server has no metrics.

```yaml
metrics:
  serviceMonitor:
    enabled: true
    labels:
      release: prometheus
```

## Limitations

- The chart does not deploy PostgreSQL or Redis, and does not check that Postgres has VectorChord.
- A Redis URL from an existing Secret must already be in Immich's `ioredis://` format; only inline `redis://` URLs
  are converted. The password in an inline URL is not URL-decoded.
- The server does not run separate API and microservices workers.

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| David Nader | <noreply@sud0.net> | <https://github.com/nadd3r> |

## Source Code

* <https://github.com/immich-app/immich>
* <https://github.com/nadd3r/helm-charts/tree/main/charts/immich>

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
| podSecurityContext | object | `{"fsGroup":1000,"fsGroupChangePolicy":"OnRootMismatch","runAsGroup":1000,"runAsNonRoot":true,"runAsUser":1000,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security context, used by both Deployments unless `server.podSecurityContext` or `machineLearning.podSecurityContext` is set. The Immich images run as root by default; like the upstream rootless Compose file, the chart runs them as UID and GID 1000. `fsGroupChangePolicy: OnRootMismatch` avoids changing the owner of every file in the library on each start. |

### Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| nodeSelector | object | `{}` | Node labels for pod assignment. Used by both Deployments unless `server.nodeSelector` or `machineLearning.nodeSelector` is set. |
| tolerations | list | `[]` | Tolerations for pod assignment. Used by both Deployments unless `server.tolerations` or `machineLearning.tolerations` is set. |
| affinity | object | `{}` | Affinity rules for pod assignment (templated). Used by both Deployments unless `server.affinity` or `machineLearning.affinity` is set. |
| topologySpreadConstraints | list | `[]` | Topology spread constraints for the pods (templated). Used by both Deployments unless `server.topologySpreadConstraints` or `machineLearning.topologySpreadConstraints` is set. |

### Server Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| server.replicaCount | int | `1` | Number of server replicas. More than one replica needs a `ReadWriteMany` library volume. |
| server.strategy | object | `{"type":"Recreate"}` | Deployment update strategy. `Recreate` releases the `ReadWriteOnce` library volume before the new pod starts. |
| server.deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Server Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| server.image.repository | string | `"ghcr.io/immich-app/immich-server"` | Image repository. |
| server.image.tag | string | `""` | Image tag. Defaults to the chart `appVersion`. |
| server.image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |

### Server Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| server.podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| server.podLabels | object | `{}` | Labels added to the pod (templated). |
| server.podSecurityContext | object | `{}` | Pod security context. Overrides the top-level `podSecurityContext`, e.g. to add `supplementalGroups` for a GPU used for video transcoding. |
| server.priorityClassName | string | `""` | Priority class for the pod. |
| server.runtimeClassName | string | `""` | Runtime class for the pod, e.g. `nvidia` for NVENC transcoding. |
| server.dnsPolicy | string | `""` | Pod DNS policy (templated). |
| server.dnsConfig | object | `{}` | Pod DNS config (templated). |
| server.initContainers | list | `[]` | Init containers (templated). |
| server.extraVolumes | list | `[]` | Extra volumes added to the pod (templated), e.g. external libraries or `/dev/dri` for hardware transcoding. |

### Server Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| server.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | Container security context. |
| server.resources | object | `{}` | Container resource requests and limits. |
| server.livenessProbe | object | `{"failureThreshold":6,"httpGet":{"path":"/api/server/ping","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container liveness probe. |
| server.readinessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/api/server/ping","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container readiness probe. |
| server.startupProbe | object | `{"failureThreshold":60,"httpGet":{"path":"/api/server/ping","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container startup probe. Allows up to 10 minutes for the database migrations to run on startup. |
| server.extraEnv | list | `[]` | Extra environment variables (templated). They take precedence over the variables set by the chart. |
| server.extraEnvFrom | list | `[]` | Extra environment variable sources (templated). |
| server.extraVolumeMounts | list | `[]` | Extra volume mounts added to the container (templated). |

### Server Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| server.nodeSelector | object | `{}` | Node labels for pod assignment. Overrides the top-level `nodeSelector`. |
| server.tolerations | list | `[]` | Tolerations for pod assignment. Overrides the top-level `tolerations`. |
| server.affinity | object | `{}` | Affinity rules for pod assignment (templated). Overrides the top-level `affinity`. |
| server.topologySpreadConstraints | list | `[]` | Topology spread constraints for the pod (templated). Overrides the top-level `topologySpreadConstraints`. |

### Server Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| server.service.type | string | `"ClusterIP"` | Service type. |
| server.service.port | int | `2283` | Service port. The container listens on port 2283. |
| server.service.annotations | object | `{}` | Annotations added to the Service (templated). |

### Machine Learning

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| machineLearning.enabled | bool | `true` | Deploy the machine learning server. |
| machineLearning.externalUrls | list | `[]` | URLs of machine learning servers outside the chart, e.g. `[http://gpu-desktop:3003]`. They are tried before the in-cluster server, which stays as a fallback while `enabled` is true. |

### Machine Learning Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| machineLearning.replicaCount | int | `1` | Number of machine learning replicas. |
| machineLearning.strategy | object | `{"type":"Recreate"}` | Deployment update strategy. `Recreate` releases a `ReadWriteOnce` model cache volume before the new pod starts. |
| machineLearning.deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Machine Learning Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| machineLearning.image.repository | string | `"ghcr.io/immich-app/immich-machine-learning"` | Image repository. |
| machineLearning.image.tag | string | `""` | Image tag. Defaults to the chart `appVersion`. |
| machineLearning.image.variant | string | `""` | Hardware acceleration variant, appended to the tag: `cuda`, `rocm`, `openvino`, `armnn` or `rknn`. Empty uses the CPU image. Each variant needs its device in the pod, see the README. |
| machineLearning.image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |

### Machine Learning Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| machineLearning.podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| machineLearning.podLabels | object | `{}` | Labels added to the pod (templated). |
| machineLearning.podSecurityContext | object | `{}` | Pod security context. Overrides the top-level `podSecurityContext`, e.g. to add `supplementalGroups` for the GPU device group. |
| machineLearning.priorityClassName | string | `""` | Priority class for the pod. |
| machineLearning.runtimeClassName | string | `""` | Runtime class for the pod, e.g. `nvidia` for the `cuda` variant. |
| machineLearning.dnsPolicy | string | `""` | Pod DNS policy (templated). |
| machineLearning.dnsConfig | object | `{}` | Pod DNS config (templated). |
| machineLearning.initContainers | list | `[]` | Init containers (templated). |
| machineLearning.extraVolumes | list | `[]` | Extra volumes added to the pod (templated), e.g. `/dev/dri` for the `openvino` or `rocm` variants. |

### Machine Learning Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| machineLearning.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | Container security context. |
| machineLearning.resources | object | `{}` | Container resource requests and limits. Add the GPU here for hardware acceleration, e.g. `nvidia.com/gpu: 1`. |
| machineLearning.livenessProbe | object | `{"failureThreshold":6,"httpGet":{"path":"/ping","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container liveness probe. |
| machineLearning.readinessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/ping","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container readiness probe. |
| machineLearning.startupProbe | object | `{"failureThreshold":60,"httpGet":{"path":"/ping","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container startup probe. Allows up to 10 minutes for models preloaded with `MACHINE_LEARNING_PRELOAD__*` to download. |
| machineLearning.extraEnv | list | `[]` | Extra environment variables (templated), e.g. `MACHINE_LEARNING_*` tuning or `IMMICH_LOG_LEVEL`. They take precedence over the variables set by the chart. |
| machineLearning.extraEnvFrom | list | `[]` | Extra environment variable sources (templated). |
| machineLearning.extraVolumeMounts | list | `[]` | Extra volume mounts added to the container (templated). |

### Machine Learning Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| machineLearning.nodeSelector | object | `{}` | Node labels for pod assignment. Overrides the top-level `nodeSelector`. |
| machineLearning.tolerations | list | `[]` | Tolerations for pod assignment. Overrides the top-level `tolerations`. |
| machineLearning.affinity | object | `{}` | Affinity rules for pod assignment (templated). Overrides the top-level `affinity`. |
| machineLearning.topologySpreadConstraints | list | `[]` | Topology spread constraints for the pod (templated). Overrides the top-level `topologySpreadConstraints`. |

### Machine Learning Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| machineLearning.service.port | int | `3003` | Service port. The Service is always `ClusterIP`; the container listens on port 3003. |
| machineLearning.service.annotations | object | `{}` | Annotations added to the Service (templated). |

### Machine Learning Persistence

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| machineLearning.persistence.enabled | bool | `false` | Persist the model cache (`/cache`), so models are not downloaded again when the pod is replaced. When disabled, an emptyDir is used. |
| machineLearning.persistence.existingClaim | string | `""` | Use an existing PVC instead of creating one. |
| machineLearning.persistence.storageClass | string | `""` | StorageClass for the PVC. Empty uses the cluster default. |
| machineLearning.persistence.accessMode | string | `"ReadWriteOnce"` | PVC access mode. |
| machineLearning.persistence.size | string | `"10Gi"` | PVC size. |
| machineLearning.persistence.keep | bool | `false` | Keep the PVC when the release is uninstalled (`helm.sh/resource-policy: keep`). |
| machineLearning.persistence.annotations | object | `{}` | Annotations added to the PVC (templated). |

### Networking

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| ingress.enabled | bool | `false` | Create an Ingress for the server Service. |
| ingress.className | string | `""` | IngressClass name. |
| ingress.annotations | object | `{}` | Annotations added to the Ingress (templated). Raise the upload size limit of your ingress controller, e.g. `nginx.ingress.kubernetes.io/proxy-body-size: "0"`, or large videos fail to upload. |
| ingress.hosts | list | `[{"host":"immich.example.com","paths":[{"path":"/","pathType":"Prefix"}]}]` | Ingress hosts and paths. |
| ingress.tls | list | `[]` | Ingress TLS configuration. |
| httpRoute.enabled | bool | `false` | Create a Gateway API HTTPRoute for the server Service. |
| httpRoute.annotations | object | `{}` | Annotations added to the HTTPRoute (templated). |
| httpRoute.parentRefs | list | `[{"name":"gateway","sectionName":"http"}]` | Gateways the HTTPRoute is attached to. |
| httpRoute.hostnames | list | `["immich.example.com"]` | Hostnames matched by the HTTPRoute. |
| httpRoute.rules | list | `[{"matches":[{"path":{"type":"PathPrefix","value":"/"}}]}]` | HTTPRoute rules. Each rule is routed to the server Service. |

### Persistence

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| persistence.library.enabled | bool | `true` | Persist the library (`/data`): uploaded originals, thumbnails, encoded videos, profile pictures and database backups. When disabled, an emptyDir is used and all photos are lost when the pod is replaced. |
| persistence.library.existingClaim | string | `""` | Use an existing PVC instead of creating one. |
| persistence.library.storageClass | string | `""` | StorageClass for the PVC. Empty uses the cluster default. |
| persistence.library.accessMode | string | `"ReadWriteOnce"` | PVC access mode. Use `ReadWriteMany` for more than one server replica. |
| persistence.library.size | string | `"100Gi"` | PVC size. |
| persistence.library.keep | bool | `true` | Keep the PVC when the release is uninstalled (`helm.sh/resource-policy: keep`). |
| persistence.library.annotations | object | `{}` | Annotations added to the PVC (templated). |
| persistence.cache.enabled | bool | `false` | Persist the server cache (`/cache`). Immich rebuilds it when it is lost, so an emptyDir is used by default. Upstream recommends fast storage (SSD) for it. |
| persistence.cache.existingClaim | string | `""` | Use an existing PVC instead of creating one. |
| persistence.cache.storageClass | string | `""` | StorageClass for the PVC. Empty uses the cluster default. |
| persistence.cache.accessMode | string | `"ReadWriteOnce"` | PVC access mode. |
| persistence.cache.size | string | `"10Gi"` | PVC size. |
| persistence.cache.keep | bool | `false` | Keep the PVC when the release is uninstalled (`helm.sh/resource-policy: keep`). |
| persistence.cache.annotations | object | `{}` | Annotations added to the PVC (templated). |

### Metrics

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| metrics.enabled | bool | `false` | Turn on Immich's metrics (`IMMICH_TELEMETRY_INCLUDE=all`) and add the metrics ports to the server container. Also turned on by `metrics.service.enabled` or `metrics.serviceMonitor.enabled`. Limit the metrics with `IMMICH_TELEMETRY_INCLUDE` or `IMMICH_TELEMETRY_EXCLUDE` in `server.extraEnv`. |
| metrics.service.enabled | bool | `false` | Create a Service for the metrics endpoints. Always created when `metrics.serviceMonitor.enabled` is true. |
| metrics.service.type | string | `"ClusterIP"` | Metrics Service type. |
| metrics.service.apiPort | int | `8081` | Metrics Service port for the API metrics. |
| metrics.service.microservicesPort | int | `8082` | Metrics Service port for the background job metrics. |
| metrics.service.annotations | object | `{}` | Annotations added to the metrics Service (templated). |
| metrics.serviceMonitor.enabled | bool | `false` | Create a Prometheus Operator ServiceMonitor that scrapes both metrics ports. |
| metrics.serviceMonitor.namespace | string | `""` | Namespace for the ServiceMonitor. Defaults to the release namespace. |
| metrics.serviceMonitor.labels | object | `{}` | Extra labels, e.g. to match your Prometheus `serviceMonitorSelector`. |
| metrics.serviceMonitor.annotations | object | `{}` | Annotations added to the ServiceMonitor (templated). |
| metrics.serviceMonitor.interval | string | `"30s"` | Scrape interval. |
| metrics.serviceMonitor.scrapeTimeout | string | `"10s"` | Scrape timeout. |
| metrics.serviceMonitor.relabelings | list | `[]` | Relabelings applied before scraping. |
| metrics.serviceMonitor.metricRelabelings | list | `[]` | Relabelings applied to scraped samples. |

### Immich

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| immich.timezone | string | `""` | Time zone of the server and machine learning containers (`TZ`), e.g. `America/New_York`. Used for log timestamps, scheduled jobs and photos without a time zone in their metadata. |

### Config File

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| immich.config.settings | object | `{}` | Immich settings, written as JSON to a ConfigMap. Only the keys you set are applied, e.g. `{ffmpeg: {crf: 23}, oauth: {enabled: true}}`. `machineLearning.urls` and `machineLearning.enabled` are set by the chart from the `machineLearning` values. |
| immich.config.existingConfigMap.name | string | `""` | Use the config file from an existing ConfigMap. |
| immich.config.existingConfigMap.key | string | `"immich-config.json"` | Key in the existing ConfigMap holding the config file. The extension says how it is read: `.json` or `.yaml`. |
| immich.config.existingSecret.name | string | `""` | Use the config file from an existing Secret, e.g. when it holds OAuth or SMTP credentials. |
| immich.config.existingSecret.key | string | `"immich-config.json"` | Key in the existing Secret holding the config file. The extension says how it is read: `.json` or `.yaml`. |

### Database

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| immich.database.uri | string | `""` | Postgres connection URL (`DB_URL`), e.g. `postgresql://immich:password@postgres:5432/immich`. Add `?sslmode=require` to connect over TLS. When set, every other connection setting is ignored. |
| immich.database.host | string | `""` | Postgres host (`DB_HOSTNAME`). |
| immich.database.port | int | `5432` | Postgres port (`DB_PORT`). |
| immich.database.name | string | `"immich"` | Database name (`DB_DATABASE_NAME`). |
| immich.database.username | string | `""` | Database user (`DB_USERNAME`). Immich expects a superuser, so that it can create and update the VectorChord extension. |
| immich.database.password | string | `""` | Database password (`DB_PASSWORD`). |
| immich.database.sslMode | string | `""` | TLS mode (`DB_SSL_MODE`): `disable`, `allow`, `prefer`, `require` or `verify-full`. Not used with `uri`. |
| immich.database.vectorExtension | string | `""` | Vector extension (`DB_VECTOR_EXTENSION`): `vectorchord` or `pgvector`. Empty detects it, preferring VectorChord. |
| immich.database.skipMigrations | bool | `false` | Skip the database migrations on startup (`DB_SKIP_MIGRATIONS`). |
| immich.database.existingSecret.name | string | `""` | Read the connection settings named by the keys below from an existing Secret, e.g. the `<cluster>-app` Secret of a CloudNativePG cluster. Settings whose key is empty use the inline value. |
| immich.database.existingSecret.uriKey | string | `""` | Key holding the connection URL (`DB_URL`). CloudNativePG uses `uri`. When set, every other key is ignored. |
| immich.database.existingSecret.hostKey | string | `""` | Key holding the host. CloudNativePG uses `host`. |
| immich.database.existingSecret.portKey | string | `""` | Key holding the port. CloudNativePG uses `port`. |
| immich.database.existingSecret.nameKey | string | `""` | Key holding the database name. CloudNativePG uses `dbname`. |
| immich.database.existingSecret.usernameKey | string | `""` | Key holding the user. CloudNativePG uses `username`. |
| immich.database.existingSecret.passwordKey | string | `"password"` | Key holding the password. CloudNativePG uses `password`. |

### Redis

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| immich.redis.uri | string | `""` | Redis connection URL, e.g. `redis://default:password@redis:6379/0`, or `rediss://` for TLS. The chart converts it to Immich's `ioredis://` format (`REDIS_URL`); an `ioredis://` URL is used as is. The password is not URL-decoded: use `password` for one with special characters. When set, every other connection setting is ignored. |
| immich.redis.host | string | `""` | Redis host (`REDIS_HOSTNAME`). |
| immich.redis.port | int | `6379` | Redis port (`REDIS_PORT`). |
| immich.redis.dbIndex | int | `0` | Redis database index (`REDIS_DBINDEX`). |
| immich.redis.username | string | `""` | Redis user (`REDIS_USERNAME`), for Redis ACLs. |
| immich.redis.password | string | `""` | Redis password (`REDIS_PASSWORD`). |
| immich.redis.existingSecret.name | string | `""` | Read the connection settings named by the keys below from an existing Secret. Settings whose key is empty use the inline value. |
| immich.redis.existingSecret.uriKey | string | `""` | Key holding the connection URL (`REDIS_URL`). The value must already be in Immich's `ioredis://` format: `ioredis://` followed by base64-encoded JSON ioredis options. When set, every other key is ignored. |
| immich.redis.existingSecret.hostKey | string | `""` | Key holding the host. |
| immich.redis.existingSecret.usernameKey | string | `""` | Key holding the user. |
| immich.redis.existingSecret.passwordKey | string | `"password"` | Key holding the password. |
