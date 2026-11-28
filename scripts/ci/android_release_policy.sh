#!/usr/bin/env bash
# A source-only PR must pass all checks, but the trusted main tree is the
# only place it needs a real APK. Native/build changes keep the PR compile.
set -euo pipefail
event="${1:?event required}"
base="${2:-}"
head="${3:-HEAD}"
if [[ "$event" != pull_request ]]; then
  printf 'true\n'
  exit 0
fi
# Fail closed: uncertain diffs always require a compile.
if [[ ! "$base" =~ ^[0-9a-f]{40}$ ]] || ! git cat-file -e "$base^{commit}" 2>/dev/null; then
  printf 'true\n'
  exit 0
fi
changes="$(mktemp)"
trap 'rm -f "$changes"' EXIT
if ! git diff --name-only -z "$base" "$head" > "$changes"; then
  printf 'true\n'
  exit 0
fi
while IFS= read -r -d '' path; do
  case "$path" in
    lib/*.dart|test/*.dart|docs/*|CHANGELOG.md|README.md) ;;
    *) printf 'true\n'; exit 0 ;;
  esac
done < "$changes"
printf 'false\n'
