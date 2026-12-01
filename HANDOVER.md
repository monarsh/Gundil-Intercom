# Handover: Gundil Intercom (repo monarsh/Gundil-Intercom, old name p2p-intercom)

## Project
- Peer-to-peer two-way audio (and video) intercom. Platforms: Android, iOS, Windows, macOS, Linux, Raspberry Pi and Orange Pi.
- Flutter app: `lib/` (UI in `lib/ui/home_page.dart`). Shared Dart core: `packages/intercom_core/`.
- Go programs in `gateway/`:
  - **gundil-intercom-gateway**: an internet relay that runs headless on a router (OpenWrt/LuCI) or a PC. Its web page is `gateway/gwweb/`.
  - **gundil-intercom-update-server** (build tag `updateserver`): hands out app updates to devices. Its web page is `gateway/web/`.
  - Shared code: `webadmin.go` (portal and sign-in) and `selfupdate.go` (install helpers).
- Packaging: `gateway/packaging/` (deploy, install and uninstall scripts, the OpenWrt apk via `mkapk.sh`, LuCI) and `packaging/server/`.
- CI: `.github/workflows/build.yml`. Inputs:
  - `release: vX.Y.Z` makes a release and deletes the old test pre-releases;
  - `test` makes a pre-release `vX.Y.Z-test.N` whose files start with `app-` or `server-`.
- Release notes: `.github/release/notes.md` and `.github/release/changelog/vX.Y.Z.md`.

## State
- Released and verified: 1.12.0 to 1.13.0. **1.13.0 is Latest.**
- **1.13.0** (2026-12-01, run 46574894669, 63 files). It renames:
  - gundil gateway → **gundil-intercom-gateway** (files, UCI config `gundil-intercom-gateway`, Windows service GundilIntercomGateway, platform id `gundil-intercom-gateway`);
  - gundil update server → **gundil-intercom-update-server** (files, UCI config and system user `gundil-intercom-update-server`, Windows service GundilIntercomUpdateServer).
  - No migration: users uninstall with the 1.12.6 scripts, install 1.13.0, and import the server key again.
  - The app still accepts the old platform id `gundil-gateway` (`models.dart`).
  - Kept on purpose: the hkdf label `gundil-update/v1`, temp-dir names, the nostr subscription id, signed test data, old changelogs.
- **1.12.6**: pan & tilt through a gateway works. The camera's ONVIF XAddr has its LAN IP; `onvif.dart` `_xaddr` now uses the host and port the app reaches. The update server can install new versions of itself automatically (web page checkbox, `self-update.json`; checks every 6 h when on).
- **1.12.5**: STUN retry on a new UDP socket when no server answers (`internet_service.dart`, `gateway/mux_holder.go`). The debug log tells why each STUN server failed.
- Version files for the next release: `pubspec.yaml` (now 1.13.0+38), `packages/intercom_core/pubspec.yaml`, `version.dart`, and the `pubspec.lock` entry. Changelog: `.github/release/changelog/vX.Y.Z.md`.
- The secret `GUNDIL_UPDATE_SERVER` is set in the repo.
- Tools on the dev machine: `gh` 2.46.0 (Debian package) is unpacked in `~/.local/bin` and is signed in. Use it to start runs: `gh workflow run build.yml --ref main -f release=vX.Y.Z`. No Dart or Go here: tests run in CI.
- Self-hosted runner `github-runner` (Linux X64, the user's machine) runs the Linux x64 jobs: test, gateway, server-appimage x64, linux, android, node, test-release, release. Pull requests still use GitHub runners (public repo). `tool/ci/check_runner.sh` fails a job with a clear message when sudo, Docker or a command is missing. Jobs queue on the one runner, so a run can take longer.
- CI can fail without a code error: no macOS runner ("not acquired by Runner"), `fvp` "Failed to download" on Windows, AppImage runtime download status 618, or Android sdkmanager. Run `gh run rerun <id> --failed`.

## To do
1. Reinstall the gateway and update server by hand as 1.13.0 (see `.github/release/changelog/v1.13.0.md`).
2. Test on the Android phone on mobile data:
   - ⋮ More → Check network. Before 1.12.5 it showed "NAT: unknown (no STUN server answered)".
   - Pan & tilt on the Tapo C200C through the gateway. Before 1.12.6 it showed "Connection timed out".
3. If either still fails, read the phone's debug log (`net`, `STUN`, `ptz` lines) to find the cause.
4. Optional: make CI download the AppImage runtime with retries.

## Rules
- Ask before any build or release. The user may want a test build (`-test.N`) first, for a physical test.
- Push only to `main`.
- Never commit the keystore. Never touch the release private key.
- Don't download or run external binaries.
- No model names in commits or code.
- Reply style (Simplified Technical English; Malay or English):
  - answer first, then the reason, then the steps;
  - at most 15 lines; one idea per sentence, at most 20 words;
  - active voice; write steps as commands;
  - one word for one meaning;
  - no intro or filler, and don't repeat the question.
