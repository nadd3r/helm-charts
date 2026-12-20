# ESO Configs

<img src="https://external-secrets.io/latest/pictures/eso-round-logo.svg" align="right" width="92" alt="External Secrets Operator logo">

![Version: 0.3.0](https://img.shields.io/badge/Version-0.3.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 2.12.0](https://img.shields.io/badge/AppVersion-2.12.0-informational?style=flat-square)

A simple chart to handle External Secrets Operator configurations via Helm.

**Homepage:** <https://external-secrets.io>

This chart deploys configuration for the [External Secrets Operator](https://external-secrets.io) (ESO):
ClusterSecretStores, SecretStores, ExternalSecrets and the Secrets that hold store credentials. It does not deploy
ESO itself. The `appVersion` is the ESO version the chart is tested against.

> [!NOTE]
> This chart is not maintained by the upstream project. Report any issues with the chart
> [here](https://github.com/nadd3r/helm-charts/issues/new?assignees=nadd3r&labels=bug&template=bug_report.yaml&name=eso-configs&version=0.3.0).

## Prerequisites

- Helm 3.8+ (OCI registry support)
- The External Secrets Operator and its CRDs (`external-secrets.io/v1`), installed with the
  [external-secrets](https://external-secrets.io/latest/introduction/getting-started/) chart

## Installing the Chart

Charts are published as OCI artifacts to the GitHub Container Registry.
To install the chart with the release name `eso-configs`:

```console
helm install eso-configs oci://ghcr.io/nadd3r/helm-charts/eso-configs --version 0.3.0
```

### Verifying the Chart

Every release is signed with [Cosign](https://docs.sigstore.dev/cosign/) keyless signing.
To verify the signature before installing:

```console
cosign verify ghcr.io/nadd3r/helm-charts/eso-configs:0.3.0 \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity https://github.com/nadd3r/helm-charts/.github/workflows/release-charts.yaml@refs/heads/main
```

## Upgrading the Chart

```console
helm upgrade eso-configs oci://ghcr.io/nadd3r/helm-charts/eso-configs --version 0.3.0 -f values.yaml
```

While the chart is below `1.0.0`, a minor version bump (`0.x.0`) may rename or move values. Read the notes below
before upgrading across one.

### To 0.3.0

- `extraObjects` is now a list (the default changed from `{}` to `[]`) and its manifests are templated.
- Every resource now has the standard chart labels, and namespaced resources set `metadata.namespace` to the release
  namespace explicitly.
- New values: `nameOverride`, `fullnameOverride`, `commonLabels` and `commonAnnotations`.

## Uninstalling the Chart

```console
helm uninstall eso-configs
```

This removes all the Kubernetes resources associated with the chart and deletes the release.

## Configuration

Every parameter is listed in the [Values](#values) section below. The [values.yaml](./values.yaml) file contains
the same documentation along with commented-out examples.

Specify each parameter using the `--set key=value[,key=value]` argument, or provide a YAML file with `-f`:

```console
helm install eso-configs oci://ghcr.io/nadd3r/helm-charts/eso-configs -f values.yaml
```

Values marked as _templated_ are rendered with Helm's `tpl` function, so they can reference other values or
release information such as `{{ .Release.Namespace }}`.

Every chart supports these common values:

| Value | Description |
| ----- | ----------- |
| `nameOverride` / `fullnameOverride` | Override the generated resource names. |
| `commonLabels` / `commonAnnotations` | Labels and annotations added to every resource. |
| `extraObjects` | Extra Kubernetes manifests deployed with the release. |

### Defining Resources

Each of `clusterSecretStores`, `secretStores`, `externalSecrets` and `secrets` is a map. The key is the resource
name and the value is the resource's `spec` (or `stringData` for `secrets`), exactly as documented by ESO.
Namespaced resources are created in the release namespace.

```yaml
secrets:
  gitlab-token:
    token: glpat-xxxxxxxx

secretStores:
  gitlab:
    provider:
      gitlab:
        url: https://gitlab.example.com
        projectID: "12345"
        auth:
          SecretRef:
            accessToken:
              name: gitlab-token
              key: token

externalSecrets:
  database:
    refreshInterval: 1h
    secretStoreRef:
      kind: SecretStore
      name: gitlab
    target:
      name: database
    data:
      - secretKey: password
        remoteRef:
          key: DATABASE_PASSWORD
```

These specs are not passed through `tpl`, so ESO templates such as `target.template.data` work unchanged.

## Limitations

- Every namespaced resource is created in the release namespace. Install the chart once per namespace, or use
  `extraObjects` for resources in other namespaces.
- Values in `secrets` are stored in the Helm release. Prefer referencing credentials that already exist in the
  cluster when possible.

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| David Nader | <noreply@sud0.net> | <https://github.com/nadd3r> |

## Source Code

* <https://github.com/external-secrets/external-secrets>
* <https://github.com/nadd3r/helm-charts/tree/main/charts/eso-configs>

## Values

### Common

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| nameOverride | string | `""` | Override the chart name. |
| fullnameOverride | string | `""` | Override the fully qualified app name. |
| commonLabels | object | `{}` | Labels added to every resource (templated). |
| commonAnnotations | object | `{}` | Annotations added to every resource (templated). |
| extraObjects | list | `[]` | Extra Kubernetes manifests to deploy alongside the chart (templated). |

### External Secrets

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| clusterSecretStores | object | `{}` | ClusterSecretStores, as a map of store name to its `spec`. Not templated. |
| secretStores | object | `{}` | SecretStores in the release namespace, as a map of store name to its `spec`. Not templated. |
| externalSecrets | object | `{}` | ExternalSecrets in the release namespace, as a map of ExternalSecret name to its `spec`. Not templated, so ESO `target.template` expressions are passed through unchanged. |
| secrets | object | `{}` | Opaque Secrets in the release namespace, as a map of Secret name to its `stringData`. Useful for store credentials. Not templated. |

----------------------------------------------
Autogenerated from chart metadata using [helm-docs v1.16.1](https://github.com/norwoodj/helm-docs/releases/v1.16.1)
