#!/usr/bin/env bash
#
# Lints and unit tests Helm charts.
#
# Each chart is linted with `helm lint --strict` once per values file in its
# ci/ directory (or once with its default values if it has none), then its
# helm-unittest suites in tests/ are run.
#
# Usage: test-charts.sh [chart-dir...]   (defaults to every chart in charts/)
#
# Requires: helm, untt (helm-unittest)

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

if [[ "$#" -gt 0 ]]; then
    charts=("$@")
else
    charts=(charts/*/)
fi

status=0
for chart in "${charts[@]}"; do
    chart="${chart%/}"
    [[ -f "${chart}/Chart.yaml" ]] || continue
    echo "==> ${chart}"

    shopt -s nullglob
    values_files=("${chart}"/ci/*-values.yaml)
    shopt -u nullglob

    if [[ "${#values_files[@]}" -eq 0 ]]; then
        helm lint --strict "${chart}" || status=1
    else
        for values in "${values_files[@]}"; do
            helm lint --strict "${chart}" -f "${values}" || status=1
        done
    fi

    if [[ -d "${chart}/tests" ]]; then
        untt --strict "${chart}" || status=1
    fi
done

exit "${status}"
