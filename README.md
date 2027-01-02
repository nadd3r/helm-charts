# Helm Charts

[![Release Helm Charts](https://github.com/nadd3r/helm-charts/actions/workflows/release-charts.yaml/badge.svg)](https://github.com/nadd3r/helm-charts/actions/workflows/release-charts.yaml)

A collection of [Helm](https://helm.sh) charts for self-hosted applications and Kubernetes tooling.

## Usage

[Helm](https://helm.sh) must be installed to use the charts. Please refer to Helm's
[documentation](https://helm.sh/docs/) to get started.

The charts are published as OCI artifacts to the GitHub Container Registry, so there is no `helm repo add` step.
Install a chart directly from the registry:

```console
helm install <release-name> oci://ghcr.io/nadd3r/helm-charts/<chart> --version <version>
```

To see a chart's default values:

```console
helm show values oci://ghcr.io/nadd3r/helm-charts/<chart>
```

OCI registries require Helm 3.8 or later.

### Verifying Signatures

Every chart release is signed with [Cosign](https://docs.sigstore.dev/cosign/) keyless signing from the release
workflow:

```console
cosign verify ghcr.io/nadd3r/helm-charts/<chart>:<version> \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity https://github.com/nadd3r/helm-charts/.github/workflows/release-charts.yaml@refs/heads/main
```

## Charts

| Chart                                         | Description                                                            |
| --------------------------------------------- | ---------------------------------------------------------------------- |
| [cloudflare-tunnel](charts/cloudflare-tunnel) | Connects cluster services to Cloudflare through a Cloudflare Tunnel.   |
| [eso-configs](charts/eso-configs)             | Stores, ExternalSecrets and Secrets for the External Secrets Operator. |
| [external-services](charts/external-services) | Operator that exposes servers outside the cluster, with health checks. |
| [immich](charts/immich)                       | Immich, a self-hosted photo and video management solution.             |
| [kanbn](charts/kanbn)                         | Kan, an open-source project management tool and Trello alternative.    |
| [mealie](charts/mealie)                       | Mealie, a self-hosted recipe manager and meal planner.                 |
| [searxng](charts/searxng)                     | SearXNG, a privacy-respecting metasearch engine.                       |
| [sillytavern](charts/sillytavern)             | SillyTavern, a local interface for text generation LLMs.               |

Each chart's README lists its prerequisites, configuration examples, upgrade notes and every value.

## AI Disclosure

The charts in this repository were created with the assistance of AI. Every change is reviewed by a human before
it is published.

## Contributing

Bug reports are welcome through the [issue tracker](https://github.com/nadd3r/helm-charts/issues/new/choose).
See [CONTRIBUTING.md](CONTRIBUTING.md) for the chart standards, development setup and release process.
