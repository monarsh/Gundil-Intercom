#!/bin/sh
# Packs the OpenWrt file trees from build.sh (build/apk/<name>) into
# OpenWrt 25+ packages (apk v3, unsigned: install with
# "apk add --allow-untrusted"). Needs apk-tools 3 ("apk mkpkg"), e.g. in
# an Alpine 3.23+ container. Usage: packaging/openwrt/mkapk.sh VERSION
set -e
VERSION=${1:?version}
cd "$(dirname "$0")/../.."
STAGE=build/apk
DIST=dist
apk --version 2>/dev/null | grep -q '^apk-tools 3' || {
	echo "mkapk.sh: needs apk-tools 3 (apk mkpkg); this apk is: $(apk --version 2>&1)" >&2
	exit 1
}
# apk wants a version like 1.9.0-r1.
# A test build (1.12.0-test.1) becomes 1.12.0_pre1-r1: older than 1.12.0.
case "$VERSION" in
[0-9]*-test.[0-9]*) APKV="${VERSION%%-*}_pre${VERSION##*.}-r1" ;;
[0-9]*) APKV="$VERSION-r1" ;;
*) APKV="0.0.0_git-r0" ;;
esac
S=$(mktemp -d)
trap 'rm -rf "$S"' EXIT
# Pack copies owned by root (the files are installed as root:root).
cp -a "$STAGE" "$S/tree"
chown -R 0:0 "$S/tree" 2>/dev/null || true
STAGE="$S/tree"

# Scripts run on the router (and are harmless anywhere else).
cat > "$S/gw-post-install" <<'X'
#!/bin/sh
[ -f /etc/openwrt_release ] || exit 0
chmod 600 /etc/config/gundil-intercom-gateway 2>/dev/null
/etc/init.d/gundil-intercom-gateway enable
exit 0
X
cat > "$S/gw-post-upgrade" <<'X'
#!/bin/sh
[ -f /etc/openwrt_release ] || exit 0
chmod 600 /etc/config/gundil-intercom-gateway 2>/dev/null
/etc/init.d/gundil-intercom-gateway enabled && /etc/init.d/gundil-intercom-gateway restart
exit 0
X
cat > "$S/gw-pre-deinstall" <<'X'
#!/bin/sh
[ -f /etc/openwrt_release ] || exit 0
/etc/init.d/gundil-intercom-gateway stop
/etc/init.d/gundil-intercom-gateway disable
exit 0
X
cat > "$S/luci-post-install" <<'X'
#!/bin/sh
[ -f /etc/openwrt_release ] || exit 0
rm -f /tmp/luci-indexcache* /tmp/luci-modulecache/* 2>/dev/null
/etc/init.d/rpcd reload
exit 0
X
chmod 755 "$S"/*

for name in aarch64 arm mipsel mips x86_64; do
	t="$STAGE/$name"
	[ -d "$t" ] || continue
	# OpenWrt's own package database files (conffiles: kept by sysupgrade).
	mkdir -p "$t/lib/apk/packages"
	echo /etc/config/gundil-intercom-gateway > "$t/lib/apk/packages/gundil-intercom-gateway.conffiles"
	apk mkpkg \
		--info "name:gundil-intercom-gateway" \
		--info "version:$APKV" \
		--info "description:Lets the Gundil Intercom apps reach the cameras on this LAN over the internet (STUN + UDP hole punching, public Nostr relays). Static build for $name CPUs." \
		--info "arch:noarch" \
		--info "license:proprietary" \
		--info "origin:gundil-intercom-gateway" \
		--info "maintainer:Gundil Intercom" \
		--script "post-install:$S/gw-post-install" \
		--script "post-upgrade:$S/gw-post-upgrade" \
		--script "pre-deinstall:$S/gw-pre-deinstall" \
		--files "$t" \
		--output "$DIST/gundil-intercom-gateway-$VERSION-openwrt25-$name.apk"
done

t="$STAGE/luci"
mkdir -p "$t/lib/apk/packages"
apk mkpkg \
	--info "name:luci-app-gundil-intercom-gateway" \
	--info "version:$APKV" \
	--info "description:LuCI page for gundil-intercom-gateway: Services, Gundil Intercom gateway (password or home key, sharing, status, network check, log)." \
	--info "arch:noarch" \
	--info "license:proprietary" \
	--info "origin:luci-app-gundil-intercom-gateway" \
	--info "maintainer:Gundil Intercom" \
	--info "depends:gundil-intercom-gateway luci-base" \
	--script "post-install:$S/luci-post-install" \
	--script "post-upgrade:$S/luci-post-install" \
	--files "$t" \
	--output "$DIST/gundil-intercom-gateway-$VERSION-openwrt25-luci.apk"

# The update server (build-server.sh leaves its trees in build/apk-server).
if [ -d build/apk-server ]; then
	cp -a build/apk-server "$S/server"
	chown -R 0:0 "$S/server" 2>/dev/null || true
	cat > "$S/srv-post-install" <<'X'
#!/bin/sh
[ -f /etc/openwrt_release ] || exit 0
chmod 600 /etc/config/gundil-intercom-update-server 2>/dev/null
/etc/init.d/gundil-intercom-update-server enable
/etc/init.d/gundil-intercom-update-server restart
exit 0
X
	cat > "$S/srv-pre-deinstall" <<'X'
#!/bin/sh
[ -f /etc/openwrt_release ] || exit 0
/etc/init.d/gundil-intercom-update-server stop
/etc/init.d/gundil-intercom-update-server disable
exit 0
X
	chmod 755 "$S"/srv-*
	mkdir -p dist-server
	for name in aarch64 arm mipsel mips x86_64; do
		t="$S/server/$name"
		[ -d "$t" ] || continue
		mkdir -p "$t/lib/apk/packages"
		echo /etc/config/gundil-intercom-update-server > "$t/lib/apk/packages/gundil-intercom-update-server.conffiles"
		apk mkpkg \
			--info "name:gundil-intercom-update-server" \
			--info "version:$APKV" \
			--info "description:Update server for Gundil Intercom (STUN + UDP hole punching, no public IP; admin web page on port 8780). Static build for $name CPUs." \
			--info "arch:noarch" \
			--info "license:proprietary" \
			--info "origin:gundil-intercom-update-server" \
			--info "maintainer:Gundil Intercom" \
			--script "post-install:$S/srv-post-install" \
			--script "post-upgrade:$S/srv-post-install" \
			--script "pre-deinstall:$S/srv-pre-deinstall" \
			--files "$t" \
			--output "dist-server/gundil-intercom-update-server-$VERSION-openwrt25-$name.apk"
	done
	t="$S/server/luci"
	if [ -d "$t" ]; then
		mkdir -p "$t/lib/apk/packages"
		apk mkpkg \
			--info "name:luci-app-gundil-intercom-update-server" \
			--info "version:$APKV" \
			--info "description:LuCI page for gundil-intercom-update-server: Services, Gundil Intercom update server (status, server code, admin page link, settings, log, restart, reset portal)." \
			--info "arch:noarch" \
			--info "license:proprietary" \
			--info "origin:luci-app-gundil-intercom-update-server" \
			--info "maintainer:Gundil Intercom" \
			--info "depends:gundil-intercom-update-server luci-base" \
			--script "post-install:$S/luci-post-install" \
			--script "post-upgrade:$S/luci-post-install" \
			--files "$t" \
			--output "dist-server/gundil-intercom-update-server-$VERSION-openwrt25-luci.apk"
	fi
	ls -la dist-server/*.apk
fi
ls -la "$DIST"/*.apk
