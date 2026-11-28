#!/usr/bin/env bash
# Installs the exact Flutter-pinned NDK; never mutates app dependencies.
set -euo pipefail
NDK_VERSION="28.2.13676358"
SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-/usr/local/lib/android/sdk}}"
SDKMANAGER="$SDK_ROOT/cmdline-tools/latest/bin/sdkmanager"
if [[ ! -x "$SDKMANAGER" ]]; then
  SDKMANAGER="$(command -v sdkmanager)"
fi
for attempt in 1 2 3; do
  if [[ -f "$SDK_ROOT/ndk/$NDK_VERSION/source.properties" ]]; then
    echo "Verified NDK $NDK_VERSION is already installed."
    break
  fi
  rm -rf "$SDK_ROOT/ndk/$NDK_VERSION"
  # yes may exit with SIGPIPE after sdkmanager succeeds, so
  # verify the installed payload instead of the pipeline status.
  yes | "$SDKMANAGER" --sdk_root="$SDK_ROOT" "ndk;$NDK_VERSION" || true
  if [[ -f "$SDK_ROOT/ndk/$NDK_VERSION/source.properties" ]]; then
    echo "Installed NDK $NDK_VERSION."
    break
  fi
  if [[ "$attempt" == 3 ]]; then
    echo "::error::NDK download is broken after 3 attempts"
    exit 1
  fi
  sleep $((attempt * 10))
done

