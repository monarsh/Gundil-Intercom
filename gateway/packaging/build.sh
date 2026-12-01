#!/bin/sh
# Builds every gundil-intercom-gateway package into ../dist:
#   linux tarballs (install.sh + systemd), OpenWrt .ipk, Windows zips,
#   and deploy-gateway.sh (install over SSH from your computer).
# Usage: packaging/build.sh VERSION [UPDATE_SERVER_CODE] [RELEASE_KEY]
set -e
VERSION=${1:?version}
UPDATE_SERVER=${2:-} # Built in: the gateway updates itself from this server.
RELEASE_KEY=${3:-}   # Built in: updates must be signed with this key (release_sig.go).
cd "$(dirname "$0")/.."
DIST=dist
STAGE=build/apk # OpenWrt 25 (apk) file trees, packed by packaging/openwrt/mkapk.sh.
rm -rf "$DIST" "$STAGE" && mkdir -p "$DIST" "$STAGE"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

build() { # os arch arm out
	CGO_ENABLED=0 GOOS=$1 GOARCH=$2 GOARM=$3 GOMIPS=softfloat \
		go build -trimpath -ldflags "-s -w -X main.version=$VERSION -X main.updateServer=$UPDATE_SERVER -X main.releaseKey=$RELEASE_KEY" -o "$4" .
}

conf_example() {
	sed -n '/^const configTemplate = `/,/^`$/p' config.go | sed '1s/^const configTemplate = `//;$d' > "$1"
}

# Linux tarballs.
for t in x86_64:amd64: arm64:arm64: armv7:arm:7 armv6:arm:6 mipsle:mipsle: mips:mips:; do
	IFS=: read name arch arm <<-X
	$t
	X
	d="$TMP/gundil-intercom-gateway-$VERSION-linux-$name"
	mkdir -p "$d"
	build linux "$arch" "$arm" "$d/gundil-intercom-gateway"
	cp packaging/linux/install.sh packaging/linux/gundil-intercom-gateway.service "$d/"
	conf_example "$d/gundil-intercom-gateway.conf.example"
	(cd "$TMP" && tar czf "$OLDPWD/$DIST/gundil-intercom-gateway-$VERSION-linux-$name.tar.gz" \
		--owner=0 --group=0 "gundil-intercom-gateway-$VERSION-linux-$name")
done

# OpenWrt packages (Architecture: all, one static binary per CPU family).
for t in aarch64:linux-arm64 arm:linux-armv7 mipsel:linux-mipsle mips:linux-mips x86_64:linux-x86_64; do
	IFS=: read name from <<-X
	$t
	X
	p="$TMP/ipk-$name"
	mkdir -p "$p/data/usr/bin" "$p/data/etc/init.d" "$p/data/etc/config" "$p/control"
	cp "$TMP/gundil-intercom-gateway-$VERSION-$from/gundil-intercom-gateway" "$p/data/usr/bin/"
	install -m 755 packaging/openwrt/gundil-intercom-gateway.init "$p/data/etc/init.d/gundil-intercom-gateway"
	install -m 600 packaging/openwrt/gundil-intercom-gateway.config "$p/data/etc/config/gundil-intercom-gateway"
	size=$(du -sk "$p/data" | cut -f1)
	cat > "$p/control/control" <<-C
	Package: gundil-intercom-gateway
	Version: $VERSION
	Architecture: all
	Maintainer: Gundil Intercom
	Installed-Size: $((size * 1024))
	Description: Lets the Gundil Intercom apps reach the cameras on this LAN over the internet (STUN + UDP hole punching, public Nostr relays). Build for $name CPUs.
	C
	mkdir -p "$STAGE/$name" && cp -a "$p/data/." "$STAGE/$name/"
	echo /etc/config/gundil-intercom-gateway > "$p/control/conffiles"
	printf '#!/bin/sh\n[ -n "$IPKG_INSTROOT" ] || /etc/init.d/gundil-intercom-gateway enable\nexit 0\n' > "$p/control/postinst"
	printf '#!/bin/sh\n[ -n "$IPKG_INSTROOT" ] || { /etc/init.d/gundil-intercom-gateway stop; /etc/init.d/gundil-intercom-gateway disable; }\nexit 0\n' > "$p/control/prerm"
	chmod 755 "$p/control/postinst" "$p/control/prerm"
	echo 2.0 > "$p/debian-binary"
	(cd "$p/control" && tar czf ../control.tar.gz --owner=0 --group=0 .)
	(cd "$p/data" && tar czf ../data.tar.gz --owner=0 --group=0 .)
	(cd "$p" && tar czf "$OLDPWD/$DIST/gundil-intercom-gateway-$VERSION-openwrt-$name.ipk" \
		--owner=0 --group=0 ./debian-binary ./control.tar.gz ./data.tar.gz)
done

# LuCI page (Services → Gundil Intercom gateway), the same for every CPU.
p="$TMP/ipk-luci"
mkdir -p "$p/data/www/luci-static/resources/view" "$p/data/usr/share/luci/menu.d" \
	"$p/data/usr/share/rpcd/acl.d" "$p/data/usr/libexec" "$p/control"
install -m 644 packaging/luci/gundil-intercom-gateway.js "$p/data/www/luci-static/resources/view/gundil-intercom-gateway.js"
install -m 644 packaging/luci/menu.json "$p/data/usr/share/luci/menu.d/luci-app-gundil-intercom-gateway.json"
install -m 644 packaging/luci/acl.json "$p/data/usr/share/rpcd/acl.d/luci-app-gundil-intercom-gateway.json"
install -m 755 packaging/luci/gundil-intercom-gateway-luci "$p/data/usr/libexec/gundil-intercom-gateway-luci"
mkdir -p "$STAGE/luci" && cp -a "$p/data/." "$STAGE/luci/"
size=$(du -sk "$p/data" | cut -f1)
cat > "$p/control/control" <<-C
Package: luci-app-gundil-intercom-gateway
Version: $VERSION
Depends: gundil-intercom-gateway, luci-base
Architecture: all
Maintainer: Gundil Intercom
Installed-Size: $((size * 1024))
Description: LuCI page for gundil-intercom-gateway: Services, Gundil Intercom gateway (password, sharing, status, network check, log).
C
printf '#!/bin/sh\n[ -n "$IPKG_INSTROOT" ] || { rm -f /tmp/luci-indexcache* /tmp/luci-modulecache/* 2>/dev/null; /etc/init.d/rpcd reload; }\nexit 0\n' > "$p/control/postinst"
printf '#!/bin/sh\n[ -n "$IPKG_INSTROOT" ] || rm -f /tmp/luci-indexcache* 2>/dev/null\nexit 0\n' > "$p/control/postrm"
chmod 755 "$p/control/postinst" "$p/control/postrm"
echo 2.0 > "$p/debian-binary"
(cd "$p/control" && tar czf ../control.tar.gz --owner=0 --group=0 .)
(cd "$p/data" && tar czf ../data.tar.gz --owner=0 --group=0 .)
(cd "$p" && tar czf "$OLDPWD/$DIST/gundil-intercom-gateway-$VERSION-openwrt-luci.ipk" \
	--owner=0 --group=0 ./debian-binary ./control.tar.gz ./data.tar.gz)

# Windows.
for t in x86_64:amd64 arm64:arm64; do
	IFS=: read name arch <<-X
	$t
	X
	d="$TMP/gundil-intercom-gateway-$VERSION-windows-$name"
	mkdir -p "$d"
	build windows "$arch" "" "$d/gundil-intercom-gateway.exe"
	conf_example "$d/gateway.conf.example"
	(cd "$TMP" && zip -qr "$OLDPWD/$DIST/gundil-intercom-gateway-$VERSION-windows-$name.zip" \
		"gundil-intercom-gateway-$VERSION-windows-$name")
done
# Deploy from your computer over SSH (any of the above).
# No version in its name: it installs the newest release, or --version X.Y.Z
# (offline it falls back to the version built in here).
sed "s/@VERSION@/$VERSION/" packaging/deploy-gateway.sh > "$DIST/gundil-intercom-gateway-deploy.sh"
chmod 755 "$DIST/gundil-intercom-gateway-deploy.sh"
# And to remove it again (keeps the settings unless --purge).
install -m 755 packaging/uninstall-gateway.sh "$DIST/gundil-intercom-gateway-uninstall.sh"
ls -la "$DIST"
