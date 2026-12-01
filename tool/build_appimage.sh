#!/usr/bin/env bash
# Packages the Linux desktop app as a single-file AppImage.
#
#   flutter build linux --release
#   tool/build_appimage.sh               # -> build/GundilIntercom-<ver>-<arch>.AppImage
#   tool/build_appimage.sh --appdir-only # only assemble build/appimage/GundilIntercom.AppDir
#
# Works for x86_64 and aarch64 (Raspberry Pi 4/5, 64-bit OS). Downloads
# appimagetool on first use (set APPIMAGETOOL=/path/to/appimagetool to use
# your own). The AppImage uses the system's GTK 3 (present on practically
# every Linux desktop) and its sound system (PipeWire, PulseAudio or ALSA).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APPDIR_ONLY=0
[ "${1:-}" = "--appdir-only" ] && APPDIR_ONLY=1

case "$(uname -m)" in
  x86_64)        ARCH=x86_64;  FLUTTER_ARCH=x64 ;;
  aarch64|arm64) ARCH=aarch64; FLUTTER_ARCH=arm64 ;;
  *) echo "unsupported architecture $(uname -m)" >&2; exit 2 ;;
esac

BUNDLE="$ROOT/build/linux/$FLUTTER_ARCH/release/bundle"
if [ ! -x "$BUNDLE/gundil_intercom" ]; then
  echo "Build the app first: flutter build linux --release" >&2
  exit 1
fi
VERSION="$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' "$ROOT/pubspec.yaml")"

APPDIR="$ROOT/build/appimage/GundilIntercom.AppDir"
rm -rf "$APPDIR"
mkdir -p "$APPDIR/usr/share/applications"

# The Flutter bundle finds its libraries via $ORIGIN/lib, so copy it as is.
cp -a "$BUNDLE/." "$APPDIR/"
# Named after the application id, so docks match the window to it (and to
# its icon). The app also installs it for the user on first start
# (linux/runner/desktop_integration.cc), since an AppImage isn't installed.
DESKTOP=com.p2pintercom.p2p_intercom.desktop
cp "$ROOT/linux/packaging/$DESKTOP" "$APPDIR/"
cp "$ROOT/linux/packaging/$DESKTOP" "$APPDIR/usr/share/applications/"
cp "$ROOT/linux/packaging/icons/gundil-intercom-256.png" "$APPDIR/gundil-intercom.png"
for f in "$ROOT"/linux/packaging/icons/gundil-intercom-*.png; do
  size="$(basename "$f" .png)"; size="${size##*-}"
  mkdir -p "$APPDIR/usr/share/icons/hicolor/${size}x${size}/apps"
  cp "$f" "$APPDIR/usr/share/icons/hicolor/${size}x${size}/apps/gundil-intercom.png"
done
ln -sf gundil-intercom.png "$APPDIR/.DirIcon"

cat > "$APPDIR/AppRun" <<'RUN'
#!/bin/sh
HERE="$(dirname "$(readlink -f "$0")")"
exec "$HERE/gundil_intercom" "$@"
RUN
chmod +x "$APPDIR/AppRun"
echo "==> AppDir: $APPDIR"
[ "$APPDIR_ONLY" = 1 ] && exit 0

TOOL="${APPIMAGETOOL:-$ROOT/build/appimage/appimagetool-$ARCH.AppImage}"
if [ ! -x "$TOOL" ]; then
  echo "==> Downloading appimagetool ($ARCH)"
  curl -fsSL --retry 5 --retry-all-errors --retry-delay 5 -o "$TOOL" \
    "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-$ARCH.AppImage"
  chmod +x "$TOOL"
fi

# The AppImage runtime, fetched here with retries: appimagetool's own
# download fails now and then (e.g. "status code 618" in CI).
RUNTIME="${APPIMAGE_RUNTIME:-$ROOT/build/appimage/runtime-$ARCH}"
if [ ! -s "$RUNTIME" ]; then
  echo "==> Downloading the AppImage runtime ($ARCH)"
  curl -fsSL --retry 5 --retry-all-errors --retry-delay 5 -o "$RUNTIME" \
    "https://github.com/AppImage/type2-runtime/releases/download/continuous/runtime-$ARCH"
fi

OUT="$ROOT/build/GundilIntercom-$VERSION-$ARCH.AppImage"
# APPIMAGE_EXTRACT_AND_RUN: works without FUSE (CI, containers).
APPIMAGE_EXTRACT_AND_RUN=1 ARCH="$ARCH" "$TOOL" --no-appstream --runtime-file "$RUNTIME" "$APPDIR" "$OUT"
echo "==> $OUT"
