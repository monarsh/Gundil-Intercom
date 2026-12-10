# Android signing key

Android only installs an update when it is signed with the **same key** as
the app already on the device. Otherwise the update fails ("App not
installed") and the old version keeps running.

## The key

- File: `android/app/gundil-intercom.keystore` (committed in the repository).
- Password: `gundil-intercom`. Alias: `gundil`.
- `android/app/build.gradle.kts` signs every build (debug and release, local
  and CI) with it. No GitHub secrets are needed.
- SHA-256 of the certificate:
  `B7:2B:0F:C7:0B:8A:07:DD:67:09:70:15:DD:4E:D1:40:D7:1D:F8:12:E7:92:FB:B8:19:B2:A1:8A:EF:38:D8:31`

This is the user's choice (the same method as Gundil-AutoGate). Risk: anyone
can sign an APK with this key, and Android accepts it as an update if a user
installs it by hand. The self-update only installs files from this
repository's GitHub releases.

Never change or delete this file. A new key means every device has to
uninstall the app once.

## Devices that have the old Gundil Intercom app

The old app (1.13.0, from the old repository) uses another key, and its password is
lost. This app cannot install over it. On each device:

1. In the old app, open More → Export peers. Save the file.
2. Uninstall the old app.
3. Install this app.
4. Open More → Import peers.
