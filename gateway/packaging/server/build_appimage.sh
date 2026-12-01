#!/bin/sh
# Packs the update server as an AppImage for this machine's CPU (x86_64 or
# aarch64): one file that runs on any desktop Linux, e.g.
#   ./gundil-intercom-update-server-1.9.1-x86_64.AppImage          (runs the server)
#   ./gundil-intercom-update-server-1.9.1-x86_64.AppImage code     (prints the server code)
# Data: ~/.local/share/gundil-intercom-update-server.
# Usage: build_appimage.sh VERSION [RELEASE_KEY]
set -e
VERSION=${1:?version}
RELEASE_KEY=${2:-}
cd "$(dirname "$0")/../.."
case "$(uname -m)" in
x86_64) ARCH=x86_64 ;;
aarch64|arm64) ARCH=aarch64 ;;
*) echo "unsupported $(uname -m)"; exit 2 ;;
esac
APPDIR=build/appimage-server/GundilIntercomUpdateServer.AppDir
rm -rf "$APPDIR" && mkdir -p "$APPDIR/usr/bin"
CGO_ENABLED=0 go build -tags updateserver -trimpath -ldflags "-s -w -X main.version=$VERSION -X main.releaseKey=$RELEASE_KEY" \
	-o "$APPDIR/usr/bin/gundil-intercom-update-server" .
cp -r web "$APPDIR/usr/bin/web"
cat > "$APPDIR/AppRun" <<'RUN'
#!/bin/sh
HERE="$(dirname "$(readlink -f "$0")")"
exec "$HERE/usr/bin/gundil-intercom-update-server" "$@"
RUN
chmod +x "$APPDIR/AppRun"
cat > "$APPDIR/gundil-intercom-update-server.desktop" <<'D'
[Desktop Entry]
Type=Application
Name=Gundil Intercom Update Server
Exec=gundil-intercom-update-server
Icon=gundil-intercom-update-server
Terminal=true
Categories=Network;
D
cp ../linux/packaging/icons/gundil-intercom-256.png "$APPDIR/gundil-intercom-update-server.png"
ln -sf gundil-intercom-update-server.png "$APPDIR/.DirIcon"
TOOL="${APPIMAGETOOL:-build/appimagetool-$ARCH.AppImage}"
if [ ! -x "$TOOL" ]; then
	curl -fsSL --retry 5 --retry-all-errors --retry-delay 5 -o "$TOOL" "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-$ARCH.AppImage"
	chmod +x "$TOOL"
fi
# The AppImage runtime, fetched here with retries: appimagetool's own
# download fails now and then (e.g. "status code 618" in CI).
RUNTIME="${APPIMAGE_RUNTIME:-build/runtime-$ARCH}"
if [ ! -s "$RUNTIME" ]; then
	curl -fsSL --retry 5 --retry-all-errors --retry-delay 5 -o "$RUNTIME" \
		"https://github.com/AppImage/type2-runtime/releases/download/continuous/runtime-$ARCH"
fi
mkdir -p dist-server
APPIMAGE_EXTRACT_AND_RUN=1 ARCH="$ARCH" "$TOOL" --no-appstream --runtime-file "$RUNTIME" "$APPDIR" \
	"dist-server/gundil-intercom-update-server-$VERSION-$ARCH.AppImage"
ls -la dist-server/*.AppImage
