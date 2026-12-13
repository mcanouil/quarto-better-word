#!/usr/bin/env bash
# Check that the A4 page defaults agree across the extension and its reference page.
# Run from any directory: bash tests/run.sh [root]
# The optional root is the directory that holds _extensions/ and docs/.
set -euo pipefail

root=${1:-"$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"}
ext="${root}/_extensions/better-word"

# Print the default of a schema key: the first `default:` line after the key.
schema_default() {
  awk -v key="$1:" '$1 == key {found = 1; next} found && $1 == "default:" {print $2; exit}' "${ext}/_schema.yml"
}

# Print the default of a key in the reference table.
reference_default() {
  awk -F'|' -v key="\`$1\`" '{gsub(/ /, "", $2); gsub(/[ `]/, "", $4)} $2 == key {print $4; exit}' "${root}/docs/reference.qmd"
}

failures=0
check() {
  local option=$1 const=$2 expected=$3 file=$4 actual=$5
  if [ "${actual}" != "${expected}" ]; then
    echo "FAIL ${file}: ${option} (${const}) is '${actual}', _extension.yml says '${expected}'" >&2
    failures=$((failures + 1))
  fi
}

for dimension in width height; do
  option="docx-page-${dimension}"
  const="DEFAULT_PAGE_$(echo "${dimension}" | tr '[:lower:]' '[:upper:]')"
  expected=$(awk -v key="${option}:" '$1 == key {gsub(/["\047]/, "", $2); print $2; exit}' "${ext}/_extension.yml")
  if [ -z "${expected}" ]; then
    echo "FAIL ${option}: no default in _extensions/better-word/_extension.yml" >&2
    failures=$((failures + 1))
    continue
  fi
  check "${option}" "${const}" "${expected}" "_extensions/better-word/_schema.yml" "$(schema_default "${option}")"
  check "${option}" "${const}" "${expected}" "_extensions/better-word/landscape-page-size.lua" \
    "$(awk -v key="${const}" '$1 == "local" && $2 == key {print $4; exit}' "${ext}/landscape-page-size.lua")"
  check "${option}" "${const}" "${expected}" "docs/reference.qmd" "$(reference_default "${option}")"
  if [ "${failures}" = 0 ]; then
    echo "ok   ${option} (${expected})"
  fi
done

exit "${failures}"
