# Mealie

<img src="https://raw.githubusercontent.com/mealie-recipes/mealie/mealie-next/frontend/public/icons/android-chrome-512x512.png" align="right" width="92" alt="Mealie logo">

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: v3.33.0](https://img.shields.io/badge/AppVersion-v3.33.0-informational?style=flat-square)

Mealie, a self-hosted recipe manager and meal planner.

**Homepage:** <https://mealie.io>

> [!NOTE]
> This chart is not maintained by the upstream project. Report any issues with the chart
> [here](https://github.com/nadd3r/helm-charts/issues/new?assignees=nadd3r&labels=bug&template=bug_report.yaml&name=mealie&version=0.1.0).

## Prerequisites

- Helm 3.8+ (OCI registry support)
- Kubernetes `>=1.29.0-0`
- A PersistentVolume provisioner for the data volume, or an existing PVC
- A PostgreSQL database, if `mealie.database.engine` is `postgres`. The chart does not deploy one
- The Gateway API CRDs and a Gateway controller, if `httpRoute.enabled` is true

## Installing the Chart

Charts are published as OCI artifacts to the GitHub Container Registry.
To install the chart with the release name `mealie`:

```console
helm install mealie oci://ghcr.io/nadd3r/helm-charts/mealie --version 0.1.0
```

### Verifying the Chart

Every release is signed with [Cosign](https://docs.sigstore.dev/cosign/) keyless signing.
To verify the signature before installing:

```console
cosign verify ghcr.io/nadd3r/helm-charts/mealie:0.1.0 \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity https://github.com/nadd3r/helm-charts/.github/workflows/release-charts.yaml@refs/heads/main
```

## Upgrading the Chart

```console
helm upgrade mealie oci://ghcr.io/nadd3r/helm-charts/mealie --version 0.1.0 -f values.yaml
```

While the chart is below `1.0.0`, a minor version bump (`0.x.0`) may rename or move values. Read the notes below
before upgrading across one.

Mealie applies the database migrations of the new version when it starts, and the startup probe allows up to 5
minutes for them. Create a backup on the _Backups_ page of the administration settings before upgrading, and read the
[Mealie release notes](https://github.com/mealie-recipes/mealie/releases) first.

## Uninstalling the Chart

```console
helm uninstall mealie
```

This removes all the Kubernetes resources associated with the chart and deletes the release.

The data PVC is kept (`persistence.keep`), so recipe images, backups and the SQLite database survive an uninstall;
delete it yourself when you no longer need it. A Postgres database is outside the chart and is not touched.

## Configuration

Every parameter is listed in the [Values](#values) section below. The [values.yaml](./values.yaml) file contains
the same documentation along with commented-out examples.

Specify each parameter using the `--set key=value[,key=value]` argument, or provide a YAML file with `-f`:

```console
helm install mealie oci://ghcr.io/nadd3r/helm-charts/mealie -f values.yaml
```

Values marked as _templated_ are rendered with Helm's `tpl` function, so they can reference other values or
release information such as `{{ .Release.Namespace }}`.

Every chart supports these common values:

| Value | Description |
| ----- | ----------- |
| `nameOverride` / `fullnameOverride` | Override the generated resource names. |
| `commonLabels` / `commonAnnotations` | Labels and annotations added to every resource. |
| `extraObjects` | Extra Kubernetes manifests deployed with the release. |

### First Login

On a new installation, Mealie creates an administrator with the email `changeme@example.com` and the password
`MyPassword`. Log in and change both right away. Sign-up is closed by default (`mealie.allowSignup`): invite users
from the administration UI, or let them in with OIDC or LDAP.

### How Settings Reach Mealie

Mealie is configured with environment variables. The chart writes the `mealie` values to a ConfigMap, inline
credentials to a Secret, and loads both into the container. Values from existing Secrets are set as `secretKeyRef`
variables. Any other [setting](https://mealie.io/documentation/getting-started/installation/backend-config/)
can be set with `extraEnv`, which takes precedence over the variables set by the chart:

```yaml
extraEnv:
  - name: DEFAULT_GROUP
    value: Kitchen
  - name: TOKEN_TIME
    value: "168"
  - name: THEME_LIGHT_PRIMARY
    value: "#3D5AFE"
```

`mealie.baseUrl` is the URL users open Mealie at. It is used in emails, notifications and the OIDC callback. When
it is empty, the chart uses the first `httpRoute.hostnames` entry (as `https://`), or the first `ingress.hosts`
entry.

### Database

Mealie uses SQLite by default, stored in the data volume. It needs nothing else and suits most households. With
SQLite, only one replica is supported.

To use PostgreSQL instead, set `mealie.database.engine` to `postgres` and connect with a URL
(`mealie.database.uri`) or with the separate settings (`host`, `port`, `name`, `username`, `password`). Every
setting can be read from an existing Secret by naming its key. For example, with a
[CloudNativePG](https://cloudnative-pg.io) cluster named `mealie-db`:

```yaml
mealie:
  database:
    engine: postgres
    existingSecret:
      name: mealie-db-app
      uriKey: uri
```

Or with the separate settings from the same Secret:

```yaml
mealie:
  database:
    engine: postgres
    existingSecret:
      name: mealie-db-app
      hostKey: host
      portKey: port
      nameKey: dbname
      usernameKey: username
      passwordKey: password
```

Mealie only accepts URLs starting with `postgresql://`. The database user only needs to own the database; Mealie
creates its own tables.

Switching an existing installation between SQLite and Postgres does not move the data. Create a backup in the
administration UI, switch, and restore the backup in the new installation.

### Email

Mealie sends invitations and password resets by email. To use an SMTP server, with the password from an existing
Secret:

```yaml
mealie:
  smtp:
    enabled: true
    host: smtp.example.com
    port: 587
    authStrategy: TLS # STARTTLS; SSL for port 465, NONE for neither
    fromEmail: mealie@example.com
    username: mealie@example.com
    existingSecret:
      name: mealie-smtp
      passwordKey: password
```

Send a test email from the administration settings to check it.

### OpenID Connect

To log in with an OpenID Connect provider such as Authentik, Authelia, Keycloak or Pocket ID, register a client with
the redirect URI `<baseUrl>/login`, e.g. `https://mealie.example.com/login`, and set:

```yaml
mealie:
  oidc:
    enabled: true
    configurationUrl: https://auth.example.com/application/o/mealie/.well-known/openid-configuration
    clientId: mealie
    providerName: Authentik
    userGroup: mealie-users
    adminGroup: mealie-admins
    existingSecret:
      name: mealie-oidc
      clientSecretKey: client-secret
```

`userGroup` and `adminGroup` need the provider to send a `groups` claim. Other OIDC settings, such as
`OIDC_REMEMBER_ME`, `OIDC_SIGNOUT_ENABLED` or `OIDC_USER_CLAIM`, can be set with `extraEnv`. See
[Mealie's OIDC guide](https://mealie.io/documentation/getting-started/authentication/oidc-v2/).

### LDAP

To let LDAP users log in alongside Mealie's own users:

```yaml
mealie:
  ldap:
    enabled: true
    serverUrl: ldaps://ldap.example.com
    baseDn: ou=users,dc=example,dc=com
    queryBind: cn=mealie,ou=services,dc=example,dc=com
    userFilter: (memberOf=cn=mealie,ou=groups,dc=example,dc=com)
    adminFilter: (memberOf=cn=admins,ou=groups,dc=example,dc=com)
    existingSecret:
      name: mealie-ldap
      queryPasswordKey: password
```

For a server with a certificate from a private CA, mount the CA and point Mealie at it:

```yaml
extraVolumes:
  - name: ca
    configMap:
      name: internal-ca
extraVolumeMounts:
  - name: ca
    mountPath: /etc/mealie/ca
    readOnly: true
extraEnv:
  - name: LDAP_TLS_CACERTFILE
    value: /etc/mealie/ca/ca.crt
```

The same works for an OIDC provider with `OIDC_TLS_CACERTFILE`.

### AI Features

Mealie's AI features (the AI ingredient parser, importing recipes from images or videos) work with OpenAI or any
OpenAI-compatible API such as Ollama. AI providers are set up in the group settings of the UI and stored in the
database, not through environment variables, so the chart has no values for them. See
[Mealie's AI guide](https://mealie.io/documentation/getting-started/installation/ai-providers/).

### Storage

The data PVC (`persistence`) is mounted at `/app/data` and holds recipe images, backups, the SQLite database and
the secret keys Mealie generates on first start. Use `existingClaim` to bring your own volume. Without
persistence, everything is lost when the pod is replaced, and every user is logged out.

### Exposing Mealie

Expose the Service with an Ingress (`ingress.enabled`) or a Gateway API HTTPRoute (`httpRoute.enabled`). Backups
and migrations from other recipe managers can be large: raise the request body size limit of your proxy to match
Mealie's own limit (`MAX_UPLOAD_SIZE_MB`, 1024 MiB by default).

```yaml
ingress:
  enabled: true
  className: nginx
  annotations:
    nginx.ingress.kubernetes.io/proxy-body-size: 1024m
  hosts:
    - host: mealie.example.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: mealie-tls
      hosts:
        - mealie.example.com
```

### Security Context

The Mealie image starts as root, changes the owner of `/app` and switches to UID 911. The chart runs the container
as UID and GID 911 from the start instead, with a read-only root filesystem and no capabilities; `fsGroup` makes the
data volume writable. To run it as another UID, set `podSecurityContext.runAsUser`, `runAsGroup` and `fsGroup`
together.

## Limitations

- The chart does not deploy PostgreSQL.
- With SQLite, only one replica is supported. With Postgres, more than one replica needs a `ReadWriteMany` data
  volume, and every replica runs Mealie's scheduled tasks.
- AI providers are configured in the UI, not by the chart.

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| David Nader | <noreply@sud0.net> | <https://github.com/nadd3r> |

## Source Code

* <https://github.com/mealie-recipes/mealie>
* <https://github.com/nadd3r/helm-charts/tree/main/charts/mealie>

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
| replicaCount | int | `1` | Number of replicas. Must be 1 with SQLite. With Postgres, more than one replica needs a `ReadWriteMany` data volume, and every replica runs Mealie's scheduled tasks. |
| strategy | object | `{"type":"Recreate"}` | Deployment update strategy. `Recreate` releases the `ReadWriteOnce` data volume before the new pod starts. |
| deploymentAnnotations | object | `{}` | Annotations added to the Deployment (templated). |

### Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| image.repository | string | `"ghcr.io/mealie-recipes/mealie"` | Image repository. |
| image.tag | string | `""` | Image tag. Defaults to the chart `appVersion`. |
| image.pullPolicy | string | `"IfNotPresent"` | Image pull policy. |
| imagePullSecrets | list | `[]` | Secrets for pulling images from a private registry, e.g. `[{name: regcred}]`. |

### Service Account

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| serviceAccount.create | bool | `false` | Create a ServiceAccount. |
| serviceAccount.automount | bool | `false` | Automatically mount the ServiceAccount's API credentials. |
| serviceAccount.annotations | object | `{}` | Annotations added to the ServiceAccount (templated). |
| serviceAccount.name | string | `""` | ServiceAccount name. Generated from the fullname template when empty and `create` is true. |

### Pod

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| podAnnotations | object | `{}` | Annotations added to the pod (templated). |
| podLabels | object | `{}` | Labels added to the pod (templated). |
| podSecurityContext | object | `{"fsGroup":911,"fsGroupChangePolicy":"OnRootMismatch","runAsGroup":911,"runAsNonRoot":true,"runAsUser":911,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security context. The Mealie image starts as root and switches to UID 911 itself; the chart runs it as UID and GID 911 from the start, so the entrypoint skips its `chown` and user switch. `fsGroupChangePolicy: OnRootMismatch` avoids changing the owner of every file in the data volume on each start. |
| priorityClassName | string | `""` | Priority class for the pod. |
| dnsPolicy | string | `""` | Pod DNS policy (templated). |
| dnsConfig | object | `{}` | Pod DNS config (templated). |
| initContainers | list | `[]` | Init containers (templated). |
| extraVolumes | list | `[]` | Extra volumes added to the pod (templated), e.g. a CA certificate for LDAP or OIDC. |

### Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | Container security context. |
| resources | object | `{}` | Container resource requests and limits. Upstream recommends a memory limit of about 1000M. |
| livenessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/api/app/about","port":"http"},"periodSeconds":30,"timeoutSeconds":5}` | Container liveness probe. |
| readinessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/api/app/about","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Container readiness probe. |
| startupProbe | object | `{"failureThreshold":60,"httpGet":{"path":"/api/app/about","port":"http"},"periodSeconds":5,"timeoutSeconds":5}` | Container startup probe. Allows up to 5 minutes for the database migrations to run on startup. |
| extraEnv | list | `[]` | Extra environment variables (templated), e.g. any [Mealie setting](https://mealie.io/documentation/getting-started/installation/backend-config/). They take precedence over the variables set by the chart. |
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
| service.port | int | `9000` | Service port. The container listens on port 9000. |
| service.annotations | object | `{}` | Annotations added to the Service (templated). |
| ingress.enabled | bool | `false` | Create an Ingress. |
| ingress.className | string | `""` | IngressClass name. |
| ingress.annotations | object | `{}` | Annotations added to the Ingress (templated). Raise the upload size limit of your ingress controller for backups and migrations, e.g. `nginx.ingress.kubernetes.io/proxy-body-size: 1024m`. |
| ingress.hosts | list | `[{"host":"mealie.example.com","paths":[{"path":"/","pathType":"Prefix"}]}]` | Ingress hosts and paths. The first host sets `mealie.baseUrl` when it is empty. |
| ingress.tls | list | `[]` | Ingress TLS configuration. |
| httpRoute.enabled | bool | `false` | Create a Gateway API HTTPRoute. |
| httpRoute.annotations | object | `{}` | Annotations added to the HTTPRoute (templated). |
| httpRoute.parentRefs | list | `[{"name":"gateway","sectionName":"http"}]` | Gateways the HTTPRoute is attached to. |
| httpRoute.hostnames | list | `["mealie.example.com"]` | Hostnames matched by the HTTPRoute. The first hostname sets `mealie.baseUrl` (as `https://`) when it is empty. |
| httpRoute.rules | list | `[{"matches":[{"path":{"type":"PathPrefix","value":"/"}}]}]` | HTTPRoute rules. Each rule is routed to the chart's Service. |

### Persistence

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| persistence.enabled | bool | `true` | Persist the data directory (`/app/data`): recipe images, backups, the SQLite database and the keys Mealie generates on first start. When disabled, an emptyDir is used and everything is lost when the pod is replaced, including every login session. |
| persistence.existingClaim | string | `""` | Use an existing PVC instead of creating one. |
| persistence.storageClass | string | `""` | StorageClass for the PVC. Empty uses the cluster default. |
| persistence.accessMode | string | `"ReadWriteOnce"` | PVC access mode. Use `ReadWriteMany` for more than one replica. |
| persistence.size | string | `"5Gi"` | PVC size. |
| persistence.keep | bool | `true` | Keep the PVC when the release is uninstalled (`helm.sh/resource-policy: keep`). |
| persistence.annotations | object | `{}` | Annotations added to the PVC (templated). |

### Mealie

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| mealie.baseUrl | string | `""` | Public URL of Mealie (`BASE_URL`), e.g. `https://mealie.example.com`. Used in emails, notifications and the OIDC callback. Empty uses the first `httpRoute.hostnames` or `ingress.hosts` entry. |
| mealie.timezone | string | `""` | Time zone of the server (`TZ`), e.g. `America/New_York`. Used for the daily tasks and for dates. |
| mealie.allowSignup | bool | `false` | Allow anyone to sign up without an invitation (`ALLOW_SIGNUP`). |

### Database

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| mealie.database.engine | string | `"sqlite"` | Database engine (`DB_ENGINE`): `sqlite` or `postgres`. The connection settings below are only used with `postgres`. |
| mealie.database.uri | string | `""` | Postgres connection URL (`POSTGRES_URL_OVERRIDE`), e.g. `postgresql://mealie:password@postgres:5432/mealie`. It must start with `postgresql://`. When set, every other connection setting is ignored. |
| mealie.database.host | string | `""` | Postgres host (`POSTGRES_SERVER`). |
| mealie.database.port | int | `5432` | Postgres port (`POSTGRES_PORT`). |
| mealie.database.name | string | `"mealie"` | Database name (`POSTGRES_DB`). |
| mealie.database.username | string | `""` | Database user (`POSTGRES_USER`). |
| mealie.database.password | string | `""` | Database password (`POSTGRES_PASSWORD`). |
| mealie.database.existingSecret.name | string | `""` | Read the connection settings named by the keys below from an existing Secret, e.g. the `<cluster>-app` Secret of a CloudNativePG cluster. Settings whose key is empty use the inline value. |
| mealie.database.existingSecret.uriKey | string | `""` | Key holding the connection URL. CloudNativePG uses `uri`. When set, every other key is ignored. |
| mealie.database.existingSecret.hostKey | string | `""` | Key holding the host. CloudNativePG uses `host`. |
| mealie.database.existingSecret.portKey | string | `""` | Key holding the port. CloudNativePG uses `port`. |
| mealie.database.existingSecret.nameKey | string | `""` | Key holding the database name. CloudNativePG uses `dbname`. |
| mealie.database.existingSecret.usernameKey | string | `""` | Key holding the user. CloudNativePG uses `username`. |
| mealie.database.existingSecret.passwordKey | string | `"password"` | Key holding the password. CloudNativePG uses `password`. |

### SMTP

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| mealie.smtp.enabled | bool | `false` | Send email through an SMTP server. |
| mealie.smtp.host | string | `""` | SMTP server host (`SMTP_HOST`). |
| mealie.smtp.port | int | `587` | SMTP server port (`SMTP_PORT`). |
| mealie.smtp.authStrategy | string | `"TLS"` | Connection security (`SMTP_AUTH_STRATEGY`): `TLS` (STARTTLS), `SSL` or `NONE`. |
| mealie.smtp.fromName | string | `"Mealie"` | Sender name (`SMTP_FROM_NAME`). |
| mealie.smtp.fromEmail | string | `""` | Sender address (`SMTP_FROM_EMAIL`). |
| mealie.smtp.username | string | `""` | SMTP user (`SMTP_USER`). Leave it and `password` empty for a server without authentication. |
| mealie.smtp.password | string | `""` | SMTP password (`SMTP_PASSWORD`). |
| mealie.smtp.existingSecret.name | string | `""` | Read the credentials named by the keys below from an existing Secret. Settings whose key is empty use the inline value. |
| mealie.smtp.existingSecret.usernameKey | string | `""` | Key holding the user. |
| mealie.smtp.existingSecret.passwordKey | string | `"password"` | Key holding the password. |

### OIDC

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| mealie.oidc.enabled | bool | `false` | Allow users to log in with OpenID Connect (`OIDC_AUTH_ENABLED`). Needs `mealie.baseUrl`, set or taken from the HTTPRoute or Ingress. |
| mealie.oidc.configurationUrl | string | `""` | Provider's discovery URL (`OIDC_CONFIGURATION_URL`), usually ending in `/.well-known/openid-configuration`. |
| mealie.oidc.clientId | string | `""` | Client ID (`OIDC_CLIENT_ID`). |
| mealie.oidc.clientSecret | string | `""` | Client secret (`OIDC_CLIENT_SECRET`). |
| mealie.oidc.providerName | string | `"OAuth"` | Name on the login button, "Login with <name>" (`OIDC_PROVIDER_NAME`). |
| mealie.oidc.signupEnabled | bool | `true` | Create a Mealie user on a user's first OIDC login (`OIDC_SIGNUP_ENABLED`). |
| mealie.oidc.autoRedirect | bool | `false` | Skip the login page and go straight to the provider (`OIDC_AUTO_REDIRECT`). Add `?direct=1` to the login URL to reach the login page. |
| mealie.oidc.userGroup | string | `""` | Only members of this group, or of `adminGroup`, can log in (`OIDC_USER_GROUP`). Empty allows every user. |
| mealie.oidc.adminGroup | string | `""` | Members of this group are Mealie administrators (`OIDC_ADMIN_GROUP`). |
| mealie.oidc.existingSecret.name | string | `""` | Read the client credentials named by the keys below from an existing Secret. Settings whose key is empty use the inline value. |
| mealie.oidc.existingSecret.clientIdKey | string | `""` | Key holding the client ID. |
| mealie.oidc.existingSecret.clientSecretKey | string | `"client-secret"` | Key holding the client secret. |

### LDAP

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| mealie.ldap.enabled | bool | `false` | Allow users to log in with LDAP (`LDAP_AUTH_ENABLED`). |
| mealie.ldap.serverUrl | string | `""` | LDAP server URL (`LDAP_SERVER_URL`), e.g. `ldaps://ldap.example.com`. |
| mealie.ldap.baseDn | string | `""` | Base DN to search for users (`LDAP_BASE_DN`), e.g. `ou=users,dc=example,dc=com`. |
| mealie.ldap.queryBind | string | `""` | DN of the user that searches the directory (`LDAP_QUERY_BIND`). Empty binds anonymously. |
| mealie.ldap.queryPassword | string | `""` | Password of `queryBind` (`LDAP_QUERY_PASSWORD`). |
| mealie.ldap.userFilter | string | `""` | Filter for the users who can log in (`LDAP_USER_FILTER`), e.g. `(memberOf=cn=mealie,ou=groups,dc=example,dc=com)`. |
| mealie.ldap.adminFilter | string | `""` | Filter for the users who are Mealie administrators (`LDAP_ADMIN_FILTER`). |
| mealie.ldap.idAttribute | string | `"uid"` | Attribute holding the username (`LDAP_ID_ATTRIBUTE`). |
| mealie.ldap.nameAttribute | string | `"name"` | Attribute holding the display name (`LDAP_NAME_ATTRIBUTE`). |
| mealie.ldap.mailAttribute | string | `"mail"` | Attribute holding the email address (`LDAP_MAIL_ATTRIBUTE`). |
| mealie.ldap.startTls | bool | `false` | Upgrade an `ldap://` connection with STARTTLS (`LDAP_ENABLE_STARTTLS`). |
| mealie.ldap.tlsInsecure | bool | `false` | Do not verify the server's TLS certificate (`LDAP_TLS_INSECURE`). NOT RECOMMENDED. |
| mealie.ldap.existingSecret.name | string | `""` | Read the password of `queryBind` from an existing Secret. |
| mealie.ldap.existingSecret.queryPasswordKey | string | `"password"` | Key holding the password. |
