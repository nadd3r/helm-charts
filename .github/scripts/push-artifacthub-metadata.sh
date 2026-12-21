#!/usr/bin/env bash
#
# Pushes each chart's Artifact Hub repository metadata file
# (.artifacthub/<chart>/artifacthub-repo.yml) to the chart's OCI repository
# under the special `artifacthub.io` tag, where Artifact Hub reads it:
# https://artifacthub.io/docs/topics/repositories/helm-charts/
#
# With both SHAs, pushes only the metadata files added or changed between
# them. Without them (or when BEFORE is the all-zero SHA GitHub sends on a
# branch's first push), pushes every chart's metadata file.
#
# Files that still contain an <ARTIFACTHUB_...> placeholder are skipped.
#
# Usage: push-artifacthub-metadata.sh <oci-repo> [<before-sha> <after-sha>]
#   <oci-repo>  registry and namespace without a scheme, e.g. ghcr.io/nadd3r/helm-charts
#
# Requires: git, oras (already logged in to the registry)

set -euo pipefail

OCI_REPO="${1:?usage: push-artifacthub-metadata.sh <oci-repo> [<before-sha> <after-sha>]}"
BEFORE="${2:-}"
AFTER="${3:-}"

METADATA_DIR=".artifacthub"
METADATA_FILE="artifacthub-repo.yml"
CONFIG_MEDIA_TYPE="application/vnd.cncf.artifacthub.config.v1+yaml"
LAYER_MEDIA_TYPE="application/vnd.cncf.artifacthub.repository-metadata.layer.v1.yaml"

cd "$(git rev-parse --show-toplevel)"

if [[ -n "$BEFORE" && -n "$AFTER" && "$BEFORE" != "0000000000000000000000000000000000000000" ]]; then
  mapfile -t FILES < <(
    git diff --name-only --diff-filter=AMR "$BEFORE" "$AFTER" -- "${METADATA_DIR}/*/${METADATA_FILE}" | sort
  )
else
  mapfile -t FILES < <(
    find "$METADATA_DIR" -mindepth 2 -maxdepth 2 -name "$METADATA_FILE" | sort
  )
fi

if [[ "${#FILES[@]}" -eq 0 ]]; then
  echo "No Artifact Hub metadata files changed. Nothing to push."
  exit 0
fi

PUSHED=()
SKIPPED=()
FAILED=0

for file in "${FILES[@]}"; do
  [[ -z "$file" ]] && continue

  dir="$(dirname "$file")"
  chart="$(basename "$dir")"

  if [[ ! -f "charts/${chart}/Chart.yaml" ]]; then
    echo "::error file=${file}::No chart at charts/${chart}. The folder name must match the chart name."
    FAILED=1
    continue
  fi

  if grep -q '<ARTIFACTHUB_' "$file"; then
    echo "::warning file=${file}::Skipping '${chart}': the file still contains an <ARTIFACTHUB_...> placeholder."
    SKIPPED+=("$chart")
    continue
  fi

  ref="${OCI_REPO}/${chart}:artifacthub.io"
  echo "Pushing ${file} to ${ref}"
  # Run from the chart's folder so the layer is titled artifacthub-repo.yml
  # rather than its path in this repository.
  if (cd "$dir" && oras push "$ref" \
    --config "/dev/null:${CONFIG_MEDIA_TYPE}" \
    "${METADATA_FILE}:${LAYER_MEDIA_TYPE}"); then
    PUSHED+=("$chart")
  else
    echo "::error file=${file}::Failed to push ${ref}"
    FAILED=1
  fi
done

if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    echo "### Artifact Hub metadata"
    echo
    for chart in "${PUSHED[@]}"; do
      echo "- Pushed \`${chart}\` to \`${OCI_REPO}/${chart}:artifacthub.io\`"
    done
    for chart in "${SKIPPED[@]}"; do
      echo "- Skipped \`${chart}\`: the file still contains a placeholder"
    done
  } >> "$GITHUB_STEP_SUMMARY"
fi

exit "$FAILED"
