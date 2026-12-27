#!/bin/sh
# Builds the trial app from everything: dev/build.sh. The models come from dev/fetch_models.sh.
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
dev/run.sh sh -c 'cd screens && flutter analyze && flutter test && flutter build aar --no-debug --no-profile --target-platform android-arm64' > build/screens.log 2>&1 &
screens=$!
dev/run.sh dev/export_tiger.sh > build/tiger.log 2>&1 || { cat build/tiger.log; exit 1; }
wait $screens || { cat build/screens.log; exit 1; }
dev/run.sh sh -c 'gradle --console=plain -q :app:testReleaseUnitTest :app:assembleRelease' > build/app.log 2>&1 || { cat build/app.log; exit 1; }
ls -l app/build/outputs/apk/release/app-release.apk
