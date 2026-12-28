#!/bin/sh
# Lets Godot check and export the tiger, and keeps only its files: Godot itself comes from Maven.
set -eu
cd "$(dirname "$0")/../godot"
key=../dev/trial.keystore
[ -f "$key" ] || keytool -genkeypair -keystore "$key" -storepass android -keypass android -alias trial \
	-keyalg RSA -keysize 2048 -validity 10000 -dname "CN=AIO Home trial" 2>/dev/null
mkdir -p /root/.config/godot
cat > /root/.config/godot/editor_settings-4.8.tres <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "/usr/lib/jvm/default-java"
export/android/android_sdk_path = "/opt/android"
SETTINGS
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$PWD/$key" GODOT_ANDROID_KEYSTORE_RELEASE_USER=trial \
	GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
godot --headless --import >/dev/null 2>&1
timeout 60 godot --headless --script res://check/touch_check.gd
log=$(godot --headless --export-release Android 2>&1) || { echo "$log"; exit 1; }
if echo "$log" | grep -E 'ERROR|WARNING'; then exit 1; fi
rm -rf ../.cache/tiger
mkdir -p ../.cache/tiger
unzip -q ../.cache/tiger.apk 'assets/*' -d ../.cache/tiger
rm ../.cache/tiger.apk
# Speeds up the start of an app that Godot made; this app makes its own.
rm -r ../.cache/tiger/assets/dexopt
du -sh ../.cache/tiger
