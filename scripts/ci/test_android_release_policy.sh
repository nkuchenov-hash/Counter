#!/usr/bin/env bash
set -euo pipefail
policy="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/android_release_policy.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q
git config user.email ci@example.invalid
git config user.name "CI test"
mkdir -p lib/features android test
printf 'initial\n' > lib/features/view.dart
git add .
git commit -qm base
base="$(git rev-parse HEAD)"
check() {
  local expected="$1"
  shift
  local actual
  actual="$(bash "$policy" "$@")"
  [[ "$actual" == "$expected" ]] || {
    echo "Expected $expected; got $actual for $*" >&2
    exit 1
  }
}
printf 'updated\n' > lib/features/view.dart
git add .
git commit -qm dart
check false pull_request "$base"
check true push "$base"
check true workflow_dispatch "$base"
check true pull_request not-a-sha
check true pull_request 0000000000000000000000000000000000000000
printf 'native\n' > android/build.gradle
git add .
git commit -qm native
check true pull_request "$base"
git reset --hard -q "$base"
printf 'dependency\n' > pubspec.yaml
git add .
git commit -qm dependency
check true pull_request "$base"
git reset --hard -q "$base"
mkdir -p .github/workflows
printf 'workflow\n' > .github/workflows/android-apk-build.yml
git add .
git commit -qm workflow
check true pull_request "$base"
git reset --hard -q "$base"
printf 'binary\n' > lib/features/asset.bin
git add .
git commit -qm asset
check true pull_request "$base"
echo "Android release policy: all cases passed"
