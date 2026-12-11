#!/usr/bin/env bash
# Packages the Linux desktop app as a .deb for Debian, Ubuntu and Linux
# Mint (x86_64 / amd64).
#
#   flutter build linux --release
#   tool/build_deb.sh            # -> build/gundil-intercom_<ver>_amd64.deb
#
# Installs the Flutter bundle to /opt/gundil-intercom, a launcher in
# /usr/bin, the menu entry and the icons. The file .installed-by-deb next to
# the program tells the app's self-update to install new .deb files.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
case "$(uname -m)" in
  x86_64) DEB_ARCH=amd64; FLUTTER_ARCH=x64 ;;
  *) echo "only x86_64 is packaged" >&2; exit 2 ;;
esac

BUNDLE="$ROOT/build/linux/$FLUTTER_ARCH/release/bundle"
if [ ! -x "$BUNDLE/gundil_intercom" ]; then
  echo "Build the app first: flutter build linux --release" >&2
  exit 1
fi
VERSION="$(sed -n 's/^version: *\([^+ ]*\).*/\1/p' "$ROOT/pubspec.yaml")"
# Debian sorts "~" before everything: 0.5.0~beta.1 < 0.5.0 (a pre-release is
# older than its release).
VERSION="${VERSION/-/\~}"
PKG=gundil-intercom
DESKTOP=com.p2pintercom.p2p_intercom.desktop

STAGE="$ROOT/build/deb/${PKG}_${VERSION}_${DEB_ARCH}"
rm -rf "$STAGE"
mkdir -p "$STAGE/DEBIAN" "$STAGE/opt/$PKG" "$STAGE/usr/bin" \
  "$STAGE/usr/share/applications"

cp -a "$BUNDLE/." "$STAGE/opt/$PKG/"
touch "$STAGE/opt/$PKG/.installed-by-deb"
ln -s "/opt/$PKG/gundil_intercom" "$STAGE/usr/bin/gundil_intercom"
cp "$ROOT/linux/packaging/$DESKTOP" "$STAGE/usr/share/applications/"
for f in "$ROOT"/linux/packaging/icons/gundil-intercom-*.png; do
  size="$(basename "$f" .png)"; size="${size##*-}"
  mkdir -p "$STAGE/usr/share/icons/hicolor/${size}x${size}/apps"
  cp "$f" "$STAGE/usr/share/icons/hicolor/${size}x${size}/apps/gundil-intercom.png"
done

SIZE_KB="$(du -sk --exclude=DEBIAN "$STAGE" | cut -f1)"
cat > "$STAGE/DEBIAN/control" <<CTRL
Package: $PKG
Version: $VERSION
Section: net
Priority: optional
Architecture: $DEB_ARCH
Installed-Size: $SIZE_KB
Depends: libgtk-3-0t64 | libgtk-3-0, libglib2.0-0t64 | libglib2.0-0
Recommends: libasound2t64 | libasound2, libpulse0
Maintainer: Gundil Intercom <noreply@users.noreply.github.com>
Homepage: https://github.com/monarsh/Gundil-Intercom
Description: Peer-to-peer LAN intercom
 Two-way audio (and video) intercom between phones, tablets, car head
 units and computers on the same network or VPN. Updates itself from
 GitHub releases.
CTRL

cat > "$STAGE/DEBIAN/postinst" <<'POST'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t /usr/share/icons/hicolor || true
fi
POST
chmod 755 "$STAGE/DEBIAN/postinst"
cp "$STAGE/DEBIAN/postinst" "$STAGE/DEBIAN/postrm"

OUT="$ROOT/build/${PKG}_${VERSION}_${DEB_ARCH}.deb"
dpkg-deb --root-owner-group --build "$STAGE" "$OUT"
echo "==> $OUT"
