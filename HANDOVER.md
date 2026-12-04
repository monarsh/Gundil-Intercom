# Handover: Gundil Intercom (repo monarsh/Gundil-Intercom, old name p2p-intercom)

## Project
- Peer-to-peer two-way audio (and video) intercom. Platforms: Android, Windows, Linux x64, Raspberry Pi and Orange Pi (headless node). iOS, macOS and the arm64 desktop app are no longer built or released (last: 1.13.0); their code stays.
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
- **Unreleased on `main` since 1.13.0** (no app code change, only CI, tests and docs):
  - no iOS, macOS or arm64 desktop builds; the next release has 58 files (details below);
  - every CI job on self-hosted runners; last green run 47317040590 (commit aed682c), all 7 build jobs passed;
  - test fix: `packages/intercom_core/test/support/fake_relay.dart` skips sends to a closed client (flaky "StreamSink is closed").
  - The next release would be 1.13.1: bump the version files and add `.github/release/changelog/v1.13.1.md`. Ask first.
- Since 2026-12-03 CI has no `ios`, `macos` and `linux-arm64` jobs, and `server-appimage` builds x86_64 only (no ARM runner). A release has 58 files (63 minus the `.ipa`, the macOS zip, the aarch64 AppImage, the linux-arm64 tar.gz and the update server's aarch64 AppImage). ARM files built on x64 stay: Android APKs, node arm/arm64, gateway and update server for ARM and OpenWrt. The update server still knows the `ios`/`macos` kinds, for old releases.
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
- **Cloud sessions:** the dev machine's `gh` sign-in and SSH key are not there. Check with `gh auth status` and `git push --dry-run`; if either fails, ask the user (for example to run `gh auth login`). The user's runners are on their LAN: a cloud session only sees them through GitHub (`gh run`, `gh api .../actions/runners`).
- Tools on the dev machine: `gh` 2.46.0 (Debian package) is unpacked in `~/.local/bin` and is signed in. Use it to start runs: `gh workflow run build.yml --ref main -f release=vX.Y.Z`. No Dart or Go here: tests run in CI.
- **Self-hosted runners** (repo runners; check with `gh api repos/monarsh/Gundil-Intercom/actions/runners`):
  - `Gundil-PVE Runner 1` and `2` (Linux X64, on the user's Proxmox; the first was `github-runner`, Debian 13 LXC 192.168.70.108, service `actions-runner.service`, user `runner` with passwordless sudo and group `docker`; installed: zip, python3-venv, docker.io).
  - `RnD-PC Runner 1` and `2` (Windows X64, since 2026-12-04; replaced Gundil-PC). They run the windows job. Installed: Git for Windows, Visual Studio with C++, VC++ runtime, Developer Mode, PowerShell 7, Inno Setup 6 (all users), jq, GnuWin32 unzip.
  - Windows job: the runner check runs with `powershell -ExecutionPolicy Bypass`; Git Bash goes first on PATH (else `bash` is WSL's); Flutter is a `git clone` of 3.47.9 in the tool cache (flutter-action's unzip fails on the SDK's long paths).
  - Each runner has its own pub cache (`runner.tool_cache/pub-cache`): two runners on one machine broke each other's builds.
  - Linux X64 jobs on the PVE runners: test, gateway, server-appimage x64, linux, android, node, test-release, release. The release job (and its signing key) runs there.
  - **Every job runs on a self-hosted runner. No GitHub-hosted runner.** Ask the user before using one. CI has no `pull_request` trigger, so a fork's code never runs on these runners.
  - `tool/ci/check_runner.sh` (Linux) and `tool/ci/check_runner.ps1` (Windows) run first and fail the job with a clear message when a tool is missing.
  - The android job installs the SDK (`android-actions/setup-android`, packages `platform-tools`); the node job puts zig in a venv; the linux job installs clang, cmake, pkg-config.
- AppImage builds (`tool/build_appimage.sh`, `gateway/packaging/server/build_appimage.sh`) download the AppImage runtime with `curl --retry 5` and pass `--runtime-file`. Before, appimagetool's own download failed with "status code 618".
- Push from the dev machine: `origin` is SSH (`git@github.com`), key `~/.ssh/git.pem` set in `~/.ssh/config` (mode 600), GitHub host keys in `~/.ssh/known_hosts`.
- CI can fail without a code error: `fvp` "Failed to download" on Windows, or Android sdkmanager. Run `gh run rerun <id> --failed`.

## To do
1. Reinstall the gateway and update server by hand as 1.13.0 (see `.github/release/changelog/v1.13.0.md`), on every platform (OpenWrt, Linux, Windows):
   - update the apps first (apps 1.12.6 and older do not see a 1.13.0 gateway as a gateway); the apps need no reinstall;
   - remove with the 1.12.6 `app-gundil-gateway-uninstall.sh` / `server-gundil-update-server-uninstall.sh` (answer `y`), install with the 1.13.0 `app-gundil-intercom-gateway-deploy.sh` / `server-gundil-intercom-update-server-deploy.sh`, enter the settings again (update server: import the server key);
   - in progress (2026-12-01): the gateway on the Linux box `user@192.168.70.250` was being removed.
2. Test on the Android phone on mobile data:
   - ⋮ More → Check network. Before 1.12.5 it showed "NAT: unknown (no STUN server answered)".
   - Pan & tilt on the Tapo C200C through the gateway. Before 1.12.6 it showed "Connection timed out".
3. If either still fails, read the phone's debug log (`net`, `STUN`, `ptz` lines) to find the cause.

## Rules
- When a build fails, the user allows: fix, push the fix to `main`, rerun, until green. Stop and tell the user when the runner itself needs a tool.
- Use only the self-hosted runners. Ask before using a GitHub-hosted runner.
- Ask before any build or release. The user may want a test build (`-test.N`) first, for a physical test.
- Push only to `main`.
- Never commit the keystore. Never touch the release private key.
- Don't download or run external binaries.
- No model names in commits or code.
- Reply style: always reply in **English** (the user may write in Malay). Simplified Technical English:
  - answer first, then the reason, then the steps;
  - at most 15 lines; one idea per sentence, at most 20 words;
  - active voice; write steps as commands;
  - one word for one meaning;
  - no intro or filler, and don't repeat the question.
