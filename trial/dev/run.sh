#!/bin/sh
# Runs a command in the Android container, on this folder. Flutter and the
# Android SDK are borrowed: what the container writes in them is thrown away.
set -eu
cd "$(dirname "$0")/.."
exec podman run --rm --init --memory 12g --env RELEASE_NUMBER -v "$PWD":/work \
	-v "${FLUTTER_ROOT:-$HOME/flutter}":/opt/flutter:O -v "${ANDROID_HOME:-$HOME/Android/sdk}":/opt/sdk:O \
	-w /work aio-home-dev "$@"
