#!/bin/sh
# Removes gundil-intercom-gateway from a device over SSH, from this computer: an
# OpenWrt router (with its LuCI page), a Linux box (systemd) or a Windows PC
# (OpenSSH server; an administrator account). The opposite of
# gundil-intercom-gateway-deploy.sh.
#
#   ./app-gundil-intercom-gateway-uninstall.sh root@192.168.1.1          remove it, keep its settings
#   ./app-gundil-intercom-gateway-uninstall.sh --purge root@192.168.1.1  ...and delete its settings
#                                                           and state (web page account,
#                                                           home key, password)
#   -y, --yes      don't ask before removing
#
# Kept without --purge: the settings (OpenWrt /etc/config/gundil-intercom-gateway, Linux
# /etc/gundil-intercom-gateway.conf, Windows %ProgramData%\Gundil\gateway.conf) and the
# state next to them, so deploying again picks up where it left off. An
# update server on the same device is not touched.
# Runs on Linux, macOS, WSL or Git Bash.
set -eu

TARGET=
PURGE=0
YES=0
usage() { sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
while [ $# -gt 0 ]; do
	case "$1" in
	--purge) PURGE=1 ;;
	-y|--yes) YES=1 ;;
	-h|--help) usage ;;
	-*) echo "Unknown option $1"; usage ;;
	*) TARGET=$1 ;;
	esac
	shift
done
[ -n "$TARGET" ] || usage

say() { printf '==> %s\n' "$*"; }
remote() { ssh -o ConnectTimeout=10 "$TARGET" "$@"; }

say "Looking at $TARGET"
INFO=$(remote 'uname -sm 2>/dev/null || ver' 2>/dev/null) || { echo "Cannot reach $TARGET over SSH"; exit 1; }
KIND=linux
case "$INFO" in
*Windows*) KIND=windows ;;
*) if remote 'test -f /etc/openwrt_release' 2>/dev/null; then KIND=openwrt; fi ;;
esac
say "$KIND device ($INFO)"

if [ "$YES" = 0 ]; then
	if [ "$PURGE" = 1 ]; then
		what="gundil-intercom-gateway AND its settings and state (home key, password, web page account)"
	else
		what="gundil-intercom-gateway (its settings are kept)"
	fi
	printf 'Remove %s from %s? [y/N] ' "$what" "$TARGET"
	read -r ans
	case "$ans" in y|Y|yes) ;; *) echo "Nothing removed."; exit 1 ;; esac
fi

case "$KIND" in
openwrt)
	remote "set -u
		if command -v apk >/dev/null; then PM=apk; else PM=opkg; fi
		[ -x /etc/init.d/gundil-intercom-gateway ] && { /etc/init.d/gundil-intercom-gateway stop; /etc/init.d/gundil-intercom-gateway disable; } 2>/dev/null
		found=0
		for p in luci-app-gundil-intercom-gateway gundil-intercom-gateway; do
			if [ \$PM = apk ]; then
				apk info -e \$p >/dev/null 2>&1 && { apk del \$p; found=1; }
			else
				opkg status \$p 2>/dev/null | grep -q '^Status:.* installed' && { opkg remove \$p; found=1; }
			fi
		done
		[ \$found = 1 ] && echo 'Removed the packages.' || echo 'gundil-intercom-gateway was not installed.'
		rm -f /var/etc/gundil-intercom-gateway.conf
		if [ $PURGE = 1 ]; then
			rm -rf /etc/config/gundil-intercom-gateway /etc/gundil-intercom-gateway /etc/config/gundil-intercom-gateway-opkg /etc/config/gundil-intercom-gateway.apk-new
			echo 'Deleted the settings and state.'
		else
			echo 'Kept the settings: /etc/config/gundil-intercom-gateway (and the state in /etc/gundil-intercom-gateway).'
		fi
		rm -f /tmp/luci-indexcache* 2>/dev/null; true"
	;;
linux)
	say "Removing (asks for the sudo password if needed)"
	ssh -t "$TARGET" "set -u
		sudo systemctl disable --now gundil-intercom-gateway 2>/dev/null || true
		if [ -e /etc/systemd/system/gundil-intercom-gateway.service ] || [ -d /opt/gundil-intercom-gateway ]; then
			echo 'Removed the service and the program.'
		else
			echo 'gundil-intercom-gateway was not installed.'
		fi
		sudo rm -f /etc/systemd/system/gundil-intercom-gateway.service /usr/local/bin/gundil-intercom-gateway
		sudo rm -rf /opt/gundil-intercom-gateway
		sudo systemctl daemon-reload
		if [ $PURGE = 1 ]; then
			sudo rm -rf /etc/gundil-intercom-gateway.conf /var/lib/gundil-intercom-gateway
			sudo userdel gundil-intercom-gateway 2>/dev/null || true
			echo 'Deleted the settings and state.'
		else
			echo 'Kept the settings: /etc/gundil-intercom-gateway.conf and the state in /var/lib/gundil-intercom-gateway.'
		fi"
	;;
windows)
	remote 'powershell -NoProfile -ExecutionPolicy Bypass -Command "
		$d=''C:\Program Files\Gundil Intercom Gateway''; $exe=Join-Path $d ''gundil-intercom-gateway.exe'';
		$g=Join-Path $env:ProgramData ''Gundil'';
		if (Get-Service GundilIntercomGateway -ErrorAction SilentlyContinue) {
			if (Test-Path $exe) { & $exe uninstall } else { Stop-Service GundilIntercomGateway -ErrorAction SilentlyContinue; sc.exe delete GundilIntercomGateway | Out-Null };
			Write-Host ''Removed the GundilIntercomGateway service.'' }
		else { Write-Host ''The GundilIntercomGateway service was not installed.'' };
		Start-Sleep 1;
		Remove-Item -Recurse -Force $d -ErrorAction SilentlyContinue;
		if (Test-Path $d) { Write-Host (''Could not delete '' + $d + '' (in use?); delete it by hand.'') } else { Write-Host (''Deleted '' + $d) };
		if ('"$PURGE"' -eq 1) {
			foreach ($f in @(''gateway.conf'',''gateway-state.json'',''web-admin.json'',''web-initial-password.txt'')) {
				Remove-Item -Force (Join-Path $g $f) -ErrorAction SilentlyContinue };
			if ((Test-Path $g) -and -not (Get-ChildItem $g -Force)) { Remove-Item $g };
			Write-Host ''Deleted the settings and state.'' }
		else { Write-Host (''Kept the settings: '' + (Join-Path $g ''gateway.conf'')) }"'
	;;
esac
say "Done."
