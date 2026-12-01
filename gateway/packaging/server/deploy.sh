#!/bin/sh
# Deploys the Gundil Intercom update server (back end + web front end) from this
# computer to a server over SSH: a Linux box (x86_64, Raspberry Pi, Orange
# Pi; systemd), an OpenWrt router (opkg or apk), or a Windows PC (with the
# OpenSSH server; run as an administrator account).
#
#   ./deploy.sh root@192.168.1.1                 install or upgrade
#   ./deploy.sh --web-only pi@192.168.1.20       only the web page files (./web)
#   ./deploy.sh --package FILE user@host         a package you already have
#   ./deploy.sh --version 1.9.2 user@host        a given release
#
# Without --version it installs the newest release. It uses a server package
# of that version from this folder, or downloads it from the GitHub release.
# Runs on Linux, macOS, WSL or Git Bash.
set -eu

BUILT=@VERSION@ # The release this script came with.
VERSION=
REPO=${GUNDIL_REPO:-monarsh/Gundil-Intercom}
HERE=$(cd "$(dirname "$0")" && pwd)
WEB_ONLY=0
PKG=
TARGET=

usage() { sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
while [ $# -gt 0 ]; do
	case "$1" in
	--web-only) WEB_ONLY=1 ;;
	--package) PKG=${2:?}; shift ;;
	--version) VERSION=${2#v}; shift ;;
	-h|--help) usage ;;
	-*) echo "Unknown option $1"; usage ;;
	*) TARGET=$1 ;;
	esac
	shift
done
[ -n "$TARGET" ] || usage
case "$BUILT" in @*) BUILT= ;; esac

say() { printf '==> %s\n' "$*"; }

# The newest release on GitHub (empty when GitHub can't be reached).
latest_version() {
	curl -fsSL --max-time 20 "https://api.github.com/repos/$REPO/releases/latest" 2>/dev/null |
		sed -n 's/.*"tag_name": *"v\{0,1\}\([^"]*\)".*/\1/p' | head -n 1
}
# VERSION: --version, else the one in --package's name, else the newest
# release, else (offline) the version this script came with.
resolve_version() {
	[ -n "$VERSION" ] && return 0
	if [ -n "$PKG" ]; then
		VERSION=$(basename "$PKG" | sed -n 's/.*-\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\(-test\.[0-9][0-9]*\)\{0,1\}\)-.*/\1/p')
		[ -n "$VERSION" ] && return 0
	fi
	VERSION=$(latest_version)
	if [ -n "$VERSION" ]; then
		say "Newest release: $VERSION"
	elif [ -n "$BUILT" ]; then
		VERSION=$BUILT
		say "Can't reach GitHub; using $VERSION (this script's version)"
	else
		echo "Can't reach GitHub to find the newest release; say which: --version X.Y.Z"
		exit 1
	fi
}
remote() { ssh -o ConnectTimeout=10 "$TARGET" "$@"; }

say "Looking at $TARGET"
INFO=$(remote 'uname -sm 2>/dev/null || ver' 2>/dev/null) || { echo "Cannot reach $TARGET over SSH"; exit 1; }
KIND=linux
case "$INFO" in
*Windows*) KIND=windows ;;
*)
	if remote 'test -f /etc/openwrt_release' 2>/dev/null; then KIND=openwrt; fi
	;;
esac

case "$KIND" in
windows)
	ARCH=$(remote 'echo %PROCESSOR_ARCHITECTURE%' | tr -d '\r')
	case "$ARCH" in ARM64) VARIANT=windows-arm64.zip ;; *) VARIANT=windows-x86_64.zip ;; esac
	;;
openwrt)
	if remote 'command -v apk >/dev/null'; then PM=apk; EXT=apk; FAM=openwrt25; else PM=opkg; EXT=ipk; FAM=openwrt; fi
	PARCH=$(remote "$PM --print-arch 2>/dev/null || opkg print-architecture 2>/dev/null | tail -n 1" || true)
	case "$PARCH" in
	*aarch64*) A=aarch64 ;; *mipsel*) A=mipsel ;; *mips*) A=mips ;; *x86_64*) A=x86_64 ;; *arm*) A=arm ;;
	*) case "$INFO" in *aarch64*) A=aarch64 ;; *x86_64*) A=x86_64 ;; *armv7*) A=arm ;; *) echo "Unknown router CPU: $INFO $PARCH"; exit 1 ;; esac ;;
	esac
	VARIANT=$FAM-$A.$EXT
	;;
linux)
	case "$INFO" in
	*x86_64*) A=x86_64 ;; *aarch64*|*arm64*) A=arm64 ;; *armv7*) A=armv7 ;; *armv6*) A=armv6 ;;
	*mips*) A=mipsle; remote 'printf I | od -An -tx1 | grep -q 49' || A=mips ;;
	*) echo "Unknown CPU: $INFO"; exit 1 ;;
	esac
	VARIANT=linux-$A.tar.gz
	;;
esac
say "$KIND server ($INFO)"

# ---------------------------------------------------------------- web only
if [ "$WEB_ONLY" = 1 ]; then
	WEB=$HERE/web
	[ -f "$WEB/index.html" ] || { echo "No web/index.html next to this script"; exit 1; }
	say "Copying the web page files"
	case "$KIND" in
	linux)
		tar -C "$WEB" -czf - . | remote 'sudo sh -c "mkdir -p /opt/gundil-intercom-update-server/web && tar -C /opt/gundil-intercom-update-server/web -xzf - && chmod -R a+rX /opt/gundil-intercom-update-server/web"' ;;
	openwrt)
		tar -C "$WEB" -czf - . | remote 'mkdir -p /www/gundil-intercom-update-server && tar -C /www/gundil-intercom-update-server -xzf -' ;;
	windows)
		scp -r -q "$WEB/." "$TARGET:C:/Program Files/Gundil Intercom Update Server/web/" ;;
	esac
	say "Done (no restart needed; reload the page)."
	exit 0
fi

# -------------------------------------------------------------- the package
resolve_version
if [ -z "$PKG" ]; then
	for dir in "$HERE" .; do
		for f in "$dir/server-gundil-intercom-update-server-$VERSION-$VARIANT" "$dir/gundil-intercom-update-server-$VERSION-$VARIANT"; do
			[ -f "$f" ] && { PKG=$f; break 2; }
		done
	done
fi
if [ -z "$PKG" ]; then
	NAME=server-gundil-intercom-update-server-$VERSION-$VARIANT
	PKG=${TMPDIR:-/tmp}/$NAME
	say "Downloading $NAME"
	curl -fL --progress-bar -o "$PKG" "https://github.com/$REPO/releases/download/v$VERSION/$NAME"
fi
say "Package: $(basename "$PKG")"

case "$KIND" in
linux)
	say "Uploading and installing (asks for the sudo password if needed)"
	remote 'cat > /tmp/gundil-intercom-update-server.tar.gz' < "$PKG"
	ssh -t "$TARGET" 'set -e; d=$(mktemp -d); tar -C "$d" -xzf /tmp/gundil-intercom-update-server.tar.gz;
		cd "$d"/gundil-intercom-update-server-*; sudo ./install.sh; rm -rf "$d" /tmp/gundil-intercom-update-server.tar.gz'
	;;
openwrt)
	say "Uploading and installing"
	remote "cat > /tmp/gundil-intercom-update-server.$EXT" < "$PKG"
	if [ "$PM" = apk ]; then
		remote "apk add --allow-untrusted /tmp/gundil-intercom-update-server.$EXT"
	else
		remote "opkg install --force-reinstall /tmp/gundil-intercom-update-server.$EXT"
	fi
	# The LuCI page too, when the router has LuCI.
	if remote 'test -d /www/luci-static/resources/view' 2>/dev/null; then
		LNAME=gundil-intercom-update-server-$VERSION-$FAM-luci.$EXT
		LPKG=
		for dir in "$HERE" .; do
			for f in "$dir/server-$LNAME" "$dir/$LNAME"; do [ -f "$f" ] && { LPKG=$f; break 2; }; done
		done
		if [ -z "$LPKG" ]; then
			LPKG=${TMPDIR:-/tmp}/server-$LNAME
			curl -fsSL -o "$LPKG" "https://github.com/$REPO/releases/download/v$VERSION/server-$LNAME" || LPKG=
		fi
		if [ -n "$LPKG" ]; then
			say "Installing the LuCI page (Services > Gundil Intercom update server)"
			remote "cat > /tmp/gundil-intercom-update-server-luci.$EXT" < "$LPKG"
			if [ "$PM" = apk ]; then
				remote "apk add --allow-untrusted /tmp/gundil-intercom-update-server-luci.$EXT; rm -f /tmp/gundil-intercom-update-server-luci.$EXT"
			else
				remote "opkg install --force-reinstall /tmp/gundil-intercom-update-server-luci.$EXT; rm -f /tmp/gundil-intercom-update-server-luci.$EXT"
			fi
		fi
	fi
	remote "rm -f /tmp/gundil-intercom-update-server.$EXT; /etc/init.d/gundil-intercom-update-server enable; /etc/init.d/gundil-intercom-update-server restart; sleep 2;
		logread -e gundil-intercom-update-server | tail -n 12;
		[ -f /etc/gundil-intercom-update-server/initial-password.txt ] && echo \"One-time password: \$(cat /etc/gundil-intercom-update-server/initial-password.txt)\" || true"
	;;
windows)
	say "Uploading and installing (the SSH account must be an administrator)"
	scp -q "$PKG" "$TARGET:gundil-intercom-update-server.zip"
	remote 'powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference=''Stop'';
		$d=''C:\Program Files\Gundil Intercom Update Server'';
		$s=Get-Service GundilIntercomUpdateServer -ErrorAction SilentlyContinue; if ($s) { Stop-Service GundilIntercomUpdateServer };
		$t=Join-Path $env:TEMP ''gus''; Remove-Item -Recurse -Force $t -ErrorAction SilentlyContinue;
		Expand-Archive -Force gundil-intercom-update-server.zip $t;
		$src=(Get-ChildItem $t -Directory)[0].FullName;
		New-Item -ItemType Directory -Force $d | Out-Null; Copy-Item -Recurse -Force (Join-Path $src ''*'') $d;
		Remove-Item gundil-intercom-update-server.zip;
		if ($s) { Start-Service GundilIntercomUpdateServer } else { & (Join-Path $d ''gundil-intercom-update-server.exe'') install };
		Start-Sleep 2;
		$p=Join-Path $env:ProgramData ''Gundil\update-server\initial-password.txt'';
		if (Test-Path $p) { Write-Host (''One-time password: '' + (Get-Content $p)) }"'
	;;
esac
say "Done. Open http://<server address>:8780 and sign in as \"admin\"."
