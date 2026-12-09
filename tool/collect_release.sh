#!/usr/bin/env bash
# Names the CI build files as release files, and writes SHA256SUMS.txt.
#
#   tool/collect_release.sh ARTIFACTS_DIR VERSION OUT_DIR
#
# APKs are named Gundil_Intercom-<version><suffix>, the other release files
# Gundil_New_Intercom-<version><suffix>. The app's
# self-update finds its own file by the suffix
# (packages/intercom_core/lib/src/update/github_update.dart, assetSuffix):
#   -android-arm64-v8a.apk  -android-armeabi-v7a.apk  -android-x86_64.apk
#   -android-universal.apk  -windows-x64-setup.exe    -windows-x64-portable.zip
#   -linux-x86_64.AppImage  -linux-amd64.deb          -linux-x64.tar.gz
set -euo pipefail
A=${1:?artifacts dir}
V=${2:?version}
OUT=${3:?out dir}
P="Gundil_New_Intercom-$V"
PA="Gundil_Intercom-$V"   # APKs
mkdir -p "$OUT"

for abi in arm64-v8a armeabi-v7a x86_64; do
  cp "$A/android/app-$abi-release.apk" "$OUT/$PA-android-$abi.apk"
done
cp "$A/android/app-release.apk" "$OUT/$PA-android-universal.apk"

cp "$A"/windows-setup/*.exe "$OUT/$P-windows-x64-setup.exe"
(cd "$A/windows-portable" && zip -qr "$OLDPWD/$OUT/$P-windows-x64-portable.zip" .)

cp "$A"/linux-appimage/*.AppImage "$OUT/$P-linux-x86_64.AppImage"
cp "$A"/linux-deb/*.deb "$OUT/$P-linux-amd64.deb"
cp "$A"/linux-tar/*.tar.gz "$OUT/$P-linux-x64.tar.gz"

(cd "$OUT" && sha256sum -- * > SHA256SUMS.txt)
ls -l "$OUT"
