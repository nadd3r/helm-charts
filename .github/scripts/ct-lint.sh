#!/usr/bin/env bash
#
# Runs `ct lint` (including its version-increment check) on the charts that
# changed against the target branch, ignoring charts whose only changes are in
# their generated README.md. Regenerating READMEs (for example after a
# helm-docs upgrade) changes no chart behaviour, so it must not force a
# version bump.
#
# Usage: ct-lint.sh
#
# Requires: git, ct (chart-testing)

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

remote="$(yq eval '.remote // "origin"' ct.yaml 2>/dev/null || echo origin)"
target="$(yq eval '.["target-branch"] // "main"' ct.yaml 2>/dev/null || echo main)"
base="$(git merge-base "${remote}/${target}" HEAD)"

mapfile -t charts < <(
  git diff --name-only "$base" -- charts/ \
    | grep -Ev '^charts/[^/]+/README\.md$' \
    | awk -F/ 'NF>=3 {print $1"/"$2}' \
    | sort -u \
    | while read -r dir; do [[ -f "${dir}/Chart.yaml" ]] && echo "$dir"; done
)

if [[ "${#charts[@]}" -eq 0 ]]; then
  echo "No charts changed (ignoring generated READMEs). Nothing to lint."
  exit 0
fi

echo "Linting changed charts: ${charts[*]}"
ct lint --config ct.yaml --charts "$(IFS=,; echo "${charts[*]}")"
