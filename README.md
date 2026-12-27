# AIO Home

An Android launcher with a plush tiger: a tap on the microphone starts a conversation with it, in Dutch or English. Hearing, answering and speaking happen on the phone, and the app has no internet permission. It is made to look like a part of [AIO](https://github.com/SchotjeChrisman/aio); the tiger comes from [Avatar](https://github.com/SchotjeChrisman/avatar).

**Status: a trial.** `trial/` is a throwaway app that finds out whether Godot (the tiger), Flutter (search and the app list) and the models run well enough together on a Pixel 9. [DESIGN.md](DESIGN.md) holds the plan and what the trial has to show. Keep another launcher installed.

- Swipe down: search in apps and contacts. Swipe up from the bottom: all apps.
- Hold an app to place it in the three rows on the home screen, or on another app to make a folder.
- "Trial" at the top right measures the phone and gives results to copy.

## Install

Add `https://github.com/SchotjeChrisman/aio-home` to [Obtainium](https://github.com/ImranR98/Obtainium). There is always one release, the newest build of `main`, about 1.5 GB because the models are inside. It needs Android 13 or later on a 64-bit ARM phone, and about 3 GB of free space.

## Build

On Linux with podman, Flutter 3.47.1 in `~/flutter` and the Android SDK (platform 36, NDK 28.2.13676358) in `~/Android/sdk`, or where `FLUTTER_ROOT` and `ANDROID_HOME` point:

```sh
podman build -t aio-home-dev trial/dev
trial/dev/fetch_models.sh   # about 1.3 GB, checked against fixed checksums
trial/dev/build.sh          # tests and builds; the app lands in trial/app/build/outputs/apk/release
```

The first build makes a signing key of its own, `trial/dev/trial.keystore`. A phone only takes an update that is signed with the same key as the app it has.

## Made by others

The app contains models, programs and a font of others, listed in [THIRD_PARTY.md](trial/licences/THIRD_PARTY.md). The use restrictions of the voice's licence apply to everyone who uses or passes on the app.
