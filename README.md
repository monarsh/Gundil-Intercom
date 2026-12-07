# Gundil Intercom (new)

Peer-to-peer two-way audio (and video) intercom for the local network or a VPN.
Flutter app, based on [Gundil-Intercom](https://github.com/monarsh/Gundil-Intercom),
with only the peer intercom and self-update from GitHub.

## Platforms

| Platform | Release file |
|---|---|
| Linux x86_64, any distribution | `…-linux-x86_64.AppImage` |
| Debian, Ubuntu, Linux Mint | `…-linux-amd64.deb` |
| Linux x86_64 (plain folder) | `…-linux-x64.tar.gz` |
| Android phone, tablet, car head unit (Android 7.0 or later) | `…-android-arm64-v8a.apk`, `…-android-armeabi-v7a.apk`, `…-android-x86_64.apk` |
| Android, any CPU (universal) | `…-android-universal.apk` |
| Windows 10/11 x64 | `…-windows-x64-setup.exe`, `…-windows-x64-portable.zip` |

Car head units are often `armeabi-v7a`. If unsure, use the universal APK.

## Features

- Peers on the same Wi-Fi/LAN find each other (UDP broadcast).
- Add peers by IP address or host name (VPN such as Tailscale or WireGuard).
- Two-way calls with one peer, everyone, or a group. Video calls with the device camera.
- Encrypted links. Optional intercom password.
- Self-update from the GitHub releases of this repository
  (More → Updates). Files are checked with `SHA256SUMS.txt`
  and, when the build has a release key, its signature.

Not included: RTSP and Tapo cameras, the update server, the gateway,
internet calls (STUN and UDP hole punching).

## Build

```sh
flutter pub get
flutter test && (cd packages/intercom_core && dart test)
flutter build linux --release && tool/build_appimage.sh && tool/build_deb.sh
flutter build apk --release --split-per-abi && flutter build apk --release
flutter build windows --release   # on Windows
```

CI (`.github/workflows/build.yml`) builds every platform on GitHub-hosted runners.
To publish a release, run the workflow by hand with `release: vX.Y.Z`.

Repository secrets and variables:

| Name | Kind | Use |
|---|---|---|
| `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | secrets | Android signing (`docs/android-signing.md`) |
| `GUNDIL_RELEASE_SIGNING_KEY` | secret | Signs `SHA256SUMS.txt` (`tool/make_release_key.sh`) |
| `GUNDIL_RELEASE_KEY` | variable | Public key built into the apps |

Release notes: `update.md`. Handover: `handover.md`.
