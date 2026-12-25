# OpenCloud

<img src="https://raw.githubusercontent.com/opencloud-eu/opencloud-compose/main/config/keycloak/themes/opencloud/login/resources/img/logo.svg" align="right" width="92" alt="OpenCloud logo">

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 9.3.0](https://img.shields.io/badge/AppVersion-9.3.0-informational?style=flat-square)

OpenCloud, a self-hosted file sync and share platform, with optional office, search, antivirus, calendar and preview services.

**Homepage:** <https://opencloud.eu>

> [!NOTE]
> This chart is not maintained by the upstream project. Report any issues with the chart
> [here](https://github.com/nadd3r/helm-charts/issues/new?assignees=nadd3r&labels=bug&template=bug_report.yaml&name=opencloud&version=0.1.0).

## Prerequisites

- Helm 3.8+ (OCI registry support)
- Kubernetes `>=1.29.0-0`
- A default StorageClass, or `persistence.storageClass`, for the OpenCloud data volume
- An Ingress controller or Gateway API implementation that terminates HTTPS and passes WebSockets. OpenCloud only
  works on the URL in `opencloud.url`
- Optional, and never deployed by the chart: an OpenID Connect provider, an LDAP server, S3-compatible storage,
  OpenSearch and an SMTP server
- A second hostname for Collabora, if `collabora.enabled` is true
- The Gateway API CRDs and a Gateway controller, if `httpRoute.enabled` is true
- The Prometheus Operator CRDs, if a `serviceMonitor` is enabled

## Installing the Chart

Charts are published as OCI artifacts to the GitHub Container Registry.
To install the chart with the release name `opencloud`:

```console
helm install opencloud oci://ghcr.io/nadd3r/helm-charts/opencloud --version 0.1.0 \
  -f opencloud-values.yaml
```

### Verifying the Chart

Every release is signed with [Cosign](https://docs.sigstore.dev/cosign/) keyless signing.
To verify the signature before installing:

```console
cosign verify ghcr.io/nadd3r/helm-charts/opencloud:0.1.0 \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity https://github.com/nadd3r/helm-charts/.github/workflows/release-charts.yaml@refs/heads/main
```

`opencloud-values.yaml` holds the required values, see [Minimal Installation](#minimal-installation).

## Upgrading the Chart

```console
helm upgrade opencloud oci://ghcr.io/nadd3r/helm-charts/opencloud --version 0.1.0 -f values.yaml
```

While the chart is below `1.0.0`, a minor version bump (`0.x.0`) may rename or move values. Read the notes below
before upgrading across one.

OpenCloud migrates its data when a new version starts, and the migrations cannot be rolled back. Back up the data
volume (and the S3 bucket, if used) before upgrading, and read the
[OpenCloud release notes](https://docs.opencloud.eu/opencloud_release_notes.html). The images of the optional
services are pinned in `values.yaml` and change with the chart version.

## Uninstalling the Chart

```console
helm uninstall opencloud
```

This removes all the Kubernetes resources associated with the chart and deletes the release.

The OpenCloud and Radicale PVCs are kept (`persistence.keep` and `radicale.persistence.keep`), so the data survives
a reinstall. Delete them by hand to remove the data. External systems are never touched.

## Configuration

Every parameter is listed in the [Values](#values) section below. The [values.yaml](./values.yaml) file contains
the same documentation along with commented-out examples.

Specify each parameter using the `--set key=value[,key=value]` argument, or provide a YAML file with `-f`:

```console
helm install opencloud oci://ghcr.io/nadd3r/helm-charts/opencloud -f values.yaml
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

OpenCloud is a single program whose services (web UI, WebDAV, sharing, search, user directory, login, …) run in
one process. The chart runs that process as one Deployment, and each optional service in its own Deployment with a
Service that OpenCloud connects to:

| Component    | Values       | Image                           | Port | Exposed                                                   |
| ------------ | ------------ | ------------------------------- | ---- | --------------------------------------------------------- |
| OpenCloud    | top level    | `opencloudeu/opencloud-rolling` | 9200 | Yes, through `ingress` or `httpRoute`                     |
| Thumbnails   | `thumbnails` | `opencloudeu/opencloud-rolling` | 9186 | No                                                        |
| imagor       | `imagor`     | `shumc/imagor`                  | 8000 | No                                                        |
| Tika         | `tika`       | `apache/tika`                   | 9998 | No                                                        |
| ClamAV       | `clamav`     | `clamav/clamav`                 | 3310 | No                                                        |
| Collabora    | `collabora`  | `collabora/code`                | 9980 | Yes, through `collabora.ingress` or `collabora.httpRoute` |
| Radicale     | `radicale`   | `opencloudeu/radicale`          | 5232 | Through OpenCloud at `/caldav/` and `/carddav/`           |
| Yjs          | `yjs`        | `opencloudeu/yjs`               | 1234 | Through OpenCloud at `/yjs`                               |

Every optional service is disabled by default, and each one has the same values for its Deployment, pod,
container, scheduling and Service. Unless they set their own, the optional services use the top-level
`nodeSelector`, `tolerations` and `affinity`.

The OpenCloud configuration under `opencloud` is passed to the container as environment variables: settings in a
ConfigMap, credentials in a Secret, and values from existing Secrets as `secretKeyRef` variables. Empty values are
not set, so OpenCloud's own defaults apply. The chart also writes `csp.yaml`, `proxy.yaml` and any
`opencloud.configFiles` to a read-only `/etc/opencloud`. It never runs `opencloud init`, so there is no generated
`opencloud.yaml`: every ID and secret comes from the values.

The images are the community `opencloudeu/opencloud-rolling` releases. OpenCloud's stable releases after 9.1.2 are
only available to its customers; set `image.repository` to use them.

### Minimal Installation

The smallest installation uses OpenCloud's built-in user directory and login, and keeps the files on a PVC.
OpenCloud needs a few fixed IDs and secrets that `opencloud init` would otherwise generate. Generate each one once
and keep it: changing an ID later makes the existing data unreadable.

```console
for id in systemUser serviceAccount storageUsersMount graphApplication adminUser; do
  echo "$id: $(uuidgen | tr A-Z a-z)"
done
openssl rand -hex 32   # once per secret
```

```yaml
opencloud:
  url: https://cloud.example.com
  ids:
    systemUser: <uuid>
    serviceAccount: <uuid>
    storageUsersMount: <uuid>
    graphApplication: <uuid>
    adminUser: <uuid>
  secrets:
    existingSecret:
      name: opencloud-secrets
  idm:
    existingSecret:
      name: opencloud-idm

ingress:
  enabled: true
  className: nginx
  annotations:
    nginx.ingress.kubernetes.io/proxy-body-size: "0"
  hosts:
    - host: cloud.example.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: opencloud-tls
      hosts:
        - cloud.example.com
```

Sign in as `admin` with the password from `IDM_ADMIN_PASSWORD`. It is only read when the user directory is first
created; change it in the web UI afterwards.

### Secrets

Every credential can be set inline, in which case the chart stores it in a Secret, or read from an existing Secret
with `existingSecret.name` and the matching key(s). The default keys match the variable names:

| Values                         | Keys                                                                                                                                                                      |
| ------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `opencloud.secrets`            | `OC_JWT_SECRET`, `OC_TRANSFER_SECRET`, `OC_MACHINE_AUTH_API_KEY`, `OC_SYSTEM_USER_API_KEY`, `OC_SERVICE_ACCOUNT_SECRET`, `OC_URL_SIGNING_SECRET`, `COLLABORATION_WOPI_SECRET` |
| `opencloud.idm`                | `IDM_ADMIN_PASSWORD`, `IDM_SVC_PASSWORD`, `IDM_REVASVC_PASSWORD`, `IDM_IDPSVC_PASSWORD`                                                                                    |
| `opencloud.ldap`               | `OC_LDAP_BIND_PASSWORD`                                                                                                                                                   |
| `opencloud.storage.s3`         | `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`                                                                                                                              |
| `opencloud.search.opensearch`  | `username`, `password`                                                                                                                                                    |
| `opencloud.smtp`               | `username`, `password`                                                                                                                                                    |
| `metrics.token`                | `PROXY_DEBUG_TOKEN`                                                                                                                                                       |
| `collabora.admin`              | `username`, `password`                                                                                                                                                    |
| `collabora.proofKey`           | `proof_key`                                                                                                                                                               |

For example, the Secrets of the minimal installation:

```console
kubectl create secret generic opencloud-secrets \
  --from-literal=OC_JWT_SECRET=$(openssl rand -hex 32) \
  --from-literal=OC_TRANSFER_SECRET=$(openssl rand -hex 32) \
  --from-literal=OC_MACHINE_AUTH_API_KEY=$(openssl rand -hex 32) \
  --from-literal=OC_SYSTEM_USER_API_KEY=$(openssl rand -hex 32) \
  --from-literal=OC_SERVICE_ACCOUNT_SECRET=$(openssl rand -hex 32) \
  --from-literal=OC_URL_SIGNING_SECRET=$(openssl rand -hex 32) \
  --from-literal=COLLABORATION_WOPI_SECRET=$(openssl rand -hex 32)

kubectl create secret generic opencloud-idm \
  --from-literal=IDM_ADMIN_PASSWORD='<admin password>' \
  --from-literal=IDM_SVC_PASSWORD=$(openssl rand -hex 32) \
  --from-literal=IDM_REVASVC_PASSWORD=$(openssl rand -hex 32) \
  --from-literal=IDM_IDPSVC_PASSWORD=$(openssl rand -hex 32)
```

### Exposing OpenCloud

Expose OpenCloud with an Ingress (`ingress.enabled`) or a Gateway API HTTPRoute (`httpRoute.enabled`) on the host of
`opencloud.url`. The route must:

- terminate HTTPS. OpenCloud itself listens on plain HTTP (`PROXY_TLS=false`)
- allow large request bodies, e.g. `nginx.ingress.kubernetes.io/proxy-body-size: "0"`, or uploads fail
- pass WebSockets with long timeouts, for Yjs and the web UI's live updates

Set `opencloud.trustedProxies` to the addresses of your ingress controller, so OpenCloud logs the real client IP.
Only use `opencloud.insecure` with self-signed certificates.

### Users and Sign-In

OpenCloud needs a user directory and a login service. Each can be built in or external:

| `opencloud.ldap.enabled` | `opencloud.oidc.enabled` | Users                     | Login                         |
| ------------------------ | ------------------------ | ------------------------- | ----------------------------- |
| `false`                  | `false`                  | Built-in directory (idm)  | Built-in login (idp)          |
| `true`                   | `false`                  | External LDAP             | Built-in login, against LDAP  |
| `false`                  | `true`                   | Built-in directory (idm)  | External OIDC provider        |
| `true`                   | `true`                   | External LDAP             | External OIDC provider        |

The chart stops the built-in services that are replaced (`OC_EXCLUDE_RUN_SERVICES`). The built-in directory is
meant for small installations.

An external OpenID Connect provider, e.g. Keycloak. Create a public client `web` with the redirect URIs
`https://cloud.example.com/` and `https://cloud.example.com/oidc-callback.html`, plus the `OpenCloudDesktop`,
`OpenCloudAndroid` and `OpenCloudIOS` clients for the apps:

```yaml
opencloud:
  oidc:
    enabled: true
    issuer: https://keycloak.example.com/realms/opencloud
    accountEditUrl: https://keycloak.example.com/realms/opencloud/account
    scopes: [openid, profile, email, roles]
    roleAssignment:
      driver: oidc
      claim: roles
      mapping:
        - roleName: admin
          claimValue: opencloud-admin
        - roleName: user
          claimValue: opencloud-user
```

With `opencloud.oidc.autoprovisionAccounts` (the default), users are created in the user directory on their first
login. With an external LDAP server this needs `opencloud.ldap.writeEnabled`; turn auto-provisioning off when the
users already exist in LDAP. The `oidc` role driver sets the role from the claim on every login; the `default`
driver gives new users the `user` role and lets admins change it in OpenCloud.

An external LDAP server, e.g. OpenLDAP whose users are managed by Keycloak:

```yaml
opencloud:
  ldap:
    enabled: true
    uri: ldaps://ldap.example.com:636
    bindDn: cn=opencloud,ou=services,dc=example,dc=com
    existingSecret:
      name: opencloud-ldap
    userBaseDn: ou=users,dc=example,dc=com
    groupBaseDn: ou=groups,dc=example,dc=com
    userFilter: (objectclass=inetOrgPerson)
    userIdAttribute: entryUUID
    groupIdAttribute: entryUUID
    serverUuid: true
    readOnlyAttributes:
      - user.onPremisesSamAccountName
      - user.displayName
      - user.mail
      - user.passwordProfile
      - user.accountEnabled
      - user.appRoleAssignments
```

### Storage

Files, metadata, the embedded search index and message queue are kept on the data volume (`persistence`, 10Gi by
default). OpenCloud runs as a single replica that locks its data, so `ReadWriteOnce` is enough.

To keep file contents in S3-compatible storage instead, enable `opencloud.storage.s3`. The bucket must exist.
Metadata stays on the data volume, so `persistence` is still needed. Choose the storage before the first start:
existing files are not moved.

```yaml
opencloud:
  storage:
    s3:
      enabled: true
      endpoint: https://s3.example.com
      region: us-east-1
      bucket: opencloud
      existingSecret:
        name: opencloud-s3
```

Deleted files stay in the trash until they are restored or the trash is emptied. OpenCloud does not purge it on its
own: run the purge by hand or from your own scheduler. It deletes items older than
`STORAGE_USERS_PURGE_TRASH_BIN_PERSONAL_DELETE_BEFORE` and `STORAGE_USERS_PURGE_TRASH_BIN_PROJECT_DELETE_BEFORE`
(30 days each, settable with `extraEnv`):

```console
kubectl exec -n <namespace> deploy/<release>-opencloud -- opencloud storage-users trash-bin purge-expired
```

The command signals the running server and returns after a few seconds; the server then purges in the background.

### Search

Search works out of the box with an index on the data volume, but only for file names and metadata. To search
the content of documents, enable Tika (`tika.enabled`). Tika needs at least 1Gi of memory; use the `-full` image tag
for OCR. OpenCloud stops if its search service cannot reach Tika at startup, so the OpenCloud pod gets a
`wait-for-tika` init container that waits until Tika answers.

To move the index to an OpenSearch cluster, enable `opencloud.search.opensearch` and list its `addresses`.

### Antivirus

`clamav.enabled` deploys ClamAV with its own Service, starts OpenCloud's antivirus service and scans every upload
before it becomes available. OpenCloud connects to clamd over TCP. ClamAV downloads its signature database when it
starts, which takes a few minutes; enable `clamav.persistence` to keep it across restarts. ClamAV needs at least
1.5Gi of memory.

`clamav.maxScanSize` limits how much of a file is scanned. The chart sets ClamAV's `StreamMaxLength` to match, and
raises its `MaxFileSize` (100M) and `MaxScanSize` (400M) when `maxScanSize` is larger. `clamav.infectedFileHandling` decides what happens to infected files: `abort` (the default) keeps them but
blocks access, `delete` removes them.

### Office Documents

`collabora.enabled` deploys [Collabora Online](https://www.collaboraonline.com) and starts OpenCloud's
collaboration (WOPI) service. OpenCloud serves the WOPI endpoints itself on `opencloud.url`. Browsers load
Collabora from `collabora.url`, so it needs its own hostname, and OpenCloud also fetches Collabora's discovery from
that URL, so the OpenCloud pod must be able to reach it:

```yaml
opencloud:
  secrets:
    existingSecret:
      name: opencloud-secrets   # must hold COLLABORATION_WOPI_SECRET
collabora:
  enabled: true
  url: https://collabora.example.com
  admin:
    existingSecret:
      name: collabora-admin
  proofKey:
    existingSecret:
      name: collabora-proof-key
  ingress:
    enabled: true
    className: nginx
    annotations:
      nginx.ingress.kubernetes.io/proxy-read-timeout: "3600"
    hosts:
      - host: collabora.example.com
        paths:
          - path: /
            pathType: Prefix
```

Collabora signs its requests to OpenCloud with a WOPI proof key, and OpenCloud rejects unsigned requests. Without
`collabora.proofKey.existingSecret`, an init container generates a throwaway key in memory each time the pod starts,
as the upstream Docker Compose setup does. OpenCloud caches Collabora's public key and does not refetch it when a
signature fails, so the chart shortens that cache to five minutes (`collabora.proofKey.cacheDuration`): after
Collabora restarts, documents fail to open for up to five minutes, and documents that were open must be reloaded.
To avoid both, create a key and reference it:

```console
openssl genrsa -traditional -out proof_key 4096
kubectl create secret generic collabora-proof-key --from-file=proof_key
```

Browsers open a WebSocket to Collabora whose path contains the URL-encoded document address
(`/cool/https%3A%2F%2F.../ws`). The Ingress controller or Gateway in front of Collabora must pass `%2F` through
unchanged. Envoy Gateway decodes it and redirects by default, which breaks editing; set this in the
ClientTrafficPolicy of the Gateway that serves Collabora:

```yaml
spec:
  path:
    escapedSlashesAction: KeepUnchanged
    disableMergeSlashes: true
```

OpenCloud only offers OpenDocument files in the web UI's "New" menu. With Collabora enabled, the chart also offers
Word, Excel and PowerPoint files (docx, xlsx, pptx) by writing `/etc/opencloud/app-registry.yaml`. Set
`collabora.officeFormats.allowCreation: false` to keep OpenCloud's default, or set `app-registry.yaml` in
`opencloud.configFiles` to write the whole list yourself. Existing Office files open in Collabora either way.

#### Fonts

Collabora ships about 180 open fonts, including metric-compatible substitutes for Microsoft's: Liberation Sans,
Serif and Mono for Arial, Times New Roman and Courier New, Carlito for Calibri and Caladea for Cambria. Layout of
Office documents is kept, but the font names differ. To install the Microsoft core fonts themselves, accept
Microsoft's EULA by enabling `collabora.fonts.msCoreFonts`:

```yaml
collabora:
  fonts:
    msCoreFonts:
      enabled: true
```

An init container downloads the original installers from SourceForge (`msCoreFonts.mirror`), checks them against
the SHA-256 sums of Debian's `ttf-mscorefonts-installer`, and extracts Andale Mono, Arial, Arial Black, Comic Sans
MS, Courier New, Georgia, Impact, Times New Roman, Trebuchet MS, Verdana and Webdings into an in-memory volume. It
needs internet access on every start, and runs as root to install `cabextract` with `apk` (allowed by the
`baseline` Pod Security profile). Calibri, Cambria and the other Office fonts are not freely available.

For other fonts, put the font files on a volume and set `collabora.fonts.volume`:

```yaml
collabora:
  fonts:
    volume:
      persistentVolumeClaim:
        claimName: collabora-fonts   # ReadOnlyMany or ReadWriteMany if Collabora is ever scaled
```

Any volume source works: a `configMap` for a few small fonts (a ConfigMap holds at most 1 MiB), an `image` volume
with an OCI image that contains only fonts (if the cluster has image volumes enabled), or a `hostPath` with the
node's fonts, as the upstream Docker Compose setup does. Restart Collabora after the fonts change.

Collabora can also download fonts itself: set `collabora.fonts.remoteConfigUrl` to a font configuration JSON that
lists the font URLs, and Collabora checks it for changes every minute.

```json
{
  "kind": "fontconfiguration",
  "server": "fonts.example.com",
  "fonts": [{ "uri": "https://fonts.example.com/Font.ttf" }]
}
```

#### Sandbox

By default Collabora runs without any capabilities and with `allowPrivilegeEscalation: false`, which the
`restricted` Pod Security profile allows. The chart sets `--o:security.capabilities=false`, and Collabora isolates
each document process with landlock and seccomp instead of a chroot jail.

For a chroot jail per document, add `CHOWN`, `FOWNER` and `SYS_CHROOT` (allowed by the `baseline` profile) to
`collabora.securityContext.capabilities.add` and remove `allowPrivilegeEscalation: false`, because Collabora's
`coolforkit-caps` helper receives them through file capabilities. Without `SYS_ADMIN`, the chart sets
`--o:mount_jail_tree=false` and Collabora copies files into each jail, which adds about a second per new document
process. `SYS_ADMIN` lets it bind-mount them instead, but only the `privileged` profile allows it. Pod Security
admission is set per namespace; to allow it for Collabora only:

- **RuntimeClass exemption:** create a RuntimeClass (e.g. `collabora` with the cluster's default `runc` handler),
  add it to `exemptions.runtimeClasses` in the API server's PodSecurity admission configuration, and set
  `collabora.runtimeClassName`. The namespace keeps its profile, and only pods with that RuntimeClass skip Pod
  Security checks. Any namespace can use a RuntimeClass, so restrict who may use it with a policy.
- **Policy engine:** label the namespace `privileged`, and enforce the `baseline` rules with a
  ValidatingAdmissionPolicy, Kyverno or Gatekeeper policy that makes an exception for `SYS_ADMIN` on pods labelled
  `app.kubernetes.io/component: collabora`.

### Thumbnails

By default, the OpenCloud process generates thumbnails itself. To decode untrusted images away from OpenCloud's
data and secrets, choose one of:

- `thumbnails.enabled`: the built-in thumbnails service from the OpenCloud image, in its own stateless Deployment.
- `imagor.enabled`: [imagor](https://github.com/cshum/imagor), which also previews HEIC, HEIF and AVIF images.

The web UI also shows images through these thumbnails, so an image that gets no thumbnail cannot be viewed either,
only downloaded. Both generators refuse images wider or taller than 7680 pixels (an 8K frame), and imagor also
images over 81 megapixels, where every frame of an animation (up to 100) counts. OpenCloud then answers 403. These
limits protect the generator from decompression bombs: PNG and GIF are decoded at full size, so raise them together
with the generator's memory limit, about 4 bytes per pixel. Larger images also take longer, and OpenCloud gives up
on the generator after 30 seconds (`WEBDAV_THUMBNAILS_GENERATOR_TIMEOUT`), as does imagor itself
(`IMAGOR_REQUEST_TIMEOUT`); raise both together:

```yaml
extraEnv:                          # the OpenCloud pod
  - name: WEBDAV_THUMBNAILS_GENERATOR_TIMEOUT
    value: 60s
imagor:
  extraEnv:
    - name: VIPS_MAX_WIDTH         # imagor; for thumbnails.enabled: THUMBNAILS_MAX_INPUT_WIDTH
      value: "8192"
    - name: VIPS_MAX_HEIGHT        # THUMBNAILS_MAX_INPUT_HEIGHT
      value: "8192"
    - name: VIPS_MAX_RESOLUTION    # imagor only
      value: "100000000"
    - name: IMAGOR_REQUEST_TIMEOUT
      value: 60s
```

### Calendars, Contacts and Collaborative Editing

`radicale.enabled` deploys [Radicale](https://radicale.org) for CalDAV and CardDAV. OpenCloud authenticates the
requests and forwards `/caldav/`, `/carddav/` and their `/.well-known/` URLs to it, and every user gets a personal
calendar and address book. The data is kept on its own PVC (`radicale.persistence`).

`yjs.enabled` deploys the [Yjs](https://github.com/opencloud-eu/yjs) server, which lets several people edit the
same text or Markdown file in the web UI. Browsers connect to it through OpenCloud at `wss://<host>/yjs`.

### Email

Setting `opencloud.smtp.host` starts OpenCloud's notifications service, which emails users about shares and
other events:

```yaml
opencloud:
  smtp:
    host: smtp.example.com
    port: 587
    sender: OpenCloud <cloud@example.com>
    encryption: starttls
    existingSecret:
      name: opencloud-smtp
```

### Metrics

OpenCloud serves Prometheus metrics on the debug server of its proxy (port 9205). All of its services share the
same metrics, so one endpoint covers them. `metrics.serviceMonitor.enabled` creates a metrics Service and a
ServiceMonitor; the main Service never exposes the debug port. Set `metrics.token` to require a bearer token, which
the ServiceMonitor sends.

`collabora.metrics.serviceMonitor.enabled` scrapes Collabora's `/cool/getMetrics` with its admin credentials.

### Customizing OpenCloud

Every OpenCloud setting is an environment variable, documented per service in the
[OpenCloud documentation](https://docs.opencloud.eu/docs/dev/server/services/). Set the ones the chart does not
cover with `extraEnv`; they take precedence over the chart's. The same goes for the optional services: each loads
the chart's settings from its own `<release>-opencloud-<service>-env` ConfigMap, and its `extraEnv` (e.g.
`imagor.extraEnv`, `clamav.extraEnv` for `CLAMD_CONF_*` options) overrides them.

- `opencloud.csp` is the Content Security Policy of the web UI. The origins of Collabora and the OIDC provider are
  added to it. Add the origins of any web extension that loads external content.
- `opencloud.extraProxyRoutes` adds routes to OpenCloud's proxy, e.g. to put another service behind its login.
- `opencloud.configFiles` adds files to `/etc/opencloud`, such as `apps.yaml` for web extensions or a
  `<service>.yaml` configuration file.

## Limitations

- OpenCloud runs as a single replica. Its embedded services (message queue, search index, user directory) cannot
  be shared between pods, so the Deployment has no `replicaCount` and uses the `Recreate` strategy. Thumbnails,
  imagor and Tika can be scaled.
- The chart does not deploy an OIDC provider, LDAP server, S3 storage, OpenSearch or an SMTP server.
- Collabora is the only office suite. OnlyOffice and Euro Office are not supported.
- The data volume and the storage driver must be chosen before the first start; switching later does not move the
  existing files.
- Collabora, Radicale and Yjs keep state in memory or on a `ReadWriteOnce` volume and run as a single replica.

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| David Nader | <noreply@sud0.net> | <https://github.com/nadd3r> |

## Source Code

* <https://github.com/opencloud-eu/opencloud>
* <https://github.com/opencloud-eu/opencloud-compose>
* <https://github.com/nadd3r/helm-charts/tree/main/charts/opencloud>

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
| strategy | object | `{"type":"Recreate"}` | Deployment update strategy. OpenCloud runs as a single replica that holds locks on its data volume, so the old pod must stop before the new one starts. |
| deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| image.repository | string | `"opencloudeu/opencloud-rolling"` | Image repository. `opencloudeu/opencloud-rolling` publishes the community releases. The stable `opencloudeu/opencloud` releases after 9.1.2 are only available to OpenCloud customers. |
| image.tag | string | `""` | Image tag. Defaults to the chart `appVersion`. Also used by the thumbnails Deployment. |
| image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |
| imagePullSecrets | list | `[]` | Secrets for pulling images from a private registry, e.g. `[{name: regcred}]`. Used by every Deployment. |

### Service Account

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| serviceAccount.create | bool | `false` | Create a ServiceAccount, used by every Deployment. |
| serviceAccount.automount | bool | `false` | Automatically mount the ServiceAccount's API credentials. |
| serviceAccount.annotations | object | `{}` | Annotations added to the ServiceAccount (templated). |
| serviceAccount.name | string | `""` | ServiceAccount name. Generated from the fullname template when empty and `create` is true. |

### Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| podAnnotations | object | `{}` | Annotations added to the OpenCloud pod (templated). |
| podLabels | object | `{}` | Labels added to the OpenCloud pod (templated). |
| podSecurityContext | object | `{"fsGroup":1000,"fsGroupChangePolicy":"OnRootMismatch","runAsGroup":1000,"runAsNonRoot":true,"runAsUser":1000,"seccompProfile":{"type":"RuntimeDefault"}}` | OpenCloud pod security context. The OpenCloud image runs as UID and GID 1000. |
| priorityClassName | string | `""` | Priority class for the OpenCloud pod. |
| dnsPolicy | string | `""` | Pod DNS policy (templated). |
| dnsConfig | object | `{}` | Pod DNS config (templated). |
| initContainers | list | `[]` | Init containers added to the OpenCloud pod (templated). |
| extraVolumes | list | `[]` | Extra volumes added to the OpenCloud pod (templated). |

### Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | OpenCloud container security context. |
| resources | object | `{}` | OpenCloud container resource requests and limits. |
| livenessProbe | object | `{"failureThreshold":6,"httpGet":{"path":"/healthz","port":"debug"},"periodSeconds":10,"timeoutSeconds":5}` | OpenCloud liveness probe. It uses the health endpoint of the debug server on port 9205. |
| readinessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/readyz","port":"debug"},"periodSeconds":10,"timeoutSeconds":5}` | OpenCloud readiness probe. `/readyz` also checks that the embedded NATS server is reachable. |
| startupProbe | object | `{"failureThreshold":60,"httpGet":{"path":"/healthz","port":"debug"},"periodSeconds":5,"timeoutSeconds":5}` | OpenCloud startup probe. Allows up to 5 minutes for the first start. |
| extraEnv | list | `[]` | Extra environment variables (templated). They take precedence over the variables set by the chart. Every OpenCloud setting can be set this way, see https://docs.opencloud.eu/docs/dev/server/services/. |
| extraEnvFrom | list | `[]` | Extra environment variable sources (templated). |
| extraVolumeMounts | list | `[]` | Extra volume mounts added to the OpenCloud container (templated). |

### Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| nodeSelector | object | `{}` | Node labels for pod assignment. Also used by the optional services unless they set their own. |
| tolerations | list | `[]` | Tolerations for pod assignment. Also used by the optional services unless they set their own. |
| affinity | object | `{}` | Affinity rules for pod assignment (templated). Also used by the optional services unless they set their own. |
| topologySpreadConstraints | list | `[]` | Topology spread constraints for the OpenCloud pod (templated). Not inherited by the optional services. |

### Networking

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| service.type | string | `"ClusterIP"` | OpenCloud Service type. |
| service.port | int | `9200` | OpenCloud Service port. The OpenCloud proxy listens on port 9200 and serves the web UI, the APIs, WebDAV and the WOPI endpoints. |
| service.annotations | object | `{}` | Annotations added to the OpenCloud Service (templated). |
| ingress.enabled | bool | `false` | Create an Ingress for OpenCloud. Its host must match `opencloud.url`. |
| ingress.className | string | `""` | IngressClass name. |
| ingress.annotations | object | `{}` | Annotations added to the Ingress (templated). Raise the request body limit of your controller so large files can be uploaded, e.g. `nginx.ingress.kubernetes.io/proxy-body-size: "0"`. |
| ingress.hosts | list | `[{"host":"cloud.example.com","paths":[{"path":"/","pathType":"Prefix"}]}]` | Ingress hosts and paths. |
| ingress.tls | list | `[]` | Ingress TLS configuration. |
| httpRoute.enabled | bool | `false` | Create a Gateway API HTTPRoute for OpenCloud. Its hostname must match `opencloud.url`. |
| httpRoute.annotations | object | `{}` | Annotations added to the HTTPRoute (templated). |
| httpRoute.parentRefs | list | `[{"name":"gateway","sectionName":"https"}]` | Gateways the HTTPRoute is attached to. |
| httpRoute.hostnames | list | `["cloud.example.com"]` | Hostnames matched by the HTTPRoute. |
| httpRoute.rules | list | `[{"matches":[{"path":{"type":"PathPrefix","value":"/"}}]}]` | HTTPRoute rules. Each rule is routed to the OpenCloud Service. |

### Persistence

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| persistence.enabled | bool | `true` | Persist the OpenCloud data directory (`/var/lib/opencloud`): files, the built-in user directory and login keys, the search index and the embedded NATS stream. When disabled, an emptyDir is used and all data is lost when the pod is replaced. |
| persistence.existingClaim | string | `""` | Use an existing PVC instead of creating one. |
| persistence.storageClass | string | `""` | StorageClass for the PVC. Empty uses the cluster default. |
| persistence.accessMode | string | `"ReadWriteOnce"` | PVC access mode. |
| persistence.size | string | `"10Gi"` | PVC size. With S3 storage (`opencloud.storage.s3`) only metadata is kept here. |
| persistence.keep | bool | `true` | Keep the PVC when the release is uninstalled (`helm.sh/resource-policy: keep`). |
| persistence.annotations | object | `{}` | Annotations added to the PVC (templated). |

### Metrics

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| metrics.token.value | string | `""` | Bearer token that protects `/metrics` (`PROXY_DEBUG_TOKEN`). When empty, `/metrics` is open to anything that can reach port 9205. Ignored when `existingSecret.name` is set. |
| metrics.token.existingSecret.name | string | `""` | Use an existing Secret for the metrics token. |
| metrics.token.existingSecret.key | string | `"PROXY_DEBUG_TOKEN"` | Key in the existing Secret holding the metrics token. |
| metrics.service.enabled | bool | `false` | Create a Service for the metrics endpoint. Always created when `metrics.serviceMonitor.enabled` is true. |
| metrics.service.type | string | `"ClusterIP"` | Metrics Service type. |
| metrics.service.port | int | `9205` | Metrics Service port. |
| metrics.service.annotations | object | `{}` | Annotations added to the metrics Service (templated). |
| metrics.serviceMonitor.enabled | bool | `false` | Create a Prometheus Operator ServiceMonitor. When a metrics token is set, it is sent as a bearer token. |
| metrics.serviceMonitor.namespace | string | `""` | Namespace for the ServiceMonitor. Defaults to the release namespace. |
| metrics.serviceMonitor.labels | object | `{}` | Extra labels, e.g. to match your Prometheus `serviceMonitorSelector`. |
| metrics.serviceMonitor.annotations | object | `{}` | Annotations added to the ServiceMonitor (templated). |
| metrics.serviceMonitor.interval | string | `"30s"` | Scrape interval. |
| metrics.serviceMonitor.scrapeTimeout | string | `"10s"` | Scrape timeout. |
| metrics.serviceMonitor.relabelings | list | `[]` | Relabelings applied before scraping. |
| metrics.serviceMonitor.metricRelabelings | list | `[]` | Relabelings applied to scraped samples. |

### Thumbnails

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| thumbnails.enabled | bool | `false` | Run the thumbnails service in its own Deployment. Cannot be combined with `imagor.enabled`. |

### Thumbnails Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| thumbnails.replicaCount | int | `1` | Number of thumbnails replicas. The service is stateless. |
| thumbnails.strategy | object | `{"type":"RollingUpdate"}` | Deployment update strategy. |
| thumbnails.deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Thumbnails Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| thumbnails.podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| thumbnails.podLabels | object | `{}` | Labels added to the pod (templated). |
| thumbnails.podSecurityContext | object | `{"runAsGroup":1000,"runAsNonRoot":true,"runAsUser":1000,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security context. |
| thumbnails.priorityClassName | string | `""` | Priority class for the pod. |
| thumbnails.extraVolumes | list | `[]` | Extra volumes added to the pod (templated). |

### Thumbnails Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| thumbnails.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | Container security context. |
| thumbnails.resources | object | `{}` | Container resource requests and limits. |
| thumbnails.livenessProbe | object | `{"failureThreshold":6,"httpGet":{"path":"/healthz","port":"debug"},"periodSeconds":10,"timeoutSeconds":5}` | Container liveness probe, on the debug server (port 9189). |
| thumbnails.readinessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/readyz","port":"debug"},"periodSeconds":10,"timeoutSeconds":5}` | Container readiness probe. |
| thumbnails.startupProbe | object | `{}` | Container startup probe. |
| thumbnails.extraEnv | list | `[]` | Extra environment variables (templated). |
| thumbnails.extraEnvFrom | list | `[]` | Extra environment variable sources (templated). |
| thumbnails.extraVolumeMounts | list | `[]` | Extra volume mounts added to the container (templated). |

### Thumbnails Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| thumbnails.nodeSelector | object | `{}` | Node labels for pod assignment. Overrides the top-level `nodeSelector`. |
| thumbnails.tolerations | list | `[]` | Tolerations for pod assignment. Overrides the top-level `tolerations`. |
| thumbnails.affinity | object | `{}` | Affinity rules for pod assignment (templated). Overrides the top-level `affinity`. |
| thumbnails.topologySpreadConstraints | list | `[]` | Topology spread constraints for the pod (templated). |

### Thumbnails Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| thumbnails.service.type | string | `"ClusterIP"` | Service type. |
| thumbnails.service.port | int | `9186` | Service port. The container listens on port 9186. |
| thumbnails.service.annotations | object | `{}` | Annotations added to the Service (templated). |

### imagor

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| imagor.enabled | bool | `false` | Generate thumbnails with imagor. Cannot be combined with `thumbnails.enabled`. |
| imagor.additionalSourceTypes | list | `["image/heic","image/heif","image/avif","image/heic-sequence","image/heif-sequence"]` | Extra image types OpenCloud sends to imagor (`OC_THUMBNAILS_ADDITIONAL_SOURCE_TYPES`). |
| imagor.maxSourceSize | int | `50000000` | Largest image imagor accepts, in bytes (`UPLOAD_LOADER_MAX_ALLOWED_SIZE`). |

### imagor Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| imagor.replicaCount | int | `1` | Number of imagor replicas. The service is stateless. |
| imagor.strategy | object | `{"type":"RollingUpdate"}` | Deployment update strategy. |
| imagor.deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### imagor Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| imagor.image.repository | string | `"shumc/imagor"` | Image repository. Use `shumc/imagor-magick` for more input formats. |
| imagor.image.tag | string | `"1.10.7"` | Image tag. |
| imagor.image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |

### imagor Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| imagor.podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| imagor.podLabels | object | `{}` | Labels added to the pod (templated). |
| imagor.podSecurityContext | object | `{"runAsGroup":65534,"runAsNonRoot":true,"runAsUser":65534,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security context. |
| imagor.priorityClassName | string | `""` | Priority class for the pod. |
| imagor.extraVolumes | list | `[]` | Extra volumes added to the pod (templated). |

### imagor Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| imagor.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | Container security context. |
| imagor.resources | object | `{}` | Container resource requests and limits. |
| imagor.livenessProbe | object | `{"failureThreshold":6,"httpGet":{"path":"/healthcheck","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container liveness probe. |
| imagor.readinessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/healthcheck","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container readiness probe. |
| imagor.startupProbe | object | `{}` | Container startup probe. |
| imagor.extraEnv | list | `[]` | Extra environment variables (templated). See https://github.com/cshum/imagor#configuration. |
| imagor.extraEnvFrom | list | `[]` | Extra environment variable sources (templated). |
| imagor.extraVolumeMounts | list | `[]` | Extra volume mounts added to the container (templated). |

### imagor Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| imagor.nodeSelector | object | `{}` | Node labels for pod assignment. Overrides the top-level `nodeSelector`. |
| imagor.tolerations | list | `[]` | Tolerations for pod assignment. Overrides the top-level `tolerations`. |
| imagor.affinity | object | `{}` | Affinity rules for pod assignment (templated). Overrides the top-level `affinity`. |
| imagor.topologySpreadConstraints | list | `[]` | Topology spread constraints for the pod (templated). |

### imagor Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| imagor.service.type | string | `"ClusterIP"` | Service type. |
| imagor.service.port | int | `8000` | Service port. The container listens on port 8000. |
| imagor.service.annotations | object | `{}` | Annotations added to the Service (templated). |

### Tika

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| tika.enabled | bool | `false` | Deploy Tika and enable full-text search. |

### Tika Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| tika.replicaCount | int | `1` | Number of Tika replicas. The service is stateless. |
| tika.strategy | object | `{"type":"RollingUpdate"}` | Deployment update strategy. |
| tika.deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Tika Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| tika.image.repository | string | `"apache/tika"` | Image repository. |
| tika.image.tag | string | `"4.2.0"` | Image tag. Append `-full` for OCR and more formats, at the cost of a much larger image. |
| tika.image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |

### Tika Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| tika.podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| tika.podLabels | object | `{}` | Labels added to the pod (templated). |
| tika.podSecurityContext | object | `{"runAsGroup":35002,"runAsNonRoot":true,"runAsUser":35002,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security context. The Tika image runs as UID 35002. |
| tika.priorityClassName | string | `""` | Priority class for the pod. |
| tika.extraVolumes | list | `[]` | Extra volumes added to the pod (templated). |

### Tika Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| tika.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | Container security context. |
| tika.resources | object | `{}` | Container resource requests and limits. Tika is a Java application; give it at least 1Gi of memory. |
| tika.livenessProbe | object | `{"failureThreshold":6,"httpGet":{"path":"/tika","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container liveness probe. |
| tika.readinessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/tika","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container readiness probe. |
| tika.startupProbe | object | `{"failureThreshold":30,"httpGet":{"path":"/tika","port":"http"},"periodSeconds":5,"timeoutSeconds":5}` | Container startup probe. |
| tika.extraEnv | list | `[]` | Extra environment variables (templated). |
| tika.extraEnvFrom | list | `[]` | Extra environment variable sources (templated). |
| tika.extraVolumeMounts | list | `[]` | Extra volume mounts added to the container (templated). |

### Tika Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| tika.nodeSelector | object | `{}` | Node labels for pod assignment. Overrides the top-level `nodeSelector`. |
| tika.tolerations | list | `[]` | Tolerations for pod assignment. Overrides the top-level `tolerations`. |
| tika.affinity | object | `{}` | Affinity rules for pod assignment (templated). Overrides the top-level `affinity`. |
| tika.topologySpreadConstraints | list | `[]` | Topology spread constraints for the pod (templated). |

### Tika Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| tika.service.type | string | `"ClusterIP"` | Service type. |
| tika.service.port | int | `9998` | Service port. The container listens on port 9998. |
| tika.service.annotations | object | `{}` | Annotations added to the Service (templated). |

### ClamAV

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| clamav.enabled | bool | `false` | Deploy ClamAV and scan uploads for viruses. |
| clamav.maxScanSize | string | `"100MB"` | Largest part of a file that is scanned (`ANTIVIRUS_MAX_SCAN_SIZE`). ClamAV's `StreamMaxLength` is set to match. |
| clamav.maxScanSizeMode | string | `"partial"` | What to do with files larger than `maxScanSize` (`ANTIVIRUS_MAX_SCAN_SIZE_MODE`): `partial` scans the first `maxScanSize` bytes, `skip` does not scan them. |
| clamav.infectedFileHandling | string | `"abort"` | What to do with infected files (`ANTIVIRUS_INFECTED_FILE_HANDLING`): `delete`, `abort` (keep the file but block access) or `continue` (only log). |
| clamav.workers | int | `1` | Number of concurrent scans (`ANTIVIRUS_WORKERS`). |

### ClamAV Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| clamav.strategy | object | `{"type":"Recreate"}` | Deployment update strategy. ClamAV runs as a single replica. |
| clamav.deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### ClamAV Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| clamav.image.repository | string | `"clamav/clamav"` | Image repository. |
| clamav.image.tag | string | `"1.5.5"` | Image tag. |
| clamav.image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |

### ClamAV Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| clamav.podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| clamav.podLabels | object | `{}` | Labels added to the pod (templated). |
| clamav.podSecurityContext | object | `{"fsGroup":101,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security context. The ClamAV image starts as root and drops to the `clamav` user (UID 100). |
| clamav.priorityClassName | string | `""` | Priority class for the pod. |
| clamav.extraVolumes | list | `[]` | Extra volumes added to the pod (templated). |

### ClamAV Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| clamav.securityContext | object | `{}` | Container security context. |
| clamav.resources | object | `{}` | Container resource requests and limits. ClamAV keeps its signature database in memory and needs at least 1.5Gi, double that while it reloads the database. |
| clamav.livenessProbe | object | `{"failureThreshold":3,"periodSeconds":30,"tcpSocket":{"port":"clamd"},"timeoutSeconds":5}` | Container liveness probe. |
| clamav.readinessProbe | object | `{"failureThreshold":3,"periodSeconds":10,"tcpSocket":{"port":"clamd"},"timeoutSeconds":5}` | Container readiness probe. |
| clamav.startupProbe | object | `{"failureThreshold":60,"periodSeconds":10,"tcpSocket":{"port":"clamd"},"timeoutSeconds":5}` | Container startup probe. Allows up to 10 minutes to download the signature database on the first start. |
| clamav.extraEnv | list | `[]` | Extra environment variables (templated), e.g. `CLAMD_CONF_*` and `FRESHCLAM_CONF_*` settings. |
| clamav.extraEnvFrom | list | `[]` | Extra environment variable sources (templated). |
| clamav.extraVolumeMounts | list | `[]` | Extra volume mounts added to the container (templated). |

### ClamAV Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| clamav.nodeSelector | object | `{}` | Node labels for pod assignment. Overrides the top-level `nodeSelector`. |
| clamav.tolerations | list | `[]` | Tolerations for pod assignment. Overrides the top-level `tolerations`. |
| clamav.affinity | object | `{}` | Affinity rules for pod assignment (templated). Overrides the top-level `affinity`. |
| clamav.topologySpreadConstraints | list | `[]` | Topology spread constraints for the pod (templated). |

### ClamAV Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| clamav.service.type | string | `"ClusterIP"` | Service type. |
| clamav.service.port | int | `3310` | Service port. clamd listens on port 3310. |
| clamav.service.annotations | object | `{}` | Annotations added to the Service (templated). |

### ClamAV Persistence

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| clamav.persistence.enabled | bool | `false` | Persist the signature database (`/var/lib/clamav`), so it is not downloaded again on every restart. |
| clamav.persistence.existingClaim | string | `""` | Use an existing PVC instead of creating one. |
| clamav.persistence.storageClass | string | `""` | StorageClass for the PVC. Empty uses the cluster default. |
| clamav.persistence.accessMode | string | `"ReadWriteOnce"` | PVC access mode. |
| clamav.persistence.size | string | `"2Gi"` | PVC size. |
| clamav.persistence.annotations | object | `{}` | Annotations added to the PVC (templated). |

### Collabora

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| collabora.enabled | bool | `false` | Deploy Collabora Online. |
| collabora.url | string | `""` | Public URL of Collabora, e.g. `https://collabora.example.com` (`COLLABORATION_APP_ADDR`). OpenCloud also fetches the WOPI discovery from this URL, so it must be reachable from the OpenCloud pod. Required. |
| collabora.insecure | bool | `false` | Allow OpenCloud to connect to Collabora with an untrusted TLS certificate (`COLLABORATION_APP_INSECURE`). |
| collabora.secureView | bool | `true` | Add the "Can view (secure)" share role, which opens documents read-only in Collabora with a watermark (`FRONTEND_APP_HANDLER_SECURE_VIEW_APP_ADDR`, `GRAPH_AVAILABLE_ROLES`). |
| collabora.homeMode | bool | `false` | Enable Collabora's home mode (`home_mode.enable`), which lifts the user limits of CODE for personal use. |
| collabora.extraParams | list | `[]` | Extra `coolwsd` settings added to `extra_params`, e.g. `--o:logging.level=warning`. |
| collabora.officeFormats.allowCreation | bool | `true` | Offer Microsoft Word, Excel and PowerPoint files (docx, xlsx, pptx) in the web UI's "New" menu. OpenCloud only offers OpenDocument files there by default; existing Office files open either way. The chart writes `app-registry.yaml` with OpenCloud's default file types, unless `opencloud.configFiles` sets that file. |
| collabora.fonts.volume | object | `{}` | Volume with extra fonts (TTF/OTF files, in sub-directories if you like), e.g. `persistentVolumeClaim`, `configMap`, `image` or `hostPath`. It is mounted read-only into Collabora and into the template its document jails are built from. |
| collabora.fonts.msCoreFonts.enabled | bool | `false` | Download the Microsoft core fonts (Andale Mono, Arial, Arial Black, Comic Sans MS, Courier New, Georgia, Impact, Times New Roman, Trebuchet MS, Verdana, Webdings) when the pod starts, as Debian's `ttf-mscorefonts-installer` does. Enabling this accepts Microsoft's core fonts EULA. An init container fetches the original installers from `mirror`, checks their SHA-256 sums and extracts the fonts into an in-memory volume. Needs internet access, and runs as root to install `cabextract` unless the image already has it. Calibri and Cambria are not part of them; Collabora ships the metric-compatible Carlito and Caladea. |
| collabora.fonts.msCoreFonts.mirror | string | `"https://downloads.sourceforge.net/corefonts"` | Base URL the installers (`arial32.exe`, ...) are downloaded from. |
| collabora.fonts.msCoreFonts.image.repository | string | `"alpine"` | Image of the init container. It needs `wget` and `sha256sum`, and `cabextract` or `apk`. |
| collabora.fonts.msCoreFonts.image.tag | string | `"3.25.1"` | Image tag. |
| collabora.fonts.msCoreFonts.image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |
| collabora.fonts.remoteConfigUrl | string | `""` | URL of a font configuration JSON (`remote_font_config.url`). Collabora downloads the fonts it lists and checks the file for changes every minute. |
| collabora.admin.username | string | `"admin"` | Username of the Collabora admin console (`/browser/dist/admin/admin.html`). Also used to scrape metrics. Ignored when `existingSecret.name` is set. |
| collabora.admin.password | string | `""` | Password of the Collabora admin console. Required unless `existingSecret.name` is set. |
| collabora.admin.existingSecret.name | string | `""` | Use an existing Secret for the admin credentials. |
| collabora.admin.existingSecret.usernameKey | string | `"username"` | Key in the existing Secret holding the username. |
| collabora.admin.existingSecret.passwordKey | string | `"password"` | Key in the existing Secret holding the password. |
| collabora.proofKey.existingSecret.name | string | `""` | Existing Secret holding the WOPI proof key, an RSA private key in PEM format, e.g. from `openssl genrsa -traditional 4096`. When empty, an init container generates a new key in an emptyDir every time the pod starts, as the upstream Docker Compose setup does; documents cannot be opened until OpenCloud fetches the new public key (see `cacheDuration`), and documents open at that moment must be reloaded. |
| collabora.proofKey.existingSecret.key | string | `"proof_key"` | Key in the existing Secret holding the proof key. |
| collabora.proofKey.cacheDuration | string | `""` | How long OpenCloud caches Collabora's public proof key (`COLLABORATION_APP_PROOF_DURATION`). OpenCloud does not refetch it when a signature fails, so after Collabora gets a new key, documents fail to open for up to this long. When empty: `5m` with a generated key, OpenCloud's default `12h` with `existingSecret`. |
| collabora.proofKey.generator.image.repository | string | `"alpine/openssl"` | Image of the init container that generates the proof key when `existingSecret.name` is empty. It runs `openssl genrsa`. |
| collabora.proofKey.generator.image.tag | string | `"3.5.10"` | Image tag. |
| collabora.proofKey.generator.image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |

### Collabora Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| collabora.strategy | object | `{"type":"Recreate"}` | Deployment update strategy. Collabora keeps open documents in memory, so it runs as a single replica. |
| collabora.deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Collabora Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| collabora.image.repository | string | `"collabora/code"` | Image repository. |
| collabora.image.tag | string | `"26.04.6.2.1"` | Image tag. |
| collabora.image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |

### Collabora Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| collabora.podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| collabora.podLabels | object | `{}` | Labels added to the pod (templated). |
| collabora.podSecurityContext | object | `{"fsGroup":1001,"runAsGroup":1001,"runAsNonRoot":true,"runAsUser":1001,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security context. The Collabora image runs as the `cool` user (UID 1001). |
| collabora.priorityClassName | string | `""` | Priority class for the pod. |
| collabora.runtimeClassName | string | `""` | Runtime class for the pod. A cluster can exempt a RuntimeClass from Pod Security admission, which lets only Collabora run with `SYS_ADMIN` (see the README). |
| collabora.extraVolumes | list | `[]` | Extra volumes added to the pod (templated). |

### Collabora Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| collabora.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]}}` | Container security context. By default Collabora runs without capabilities and isolates documents with its unprivileged (landlock) sandbox: the chart sets `security.capabilities=false`. To let `coolforkit-caps` build a chroot jail per document, add `CHOWN`, `FOWNER` and `SYS_CHROOT` (allowed by the Pod Security `baseline` profile) and remove `allowPrivilegeEscalation: false`, because the helper gets them through file capabilities. Add `SYS_ADMIN` as well (only allowed in `privileged` namespaces) to bind-mount the jails instead of copying them; without it, the chart sets `mount_jail_tree=false`. |
| collabora.resources | object | `{}` | Container resource requests and limits. |
| collabora.livenessProbe | object | `{"failureThreshold":5,"httpGet":{"path":"/","port":"http"},"periodSeconds":15,"timeoutSeconds":10}` | Container liveness probe. |
| collabora.readinessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container readiness probe. |
| collabora.startupProbe | object | `{"failureThreshold":60,"httpGet":{"path":"/","port":"http"},"periodSeconds":5,"timeoutSeconds":5}` | Container startup probe. |
| collabora.extraEnv | list | `[]` | Extra environment variables (templated). |
| collabora.extraEnvFrom | list | `[]` | Extra environment variable sources (templated). |
| collabora.extraVolumeMounts | list | `[]` | Extra volume mounts added to the container (templated). |

### Collabora Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| collabora.nodeSelector | object | `{}` | Node labels for pod assignment. Overrides the top-level `nodeSelector`. |
| collabora.tolerations | list | `[]` | Tolerations for pod assignment. Overrides the top-level `tolerations`. |
| collabora.affinity | object | `{}` | Affinity rules for pod assignment (templated). Overrides the top-level `affinity`. |
| collabora.topologySpreadConstraints | list | `[]` | Topology spread constraints for the pod (templated). |

### Collabora Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| collabora.service.type | string | `"ClusterIP"` | Service type. |
| collabora.service.port | int | `9980` | Service port. The container listens on port 9980. |
| collabora.service.annotations | object | `{}` | Annotations added to the Service (templated). |

### Collabora Networking

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| collabora.ingress.enabled | bool | `false` | Create an Ingress for Collabora. Its host must match `collabora.url`. |
| collabora.ingress.className | string | `""` | IngressClass name. |
| collabora.ingress.annotations | object | `{}` | Annotations added to the Ingress (templated). Collabora uses WebSockets, so raise the read timeout of your controller, e.g. `nginx.ingress.kubernetes.io/proxy-read-timeout: "3600"`. |
| collabora.ingress.hosts | list | `[{"host":"collabora.example.com","paths":[{"path":"/","pathType":"Prefix"}]}]` | Ingress hosts and paths. |
| collabora.ingress.tls | list | `[]` | Ingress TLS configuration. |
| collabora.httpRoute.enabled | bool | `false` | Create a Gateway API HTTPRoute for Collabora. Its hostname must match `collabora.url`. |
| collabora.httpRoute.annotations | object | `{}` | Annotations added to the HTTPRoute (templated). |
| collabora.httpRoute.parentRefs | list | `[{"name":"gateway","sectionName":"https"}]` | Gateways the HTTPRoute is attached to. |
| collabora.httpRoute.hostnames | list | `["collabora.example.com"]` | Hostnames matched by the HTTPRoute. |
| collabora.httpRoute.rules | list | `[{"matches":[{"path":{"type":"PathPrefix","value":"/"}}]}]` | HTTPRoute rules. Each rule is routed to the Collabora Service. |

### Collabora Metrics

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| collabora.metrics.serviceMonitor.enabled | bool | `false` | Create a Prometheus Operator ServiceMonitor for Collabora's `/cool/getMetrics` endpoint. It logs in with the admin credentials. |
| collabora.metrics.serviceMonitor.namespace | string | `""` | Namespace for the ServiceMonitor. Defaults to the release namespace. |
| collabora.metrics.serviceMonitor.labels | object | `{}` | Extra labels, e.g. to match your Prometheus `serviceMonitorSelector`. |
| collabora.metrics.serviceMonitor.annotations | object | `{}` | Annotations added to the ServiceMonitor (templated). |
| collabora.metrics.serviceMonitor.interval | string | `"30s"` | Scrape interval. |
| collabora.metrics.serviceMonitor.scrapeTimeout | string | `"10s"` | Scrape timeout. |
| collabora.metrics.serviceMonitor.relabelings | list | `[]` | Relabelings applied before scraping. |
| collabora.metrics.serviceMonitor.metricRelabelings | list | `[]` | Relabelings applied to scraped samples. |

### Radicale

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| radicale.enabled | bool | `false` | Deploy Radicale and route CalDAV and CardDAV through OpenCloud. |
| radicale.config | string | `""` | Radicale configuration file (`/etc/radicale/config`). When empty, the chart renders one that listens on port 5232, trusts the user OpenCloud forwards in `X-Remote-User`, and creates a personal calendar and address book for every user. Keep `[auth] type = http_x_remote_user` if you replace it. |

### Radicale Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| radicale.strategy | object | `{"type":"Recreate"}` | Deployment update strategy. Radicale runs as a single replica. |
| radicale.deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Radicale Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| radicale.image.repository | string | `"opencloudeu/radicale"` | Image repository. |
| radicale.image.tag | string | `"v3.9.3"` | Image tag. |
| radicale.image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |

### Radicale Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| radicale.podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| radicale.podLabels | object | `{}` | Labels added to the pod (templated). |
| radicale.podSecurityContext | object | `{"fsGroup":1000,"fsGroupChangePolicy":"OnRootMismatch","runAsGroup":1000,"runAsNonRoot":true,"runAsUser":1000,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security context. |
| radicale.priorityClassName | string | `""` | Priority class for the pod. |
| radicale.extraVolumes | list | `[]` | Extra volumes added to the pod (templated). |

### Radicale Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| radicale.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | Container security context. |
| radicale.resources | object | `{}` | Container resource requests and limits. |
| radicale.livenessProbe | object | `{"failureThreshold":6,"periodSeconds":10,"tcpSocket":{"port":"http"},"timeoutSeconds":5}` | Container liveness probe. |
| radicale.readinessProbe | object | `{"failureThreshold":3,"periodSeconds":10,"tcpSocket":{"port":"http"},"timeoutSeconds":5}` | Container readiness probe. |
| radicale.startupProbe | object | `{}` | Container startup probe. |
| radicale.extraEnv | list | `[]` | Extra environment variables (templated). |
| radicale.extraEnvFrom | list | `[]` | Extra environment variable sources (templated). |
| radicale.extraVolumeMounts | list | `[]` | Extra volume mounts added to the container (templated). |

### Radicale Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| radicale.nodeSelector | object | `{}` | Node labels for pod assignment. Overrides the top-level `nodeSelector`. |
| radicale.tolerations | list | `[]` | Tolerations for pod assignment. Overrides the top-level `tolerations`. |
| radicale.affinity | object | `{}` | Affinity rules for pod assignment (templated). Overrides the top-level `affinity`. |
| radicale.topologySpreadConstraints | list | `[]` | Topology spread constraints for the pod (templated). |

### Radicale Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| radicale.service.type | string | `"ClusterIP"` | Service type. |
| radicale.service.port | int | `5232` | Service port. The container listens on port 5232. |
| radicale.service.annotations | object | `{}` | Annotations added to the Service (templated). |

### Radicale Persistence

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| radicale.persistence.enabled | bool | `true` | Persist the calendars and address books (`/var/lib/radicale`). When disabled, an emptyDir is used and all data is lost when the pod is replaced. |
| radicale.persistence.existingClaim | string | `""` | Use an existing PVC instead of creating one. |
| radicale.persistence.storageClass | string | `""` | StorageClass for the PVC. Empty uses the cluster default. |
| radicale.persistence.accessMode | string | `"ReadWriteOnce"` | PVC access mode. |
| radicale.persistence.size | string | `"1Gi"` | PVC size. |
| radicale.persistence.keep | bool | `true` | Keep the PVC when the release is uninstalled (`helm.sh/resource-policy: keep`). |
| radicale.persistence.annotations | object | `{}` | Annotations added to the PVC (templated). |

### Yjs

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| yjs.enabled | bool | `false` | Deploy the Yjs server and enable collaborative editing in the web UI. |
| yjs.shutdownGracePeriodMs | int | `15000` | How long the server waits for clients to save on shutdown, in milliseconds (`SHUTDOWN_GRACE_PERIOD_MS`). `terminationGracePeriodSeconds` is set 5 seconds longer. |

### Yjs Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| yjs.strategy | object | `{"type":"Recreate"}` | Deployment update strategy. The Yjs server keeps documents in memory, so it runs as a single replica. |
| yjs.deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Yjs Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| yjs.image.repository | string | `"opencloudeu/yjs"` | Image repository. |
| yjs.image.tag | string | `"1.1.1"` | Image tag. |
| yjs.image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |

### Yjs Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| yjs.podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| yjs.podLabels | object | `{}` | Labels added to the pod (templated). |
| yjs.podSecurityContext | object | `{"runAsGroup":1000,"runAsNonRoot":true,"runAsUser":1000,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security context. |
| yjs.priorityClassName | string | `""` | Priority class for the pod. |
| yjs.extraVolumes | list | `[]` | Extra volumes added to the pod (templated). |

### Yjs Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| yjs.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | Container security context. |
| yjs.resources | object | `{}` | Container resource requests and limits. |
| yjs.livenessProbe | object | `{"failureThreshold":6,"periodSeconds":10,"tcpSocket":{"port":"http"},"timeoutSeconds":5}` | Container liveness probe. |
| yjs.readinessProbe | object | `{"failureThreshold":3,"periodSeconds":10,"tcpSocket":{"port":"http"},"timeoutSeconds":5}` | Container readiness probe. |
| yjs.startupProbe | object | `{}` | Container startup probe. |
| yjs.extraEnv | list | `[]` | Extra environment variables (templated). |
| yjs.extraEnvFrom | list | `[]` | Extra environment variable sources (templated). |
| yjs.extraVolumeMounts | list | `[]` | Extra volume mounts added to the container (templated). |

### Yjs Scheduling

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| yjs.nodeSelector | object | `{}` | Node labels for pod assignment. Overrides the top-level `nodeSelector`. |
| yjs.tolerations | list | `[]` | Tolerations for pod assignment. Overrides the top-level `tolerations`. |
| yjs.affinity | object | `{}` | Affinity rules for pod assignment (templated). Overrides the top-level `affinity`. |
| yjs.topologySpreadConstraints | list | `[]` | Topology spread constraints for the pod (templated). |

### Yjs Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| yjs.service.type | string | `"ClusterIP"` | Service type. |
| yjs.service.port | int | `1234` | Service port. The container listens on port 1234. |
| yjs.service.annotations | object | `{}` | Annotations added to the Service (templated). |

### OpenCloud

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| opencloud.url | string | `""` | Public URL of OpenCloud, e.g. `https://cloud.example.com` (`OC_URL`). Required. OpenCloud only works on this URL, and only over HTTPS unless you know what you are doing. |
| opencloud.insecure | bool | `false` | Skip TLS certificate checks between OpenCloud's services and to the OIDC provider (`OC_INSECURE`). Only for self-signed certificates. |
| opencloud.logLevel | string | `"info"` | Log level: `panic`, `fatal`, `error`, `warn`, `info`, `debug` or `trace` (`OC_LOG_LEVEL`). |
| opencloud.logPretty | bool | `false` | Human-readable, colored logs instead of JSON (`OC_LOG_PRETTY`, `OC_LOG_COLOR`). |
| opencloud.defaultLanguage | string | `""` | Default language of the web UI and emails, as an ISO 639-1 code such as `de` (`OC_DEFAULT_LANGUAGE`). OpenCloud defaults to English. |
| opencloud.checkForUpdates | bool | `true` | Show a notice in the web UI when a new OpenCloud release is available (`FRONTEND_CHECK_FOR_UPDATES`). |
| opencloud.enableBasicAuth | bool | `false` | Allow HTTP basic authentication (`PROXY_ENABLE_BASIC_AUTH`), for WebDAV clients that cannot use OpenID Connect. Not recommended. |
| opencloud.trustedProxies | list | `[]` | Proxies trusted to set `X-Forwarded-For` (`OC_TRUSTED_PROXIES`), e.g. the pod CIDR of your ingress controller. |
| opencloud.archiverMaxSize | int | `10000000000` | Largest archive (zip download of several files) the web UI can create, in bytes (`FRONTEND_ARCHIVER_MAX_SIZE`). |
| opencloud.grpcMaxReceivedMessageSize | string | `""` | Largest gRPC message between services, in bytes (`OC_GRPC_MAX_RECEIVED_MESSAGE_SIZE`). Raise it, e.g. to `20480000`, if folders with many files fail with "received message larger than max". Peak memory use grows with it. |
| opencloud.additionalServices | list | `[]` | Extra services to start in the OpenCloud process (`OC_ADD_RUN_SERVICES`), e.g. `[auth-app]`. The chart already adds `notifications`, `antivirus` and `collaboration` when they are needed. |
| opencloud.excludedServices | list | `[]` | Services not to start in the OpenCloud process (`OC_EXCLUDE_RUN_SERVICES`). The chart already excludes `idm`, `idp` and `thumbnails` when they are replaced. |
| opencloud.extraProxyRoutes | list | `[]` | Extra proxy routes, added to the `default` policy in `/etc/opencloud/proxy.yaml`, e.g. to put another service behind OpenCloud's login. The chart adds the Radicale and Yjs routes itself. See https://docs.opencloud.eu/docs/dev/server/services/proxy/ |
| opencloud.configFiles | object | `{}` | Extra files in `/etc/opencloud` (templated), e.g. `web.yaml` or `apps.yaml`. Each key is a file name, each value its content as a string or a YAML object. `opencloud.yaml`, `proxy.yaml`, `csp.yaml` and `banned-password-list.txt` are written by the chart. |

### OpenCloud IDs

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| opencloud.ids.systemUser | string | `""` | ID of the internal system user (`OC_SYSTEM_USER_ID`). A UUID. Required. |
| opencloud.ids.serviceAccount | string | `""` | ID of the internal service account (`OC_SERVICE_ACCOUNT_ID`). A UUID. Required. |
| opencloud.ids.storageUsersMount | string | `""` | Mount ID of the users storage (`STORAGE_USERS_MOUNT_ID`, `GATEWAY_STORAGE_USERS_MOUNT_ID`). A UUID. Required. |
| opencloud.ids.graphApplication | string | `""` | ID of the Graph application (`GRAPH_APPLICATION_ID`). A UUID. Required. |
| opencloud.ids.adminUser | string | `""` | ID of the admin user (`OC_ADMIN_USER_ID`). A UUID. Required with the built-in user directory and login, which create the `admin` user with this ID. With an external LDAP or OIDC provider, leave it empty and give users the admin role through the provider. |

### OpenCloud Secrets

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| opencloud.secrets.jwtSecret | string | `""` | Secret used to sign the tokens between services (`OC_JWT_SECRET`). Required unless `existingSecret.name` is set. |
| opencloud.secrets.transferSecret | string | `""` | Secret used to sign file transfers (`OC_TRANSFER_SECRET`). Required unless `existingSecret.name` is set. |
| opencloud.secrets.machineAuthApiKey | string | `""` | API key of the machine authentication (`OC_MACHINE_AUTH_API_KEY`). Required unless `existingSecret.name` is set. |
| opencloud.secrets.systemUserApiKey | string | `""` | API key of the internal system user (`OC_SYSTEM_USER_API_KEY`). Required unless `existingSecret.name` is set. |
| opencloud.secrets.serviceAccountSecret | string | `""` | Secret of the internal service account (`OC_SERVICE_ACCOUNT_SECRET`). Required unless `existingSecret.name` is set. |
| opencloud.secrets.urlSigningSecret | string | `""` | Secret used to sign pre-signed URLs (`OC_URL_SIGNING_SECRET`). Required unless `existingSecret.name` is set. |
| opencloud.secrets.wopiSecret | string | `""` | Secret shared by the collaboration service and the office suite (`COLLABORATION_WOPI_SECRET`). Required with `collabora.enabled` unless `existingSecret.name` is set. |
| opencloud.secrets.existingSecret.name | string | `""` | Use an existing Secret for every internal secret. It must hold all the keys below. |
| opencloud.secrets.existingSecret.jwtSecretKey | string | `"OC_JWT_SECRET"` | Key holding the JWT secret. |
| opencloud.secrets.existingSecret.transferSecretKey | string | `"OC_TRANSFER_SECRET"` | Key holding the transfer secret. |
| opencloud.secrets.existingSecret.machineAuthApiKeyKey | string | `"OC_MACHINE_AUTH_API_KEY"` | Key holding the machine authentication API key. |
| opencloud.secrets.existingSecret.systemUserApiKeyKey | string | `"OC_SYSTEM_USER_API_KEY"` | Key holding the system user API key. |
| opencloud.secrets.existingSecret.serviceAccountSecretKey | string | `"OC_SERVICE_ACCOUNT_SECRET"` | Key holding the service account secret. |
| opencloud.secrets.existingSecret.urlSigningSecretKey | string | `"OC_URL_SIGNING_SECRET"` | Key holding the URL signing secret. |
| opencloud.secrets.existingSecret.wopiSecretKey | string | `"COLLABORATION_WOPI_SECRET"` | Key holding the WOPI secret. Only read with `collabora.enabled`. |

### Built-in User Directory

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| opencloud.idm.adminPassword | string | `""` | Initial password of the `admin` user (`IDM_ADMIN_PASSWORD`). Only read when the user directory is first created; change it in the web UI afterwards. Required with the built-in login unless `existingSecret.name` is set. |
| opencloud.idm.servicePassword | string | `""` | Password of the internal user the Graph service binds with (`IDM_SVC_PASSWORD`). Required unless `existingSecret.name` is set. |
| opencloud.idm.revaServicePassword | string | `""` | Password of the internal user the storage services bind with (`IDM_REVASVC_PASSWORD`). Required unless `existingSecret.name` is set. |
| opencloud.idm.idpServicePassword | string | `""` | Password of the internal user the built-in login service binds with (`IDM_IDPSVC_PASSWORD`). Required unless `existingSecret.name` is set. |
| opencloud.idm.existingSecret.name | string | `""` | Use an existing Secret for the user directory passwords. It must hold all the keys below. |
| opencloud.idm.existingSecret.adminPasswordKey | string | `"IDM_ADMIN_PASSWORD"` | Key holding the admin password. |
| opencloud.idm.existingSecret.servicePasswordKey | string | `"IDM_SVC_PASSWORD"` | Key holding the Graph service password. |
| opencloud.idm.existingSecret.revaServicePasswordKey | string | `"IDM_REVASVC_PASSWORD"` | Key holding the storage service password. |
| opencloud.idm.existingSecret.idpServicePasswordKey | string | `"IDM_IDPSVC_PASSWORD"` | Key holding the login service password. |
| opencloud.idm.createDemoUsers | bool | `false` | Create demo users and groups (`IDM_CREATE_DEMO_USERS`). Never in production. |

### External LDAP

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| opencloud.ldap.enabled | bool | `false` | Use an external LDAP server. |
| opencloud.ldap.uri | string | `""` | LDAP URI (`OC_LDAP_URI`), e.g. `ldaps://ldap.example.com:636`. Required. |
| opencloud.ldap.insecure | bool | `false` | Skip the TLS certificate check of the LDAP server (`OC_LDAP_INSECURE`). |
| opencloud.ldap.caCert | string | `""` | Path of a CA certificate to trust for the LDAP server (`OC_LDAP_CACERT`). Mount it with `extraVolumes` and `extraVolumeMounts`. |
| opencloud.ldap.bindDn | string | `""` | DN to bind with (`OC_LDAP_BIND_DN`), e.g. `cn=opencloud,ou=services,dc=example,dc=com`. Required. |
| opencloud.ldap.bindPassword | string | `""` | Password of the bind DN (`OC_LDAP_BIND_PASSWORD`). Required unless `existingSecret.name` is set. |
| opencloud.ldap.existingSecret.name | string | `""` | Use an existing Secret for the bind password. |
| opencloud.ldap.existingSecret.key | string | `"OC_LDAP_BIND_PASSWORD"` | Key in the existing Secret holding the bind password. |
| opencloud.ldap.userBaseDn | string | `""` | Base DN of the users (`OC_LDAP_USER_BASE_DN`). Required. |
| opencloud.ldap.groupBaseDn | string | `""` | Base DN of the groups (`OC_LDAP_GROUP_BASE_DN`). Required. |
| opencloud.ldap.userFilter | string | `""` | Extra LDAP filter for users (`OC_LDAP_USER_FILTER`), e.g. `(objectclass=inetOrgPerson)`. |
| opencloud.ldap.groupFilter | string | `""` | Extra LDAP filter for groups (`OC_LDAP_GROUP_FILTER`). |
| opencloud.ldap.userObjectClass | string | `""` | Object class of users (`OC_LDAP_USER_OBJECTCLASS`). OpenCloud defaults to `inetOrgPerson`. |
| opencloud.ldap.groupObjectClass | string | `""` | Object class of groups (`OC_LDAP_GROUP_OBJECTCLASS`). OpenCloud defaults to `groupOfNames`. |
| opencloud.ldap.userIdAttribute | string | `""` | Attribute holding the unique ID of users (`OC_LDAP_USER_SCHEMA_ID`), e.g. `entryUUID` (OpenLDAP) or `objectGUID` (Active Directory). OpenCloud defaults to `openCloudUUID`. |
| opencloud.ldap.groupIdAttribute | string | `""` | Attribute holding the unique ID of groups (`OC_LDAP_GROUP_SCHEMA_ID`). OpenCloud defaults to `openCloudUUID`. |
| opencloud.ldap.usernameAttribute | string | `""` | Attribute holding the username (`OC_LDAP_USER_SCHEMA_USERNAME`). OpenCloud defaults to `uid`. |
| opencloud.ldap.mailAttribute | string | `""` | Attribute holding the email address (`OC_LDAP_USER_SCHEMA_MAIL`). OpenCloud defaults to `mail`. |
| opencloud.ldap.displayNameAttribute | string | `""` | Attribute holding the display name (`OC_LDAP_USER_SCHEMA_DISPLAYNAME`). OpenCloud defaults to `displayname`. |
| opencloud.ldap.writeEnabled | bool | `false` | Let OpenCloud create, change and delete users and groups in the LDAP server (`OC_LDAP_SERVER_WRITE_ENABLED`). Needed to auto-provision users from an OIDC provider. |
| opencloud.ldap.groupCreateBaseDn | string | `""` | Base DN where OpenCloud creates new groups (`GRAPH_LDAP_GROUP_CREATE_BASE_DN`). Defaults to `groupBaseDn`. |
| opencloud.ldap.disableUserMechanism | string | `""` | How users are disabled (`OC_LDAP_DISABLE_USER_MECHANISM`): `none`, `attribute` or `group`. |
| opencloud.ldap.serverUuid | bool | `false` | The LDAP server generates the unique IDs of new users and groups (`GRAPH_LDAP_SERVER_UUID`), e.g. `entryUUID` in OpenLDAP. |
| opencloud.ldap.refintEnabled | bool | `false` | The LDAP server maintains referential integrity, e.g. with the OpenLDAP `refint` overlay (`GRAPH_LDAP_REFINT_ENABLED`). |
| opencloud.ldap.readOnlyAttributes | list | `[]` | User attributes that cannot be changed in OpenCloud (`FRONTEND_READONLY_USER_ATTRIBUTES`), e.g. `[user.displayName, user.mail, user.passwordProfile]` when another system manages the users. |

### External OIDC

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| opencloud.oidc.enabled | bool | `false` | Use an external OIDC provider. |
| opencloud.oidc.issuer | string | `""` | Issuer URL (`OC_OIDC_ISSUER`), e.g. `https://keycloak.example.com/realms/opencloud`. Required. Its origin is added to the Content Security Policy. |
| opencloud.oidc.webClientId | string | `"web"` | Client ID of the web UI (`WEB_OIDC_CLIENT_ID`, `WEBFINGER_WEB_OIDC_CLIENT_ID`). |
| opencloud.oidc.scopes | list | `["openid","profile","email"]` | Scopes the web UI requests (`WEB_OIDC_SCOPE`, `WEBFINGER_WEB_OIDC_CLIENT_SCOPES`). Add the scope that provides `roleAssignment.claim` when you use the `oidc` role assignment. |
| opencloud.oidc.clients | object | `{"android":{"id":"OpenCloudAndroid","scopes":["openid","profile","email","offline_access"]},"desktop":{"id":"OpenCloudDesktop","scopes":["openid","profile","email","offline_access"]},"ios":{"id":"OpenCloudIOS","scopes":["openid","profile","email","offline_access"]}}` | Client IDs and scopes the desktop and mobile apps discover with WebFinger (`WEBFINGER_<CLIENT>_OIDC_*`). Remove a client to use OpenCloud's default. |
| opencloud.oidc.rewriteWellKnown | bool | `true` | Serve the provider's discovery document on OpenCloud's own `/.well-known/openid-configuration` (`PROXY_OIDC_REWRITE_WELLKNOWN`). Needed by the desktop and mobile apps. |
| opencloud.oidc.accessTokenVerifyMethod | string | `"jwt"` | How access tokens are verified (`PROXY_OIDC_ACCESS_TOKEN_VERIFY_METHOD`): `jwt`, or `none` for providers that issue opaque tokens, such as Authelia. |
| opencloud.oidc.userClaim | string | `"sub"` | Claim that identifies the user (`PROXY_USER_OIDC_CLAIM`), e.g. `sub` or `preferred_username`. |
| opencloud.oidc.userCs3Claim | string | `"username"` | OpenCloud user attribute the claim is matched against (`PROXY_USER_CS3_CLAIM`): `userid`, `username` or `mail`. |
| opencloud.oidc.autoprovisionAccounts | bool | `true` | Create users in the user directory on their first login (`PROXY_AUTOPROVISION_ACCOUNTS`). With an external LDAP server, it needs `opencloud.ldap.writeEnabled`. Disable it when the users already exist in LDAP. |
| opencloud.oidc.autoprovisionClaimUsername | string | `"sub"` | Claim used as the username of auto-provisioned users (`PROXY_AUTOPROVISION_CLAIM_USERNAME`). `sub` keeps users stable when they are renamed in the provider. |
| opencloud.oidc.usernameMatch | string | `"none"` | How users are matched to existing users when they are created (`GRAPH_USERNAME_MATCH`): `default` or `none`. |
| opencloud.oidc.accountEditUrl | string | `""` | Link to the provider's account page, shown in the web UI (`WEB_OPTION_ACCOUNT_EDIT_LINK_HREF`), e.g. `https://keycloak.example.com/realms/opencloud/account`. |
| opencloud.oidc.roleAssignment.driver | string | `"default"` | How users get their OpenCloud role (`PROXY_ROLE_ASSIGNMENT_DRIVER`): `default` gives new users the `user` role and admins change it in OpenCloud; `oidc` sets it from `claim` on every login, using `mapping`. |
| opencloud.oidc.roleAssignment.claim | string | `"roles"` | Claim holding the role (`PROXY_ROLE_ASSIGNMENT_OIDC_CLAIM`), e.g. `roles` or `groups`. |
| opencloud.oidc.roleAssignment.mapping | list | `[]` | Claim values mapped to OpenCloud roles (`admin`, `spaceadmin`, `user`, `user-light`), in order of priority. Written to `proxy.yaml`. When empty, OpenCloud's default mapping is used, which expects the values `opencloudAdmin`, `opencloudSpaceAdmin`, `opencloudUser` and `opencloudGuest`. |
| opencloud.oidc.roleAssignment.assignDefaultUserRole | bool | `true` | Give new users the `user` role (`GRAPH_ASSIGN_DEFAULT_USER_ROLE`). Only used with the `default` driver. |

### S3 Storage

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| opencloud.storage.s3.enabled | bool | `false` | Store file contents in S3. |
| opencloud.storage.s3.endpoint | string | `""` | S3 endpoint URL (`STORAGE_USERS_DECOMPOSEDS3_ENDPOINT`), e.g. `https://s3.example.com`. Required. |
| opencloud.storage.s3.region | string | `"default"` | S3 region (`STORAGE_USERS_DECOMPOSEDS3_REGION`). |
| opencloud.storage.s3.bucket | string | `""` | Bucket name (`STORAGE_USERS_DECOMPOSEDS3_BUCKET`). It must exist. Required. |
| opencloud.storage.s3.accessKey | string | `""` | Access key (`STORAGE_USERS_DECOMPOSEDS3_ACCESS_KEY`). Required unless `existingSecret.name` is set. |
| opencloud.storage.s3.secretKey | string | `""` | Secret key (`STORAGE_USERS_DECOMPOSEDS3_SECRET_KEY`). Required unless `existingSecret.name` is set. |
| opencloud.storage.s3.existingSecret.name | string | `""` | Use an existing Secret for the access and secret keys. |
| opencloud.storage.s3.existingSecret.accessKeyKey | string | `"AWS_ACCESS_KEY_ID"` | Key in the existing Secret holding the access key. |
| opencloud.storage.s3.existingSecret.secretKeyKey | string | `"AWS_SECRET_ACCESS_KEY"` | Key in the existing Secret holding the secret key. |

### OpenSearch

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| opencloud.search.opensearch.enabled | bool | `false` | Use an external OpenSearch cluster for search. |
| opencloud.search.opensearch.addresses | list | `[]` | OpenSearch URLs (`SEARCH_ENGINE_OPEN_SEARCH_CLIENT_ADDRESSES`), e.g. `[https://opensearch:9200]`. Required. |
| opencloud.search.opensearch.indexName | string | `"opencloud-resource"` | Name of the index (`SEARCH_ENGINE_OPEN_SEARCH_RESOURCE_INDEX_NAME`). |
| opencloud.search.opensearch.insecure | bool | `false` | Skip the TLS certificate check (`SEARCH_ENGINE_OPEN_SEARCH_CLIENT_INSECURE`). |
| opencloud.search.opensearch.caCert | string | `""` | Path of a CA certificate to trust (`SEARCH_ENGINE_OPEN_SEARCH_CLIENT_CA_CERT`). Mount it with `extraVolumes` and `extraVolumeMounts`. |
| opencloud.search.opensearch.username | string | `""` | Username (`SEARCH_ENGINE_OPEN_SEARCH_CLIENT_USERNAME`). Ignored when `existingSecret.name` is set. |
| opencloud.search.opensearch.password | string | `""` | Password (`SEARCH_ENGINE_OPEN_SEARCH_CLIENT_PASSWORD`). Ignored when `existingSecret.name` is set. |
| opencloud.search.opensearch.existingSecret.name | string | `""` | Use an existing Secret for the username and password. |
| opencloud.search.opensearch.existingSecret.usernameKey | string | `"username"` | Key in the existing Secret holding the username. |
| opencloud.search.opensearch.existingSecret.passwordKey | string | `"password"` | Key in the existing Secret holding the password. |

### SMTP

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| opencloud.smtp.host | string | `""` | SMTP server (`NOTIFICATIONS_SMTP_HOST`). Enables email notifications. |
| opencloud.smtp.port | int | `587` | SMTP port (`NOTIFICATIONS_SMTP_PORT`). |
| opencloud.smtp.sender | string | `""` | Sender of the emails (`NOTIFICATIONS_SMTP_SENDER`), e.g. `OpenCloud <cloud@example.com>`. Required with `host`. |
| opencloud.smtp.encryption | string | `"starttls"` | Encryption (`NOTIFICATIONS_SMTP_ENCRYPTION`): `starttls`, `ssltls` or `none`. |
| opencloud.smtp.authentication | string | `"auto"` | Authentication method (`NOTIFICATIONS_SMTP_AUTHENTICATION`): `login`, `plain`, `crammd5`, `none` or `auto`. |
| opencloud.smtp.insecure | bool | `false` | Skip the TLS certificate check of the SMTP server (`NOTIFICATIONS_SMTP_INSECURE`). |
| opencloud.smtp.username | string | `""` | SMTP username (`NOTIFICATIONS_SMTP_USERNAME`). Ignored when `existingSecret.name` is set. |
| opencloud.smtp.password | string | `""` | SMTP password (`NOTIFICATIONS_SMTP_PASSWORD`). Ignored when `existingSecret.name` is set. |
| opencloud.smtp.existingSecret.name | string | `""` | Use an existing Secret for the SMTP username and password. |
| opencloud.smtp.existingSecret.usernameKey | string | `"username"` | Key in the existing Secret holding the username. |
| opencloud.smtp.existingSecret.passwordKey | string | `"password"` | Key in the existing Secret holding the password. |

### Sharing

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| opencloud.sharing.publicShareMustHavePassword | bool | `true` | Public links must have a password (`OC_SHARING_PUBLIC_SHARE_MUST_HAVE_PASSWORD`). |
| opencloud.sharing.publicWriteableShareMustHavePassword | bool | `false` | Public links that allow uploads must have a password (`OC_SHARING_PUBLIC_WRITEABLE_SHARE_MUST_HAVE_PASSWORD`). Implied by `publicShareMustHavePassword`. |

### Password Policy

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| opencloud.passwordPolicy.disabled | bool | `false` | Disable the password policy for public link passwords (`OC_PASSWORD_POLICY_DISABLED`). |
| opencloud.passwordPolicy.minCharacters | int | `8` | Minimum number of characters (`OC_PASSWORD_POLICY_MIN_CHARACTERS`). |
| opencloud.passwordPolicy.minLowercaseCharacters | int | `1` | Minimum number of lowercase letters (`OC_PASSWORD_POLICY_MIN_LOWERCASE_CHARACTERS`). |
| opencloud.passwordPolicy.minUppercaseCharacters | int | `1` | Minimum number of uppercase letters (`OC_PASSWORD_POLICY_MIN_UPPERCASE_CHARACTERS`). |
| opencloud.passwordPolicy.minDigits | int | `1` | Minimum number of digits (`OC_PASSWORD_POLICY_MIN_DIGITS`). |
| opencloud.passwordPolicy.minSpecialCharacters | int | `1` | Minimum number of special characters (`OC_PASSWORD_POLICY_MIN_SPECIAL_CHARACTERS`). |
| opencloud.passwordPolicy.bannedPasswords | list | `[]` | Passwords that are never allowed, one per entry. Written to `/etc/opencloud/banned-password-list.txt` (`OC_PASSWORD_POLICY_BANNED_PASSWORDS_LIST`). |

### Content Security Policy

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| opencloud.csp | object | `{"child-src":["'self'"],"connect-src":["'self'","blob:","https://raw.githubusercontent.com/opencloud-eu/awesome-apps/","https://update.opencloud.eu/","https://tile.openstreetmap.org/"],"default-src":["'none'"],"font-src":["'self'"],"frame-ancestors":["'self'"],"frame-src":["'self'","blob:","https://embed.diagrams.net/","https://docs.opencloud.eu"],"img-src":["'self'","data:","blob:","https://raw.githubusercontent.com/opencloud-eu/awesome-apps/","https://tile.openstreetmap.org/"],"manifest-src":["'self'"],"media-src":["'self'","blob:"],"object-src":["'self'","blob:"],"script-src":["'self'","'unsafe-inline'"],"style-src":["'self'","'unsafe-inline'","blob:"],"worker-src":["'self'","blob:"]}` | Content Security Policy of the web UI, written to `/etc/opencloud/csp.yaml` (`PROXY_CSP_CONFIG_FILE_LOCATION`). The origins of `collabora.url` and `opencloud.oidc.issuer` are added to the directives that need them. The defaults match the upstream Docker Compose setup. |
