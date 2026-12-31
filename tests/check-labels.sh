#!/usr/bin/env bash
# Render a Word page and check the labels of its title block, in English,
# in French and with labels that the document sets.
# Run from any directory: bash tests/check-labels.sh
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work=$(mktemp -d)
trap 'rm -rf "${work}"' EXIT
cp -R "${root}/_extensions" "${work}/"
cd "${work}"

failures=0

# check <name> <extra front matter> <expected line>...
check() {
  local name=$1 extra=$2 text line
  shift 2
  printf -- '---\ntitle: T\ndate: 2026-12-31\ndate-modified: 2026-12-31\ndoi: 10.1/x\nkeywords: [a]\n%b\nformat: better-word-docx\n---\n\ntext\n' \
    "${extra}" >"${name}.qmd"
  quarto render "${name}.qmd" >"${name}.log" 2>&1 || {
    cat "${name}.log" >&2
    exit 1
  }
  # One line for each paragraph of the document.
  text=$(unzip -p "${name}.docx" word/document.xml |
    perl -0777 -ne 'for (/<w:p[ >].*?<\/w:p>/sg) { print join("", /<w:t(?: [^>]*)?>([^<]*)<\/w:t>/g), "\n" }')
  for line in "$@"; do
    if ! grep -qxF "${line}" <<<"${text}"; then
      echo "FAIL ${name}: no line '${line}'." >&2
      failures=$((failures + 1))
    fi
  done
}

check english 'lang: en' \
  'Published: 2026-12-31' 'Modified: 2026-12-31' 'Doi: 10.1/x' 'Keywords: a'
check french 'lang: fr' \
  'Date de publication: 2026-12-31' 'Modifié: 2026-12-31' 'Doi: 10.1/x' 'Mots clés: a'
check custom 'published-title: Issued\nlanguage:\n  title-block-modified: Revised' \
  'Issued: 2026-12-31' 'Revised: 2026-12-31'

if [ "${failures}" -eq 0 ]; then
  echo "OK: the title block has its labels."
fi
exit "${failures}"
