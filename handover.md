# Handover

## Current state
- Version: 0.5.0-beta.4 (`VERSION`, `pubspec.yaml` 0.5.0-beta.4+49, `pubspec.lock`, `packages/intercom_core/pubspec.yaml`, `packages/intercom_core/lib/src/version.dart`).
- Branch: `main`.
- Repository: `monarsh/Gundil-Intercom` (renamed from `monarsh/Gundil-New-Intercom` on 2026-12-10). GitHub redirects the old name.
- Never create a new repository named `Gundil-New-Intercom`: apps 0.4.3 and older update from that name through the redirect.
- The app is a port of the old Gundil Intercom app 1.13.0. Its old repository had the name `monarsh/Gundil-Intercom` before; a read-only copy may be at `/home/user/monarsh/gundil-intercom`.
- Local checks passed: `flutter analyze`, `flutter test`, `dart test` in `packages/intercom_core`.
- CI run 47771267075 (0.2.0) passed on Linux, Windows and Android.
- First release: `v0.4.1` (the user approved). The `v0.4.0` run failed in the release job (`collect_release.sh` was not executable), so no `v0.4.0` release exists.

## Scope
- Included: peer intercom (LAN discovery, saved peers, groups, calls, video calls, encryption, password) and self-update from GitHub.
- Excluded: RTSP camera, Tapo camera, update server, gateway, STUN and UDP hole punching (internet calls), home-key pairing, iOS, macOS, headless node.
- Protocol message types of excluded features stay in `protocol.dart` for wire compatibility. The engine ignores them.

## Platforms and release files
- Release file names: `Gundil_Intercom-<version><suffix>` (user choice). See `tool/collect_release.sh`.
- The files of v0.4.1 were renamed on GitHub, and its `SHA256SUMS.txt` was updated to the new names.
- The app picks its file by suffix: `assetSuffix()` in `packages/intercom_core/lib/src/update/github_update.dart`.
- Linux: AppImage (`tool/build_appimage.sh`), .deb (`tool/build_deb.sh`), tar.gz.
- Android: APK per CPU and universal. minSdk 24 (Android 7, car head units).
- Windows: Inno Setup installer and portable zip.

## Battery saving (0.5.0-beta.2)
- Engine: `intercom_core.dart`. Idle pace by network (`idlePing`, `idleRetry`, `idleAnnounce`, `idleNetworkCheck`).
- Inputs: network kind, power saver (`lowPowerMode`), power source (`PowerSource`: battery, mains, unknown).
- Mains: no saving. Laptop on battery (unknown network): Wi-Fi pace. Power saver: mobile pace, but LAN announcements stay at least at the Wi-Fi pace.
- Power state is read at start, every 30 s, and when Android reports a change (`powerOrNetworkChanged`).
- Android: `GundilApp.kt` (`lowPowerMode`, `powerSource`, receiver for Battery Saver and charger). Desktop: `power_state.dart` (Linux sysfs, Windows GetSystemPowerStatus).

## Power management (0.5.0-beta.4)
- Engine `busy` = conversation, ringing or audio open. `PlatformHooks.setBusy` reports changes.
- Android partial wake lock (`IntercomService.updateWakeLock`): held only while busy, a call is active, or the setting "Keep phone awake" (`PREF_KEEP_AWAKE`, default off) is on.
- Android multicast lock (`GundilApp.applyMulticastLock`): held only while the app is visible (`MainActivity.onStart/onStop`), busy, or "Keep phone awake" is on.
- Engine timers are `_PacedTimer`: idle and saving battery, housekeeping 5 s, retries 10 s, network checks 6–10 s. `_kickTimers` restores the quick pace when a call starts.
- Not tested on a real phone yet. Risk: some phones may miss calls while asleep. Fix for the user: turn on "Keep phone awake".

## Release channels
- Every fix or change is a pre-release `X.Y.Z-beta.N` with tag `vX.Y.Z-beta.N` (user rule).
- Production `X.Y.Z` only when the user asks. Its `releases.md` section concludes all its pre-releases.
- Production copies update from `releases/latest` (production only).
- Pre-release copies read `releases?per_page=30` and take the newest version, pre-release or production.
- `compareVersions` in `github_update.dart` follows Semantic Versioning precedence.
- .deb version of a pre-release: `X.Y.Z~beta.N`. Windows file version: `X.Y.Z` (`MyAppNumVersion`).

## Self-update
- Source: GitHub API `releases/latest` of `GUNDIL_GITHUB_REPO` (default `monarsh/Gundil-Intercom`; CI builds pass `github.repository`).
- Code: `github_update.dart` (client), `update_manager.dart` (schedule), `lib/src/app_updater.dart` (installers), `lib/ui/updates.dart` (UI).
- Installers: Android package installer, Windows silent setup, AppImage file swap, .deb with `pkexec apt-get install`.
- Manual only: Windows portable, tar.gz.
- Check: SHA-256 from `SHA256SUMS.txt` only. The release signature was removed in 0.3.0 (user choice).

## App identity
- Same as the old app: Android id `com.p2pintercom.p2p_intercom`, Linux id, Windows AppId, name "Gundil Intercom".
- Android key: `android/app/gundil-intercom.keystore`, password `gundil-intercom`, alias `gundil`. Committed (user choice, as in Gundil-AutoGate). See `docs/android-signing.md`.
- The old app's key password is lost. On Android the new app cannot install over the old app: export peers, uninstall, install, import.
- Never change the keystore.
- Raise the build number `+N` in `pubspec.yaml` in every release.

## CI
- `.github/workflows/build.yml`. GitHub-hosted runners: the repository is public (rule: public → GitHub-hosted, private → self-hosted).
- Jobs: test, linux (ubuntu-22.04), windows, android, release.
- Publish: run the workflow by hand with input `release: vX.Y.Z-beta.N` (pre-release) or `release: vX.Y.Z` (production). The tag must match `pubspec.yaml`.
- A tag with `-` becomes a GitHub pre-release (not "latest"). A tag without `-` becomes the latest release.
- `.github/workflows/rename-release-files.yml`: renames old `Gundil_New_Intercom-*` files in a published release and fixes its `SHA256SUMS.txt`. Used for v0.4.1.
- Release notes come from the version section in `releases.md` (renamed from `update.md` in 0.5.0-beta.1).

## Open tasks
1. Published: production `v0.4.1`, `v0.4.3`; pre-releases `v0.5.0-beta.1` to `v0.5.0-beta.4`.
   - Export file name (More → Export peers): `gundil-intercom-settings-YYYYMMDD.json` (`lib/ui/backup_dialog.dart`, user choice in 0.5.0-beta.3).
2. Production `v0.5.0`: wait until the user asks.
3. Test on a real Android phone: incoming calls with the screen off (idle sleep, 0.5.0-beta.4), and battery saving (Battery Saver on/off, charger in/out) and a laptop.
4. Test on real devices: phone, tablet, car head unit (Android 7), Windows, Linux Mint/Ubuntu (.deb), AppImage.

No GitHub secrets or variables are needed. The user deleted `GUNDIL_RELEASE_KEY`.

## Rules for the next session
- Read `CLAUDE.md` first. It has the reply style and the workflow.
- For every fix or change, follow `CLAUDE.md`: pre-release version, `releases.md`, this file, commit and push to `main`, publish the pre-release with its tag.
- Flutter 3.47.9 is the pinned toolchain. In a new cloud session, install it to `/opt/sdk/flutter` with `git clone --depth 1 --branch 3.47.9 https://github.com/flutter/flutter.git`.
