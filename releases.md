# Release Notes

Versions follow Semantic Versioning: MAJOR.MINOR.PATCH.
- MAJOR: breaking change.
- MINOR: new feature, no break.
- PATCH: fix, no new feature.

Every fix or change is first published as a pre-release: `X.Y.Z-beta.N`, with
the tag `vX.Y.Z-beta.N`. When the user asks, the production release `X.Y.Z`
is published. Its section concludes all changes of its pre-releases.

The CI release job copies the section of the released version into the GitHub release.

## 0.5.0-beta.4 — 2026-12-12
- Android: the phone now sleeps between calls. The app keeps the CPU awake only while a call rings or is on. A packet from a peer wakes the phone.
- Android: new setting "Keep phone awake" (needs "Run in background", default off). Turn it on if calls are missed with the screen off.
- Android: LAN discovery packets are received only while the app is on screen or in a call. Hidden and idle, the app still announces itself, so peers find it.
- Idle and saving battery, the periodic work runs less often: housekeeping every 5 s (was 1 s), offline peer retries every 10 s (was 5 s), network checks every 6–10 s (was 2 s).
- A call returns to the quick pace at once.

## 0.5.0-beta.3 — 2026-12-12
- More → Export peers: the file name is now `gundil-intercom-settings-YYYYMMDD.json`.

## 0.5.0-beta.2 — 2026-12-12
- Android: follow Battery Saver. While it is on, idle links use the slow mobile-data pace, also on Wi-Fi.
- Android: react at once when Battery Saver changes or the charger is plugged in or out.
- On mains power (charging, a car head unit, a desktop PC) the app saves nothing: quickest discovery and reconnects.
- Laptops (Linux, Windows): on battery, save as on Wi-Fi (keep-alive every 15 s while idle).
- Windows battery saver and the Linux "Power saver" mode use the slow pace.
- Read the power state every 30 s, not only after a network change.
- While idle and saving, check the network every 6 s (Wi-Fi) or 10 s (mobile data), not every 2 s.
- More → This device shows the battery saving.

## 0.5.0-beta.1 — 2026-12-11
- Publish every fix or change as a pre-release (`X.Y.Z-beta.N`, tag `vX.Y.Z-beta.N`). Production releases come only when the user asks.
- Self-update: a production copy gets production releases only. A pre-release copy also gets newer pre-releases.
- Compare pre-release versions by Semantic Versioning (`beta.2` is newer than `beta.1`, both are older than the release).
- Linux .deb: a pre-release has the package version `X.Y.Z~beta.N`, so apt sorts it before `X.Y.Z`.
- Windows setup: the file version uses only the numbers `X.Y.Z`.
- Release notes move from `update.md` to `releases.md`.
- The repository is renamed to `monarsh/Gundil-Intercom`. Self-update uses the new name. Apps 0.4.3 and older still find updates: GitHub redirects the old name.

## 0.4.3 — 2026-12-09
- Name all release files `Gundil_Intercom-<version><suffix>`: Linux and Windows files too.
- The Linux and Windows files of release v0.4.1 were renamed the same way.

## 0.4.2 — 2026-12-09
- Name the Android APKs `Gundil_Intercom-<version>-android-<cpu>.apk`. The other release files keep `Gundil_New_Intercom-`.
- The APKs of release v0.4.1 were renamed the same way.

## 0.4.1 — 2026-12-08
- Fix the release job: make `tool/collect_release.sh` executable.
- First GitHub release.

## 0.4.0 — 2026-12-07
- Sign Android builds with a new key committed in the repository (`android/app/gundil-intercom.keystore`).
- Remove the Android signing secrets from the workflow.
- The app no longer installs over the old Gundil Intercom app. Export the peers, uninstall the old app, install this app, import the peers.

## 0.3.0 — 2026-12-07
- Remove the release signature (`GUNDIL_RELEASE_KEY`, `GUNDIL_RELEASE_SIGNING_KEY`, `SHA256SUMS.txt.sig`).
- Self-update checks the SHA-256 of each file in `SHA256SUMS.txt` only.
- Remove `tool/sign_release.sh` and `tool/make_release_key.sh`.

## 0.2.0 — 2026-12-07
- Add the Flutter app, ported from Gundil-Intercom 1.13.0.
- Keep the peer intercom: LAN discovery, saved peers by IP or host name, groups, calls, video calls, encryption, password.
- Add self-update from GitHub releases. Check SHA256SUMS.txt and its signature.
- Add the "Install automatically" update setting. Default: off.
- Add the Debian package (Debian, Ubuntu, Linux Mint). It updates itself with pkexec and apt-get.
- Keep the AppImage, tar.gz, Windows setup, Windows portable zip, and Android APKs (per CPU and universal).
- Set Android minimum to 7.0 (API 24) for car head units. Do not require a touchscreen, microphone or telephony.
- Keep the old app id and Android version code sequence (0.2.0 = 39). The app installs over the old Gundil Intercom app with the same signing key.
- Remove RTSP and Tapo cameras, the update server client, the gateway, internet calls, STUN, UDP hole punching and home-key pairing.
- Remove iOS, macOS and the headless node.
- Build every platform on GitHub-hosted runners.

## 0.1.0 — 2026-12-07
- Add project rules in `CLAUDE.md`.
- Add `VERSION` file.
- Add `update.md` for release notes.
- Add `handover.md` for session handover.
