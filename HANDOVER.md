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
- Released and verified: 1.12.0 to 1.12.5.
- **1.12.5 is released** (2026-11-30, run 46445699183, 63 files, same file names as 1.12.4). It adds:
  - STUN retry: when no STUN server answers, the app, gateway and update server ask again on a new UDP socket (`internet_service.dart`, `gateway/mux_holder.go`);
  - the debug log tells why each STUN server failed: name lookup, packets not sent, or no answer.
- 1.12.4 added: Export peers and Export cameras as two files; update server **Versions → Automatic**.
- Version files for the next release: `pubspec.yaml` (now 1.12.5+36), `packages/intercom_core/pubspec.yaml`, `version.dart`, and the `pubspec.lock` entry. Changelog: `.github/release/changelog/vX.Y.Z.md`.
- The secret `GUNDIL_UPDATE_SERVER` is set in the repo.
- Tools on the dev machine: `gh` 2.46.0 (Debian package) is unpacked in `~/.local/bin` and is signed in. Use it to start runs: `gh workflow run build.yml --ref main -f release=vX.Y.Z`. No Dart or Go here: tests run in CI.
- CI can fail without a code error: no macOS runner ("not acquired by Runner"), or `fvp` "Failed to download" on Windows. Run `gh run rerun <id> --failed`.

## To do
1. Test 1.12.5 on the Android phone on mobile data: ⋮ More → Check network. Before, it showed "NAT: unknown (no STUN server answered)".
2. If STUN still fails, read the phone's debug log (`net` and `STUN` lines) to find the cause.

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
