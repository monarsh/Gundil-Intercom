# Android signing key

Android only installs an update when it is signed with the **same key** as
the app already on the phone. Otherwise the update fails ("App not
installed") and the old version keeps running.

Release builds therefore use one fixed key, kept as GitHub repository
secrets. The release workflow refuses to publish without it.

## One-time setup

1. Create the key (needs Java's `keytool`, included with any JDK or Android
   Studio). Pick a strong password and keep it:

   ```sh
   keytool -genkeypair -v -keystore gundil-release.jks -alias gundil \
     -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Gundil Intercom"
   ```

2. Turn it into text for GitHub:

   - Linux: `base64 -w0 gundil-release.jks > key.txt`
   - macOS: `base64 -i gundil-release.jks -o key.txt`
   - Windows (PowerShell):
     `[Convert]::ToBase64String([IO.File]::ReadAllBytes("gundil-release.jks")) | Set-Content key.txt`

3. In the repository on GitHub: **Settings → Secrets and variables →
   Actions → New repository secret**, add:

   | Name | Value |
   |---|---|
   | `ANDROID_KEYSTORE_BASE64` | the contents of `key.txt` |
   | `ANDROID_KEYSTORE_PASSWORD` | the password from step 1 |
   | `ANDROID_KEY_ALIAS` | `gundil` |

   Then delete `key.txt`.

4. **Back up `gundil-release.jks` and its password** somewhere safe and
   private. Never commit it. If it's lost, a new key means every phone has
   to uninstall the app once again.

## Devices that already have the old Gundil Intercom app

This app uses the same application id as the old Gundil Intercom app
(`com.p2pintercom.p2p_intercom`). To install over it and keep its saved
peers, add the **same** key secrets as in the old repository
(monarsh/Gundil-Intercom) to this repository. With another key, uninstall
the old app first.

The Android version code continues from the old app (old 1.13.0 = 38, this
app 0.2.0 = 39), so Android accepts it as an update. Raise the build number
(`+N` in `pubspec.yaml`) in every release.

## Local builds

Without the key, local `flutter build apk` uses the debug key (for testing
only). To sign locally with the release key, set `ANDROID_KEYSTORE_PATH`,
`ANDROID_KEYSTORE_PASSWORD` and `ANDROID_KEY_ALIAS` before building.
