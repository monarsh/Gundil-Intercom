Gundil Intercom update server
=============================

Tells every Gundil Intercom (Android, Windows, Mac, Linux, iPhone, the
headless node and gundil-intercom-gateway) which version to install, upgrade or
downgrade, and hands out the files. It needs no public IP and no port
forwarding: the apps reach it through public Nostr relays, STUN and UDP
hole punching, like internet calls.

Install
-------
Linux (PC, Raspberry Pi, Orange Pi; systemd):
    tar xzf gundil-intercom-update-server-*-linux-<cpu>.tar.gz
    cd gundil-intercom-update-server-*/ && sudo ./install.sh
OpenWrt:     apk add --allow-untrusted gundil-intercom-update-server-*-openwrt25-<cpu>.apk
             (older OpenWrt: opkg install gundil-intercom-update-server-*-openwrt-<cpu>.ipk)
             LuCI page (Services > Gundil Intercom update server): add the -luci package too.
Windows:     unzip, then as Administrator:  gundil-intercom-update-server.exe install
AppImage:    chmod +x gundil-intercom-update-server-*.AppImage && ./gundil-intercom-update-server-*.AppImage
From your computer over SSH (any of the above):
             ./deploy.sh root@192.168.1.1     (the newest release;
             --version X.Y.Z for another one)
It can share a machine with gundil-intercom-gateway (e.g. the same OpenWrt router):
separate programs, settings and data; only TCP 8780 (admin page) is fixed.

First sign-in
-------------
Open http://<server address>:8780 and sign in as "admin" with the one-time
password from the server's log (also in initial-password.txt in its data
folder). You must choose a new password (10+ characters) before anything
else. There is only this one account. After 30 minutes without activity
you're signed out; 5 wrong passwords lock the sign-in for 5 minutes.

Then
----
1. Server tab: copy the server code (GUNDIL-UPDATE-...). Put it into the
   GitHub repository variable GUNDIL_UPDATE_SERVER so every build has it, or
   paste it in each app: More (the ⋮ menu) > Updates > Update server.
2. Versions tab: add releases from GitHub (optionally keep copies here).
   Each shows "signed" or "not signed": apps built with the release key
   install only signed releases. Uploading files by hand? Upload the
   release's SHA256SUMS.txt and SHA256SUMS.txt.sig with them.
   Or let it happen by itself: Versions tab > Automatic > add each new
   release, keep copies of every platform's files here (about 1 GB per
   version), keep only the newest (older versions and their files are
   removed; pinned or policy-named versions stay).
3. Policy tab: pick the version per kind of device and Off / Ask /
   Install automatically (not set: the newest version, Ask). Devices tab:
   pin one device to a version.

Update the server itself
------------------------
Server tab > Update this server: shows this version and the newest release
on GitHub (checked when the tab opens, and once a day in the log). "Update
to X" downloads this platform's file, checks it against the release's
signed SHA256SUMS.txt, replaces the program and its web page, and
restarts (sign in again). "Install new versions automatically" (off by
default) checks GitHub every 6 hours and does the same by itself. Devices
aren't affected; offer the new version
to them on the Versions tab. Linux installs made before this button can't replace
their own files: run install.sh (or deploy.sh) of the new version once.

Move the server to another machine (same server code)
-----------------------------------------------------
The server code is the public half of the server key; apps trust only the
server holding the key. Old server: Server tab > Export server key (asks
for the admin password; the key is secret). New server: Server tab >
Import a server key, then it restarts with the same code. Or on the
command line (stop the server first):
    gundil-intercom-update-server export-key            on the old machine
    gundil-intercom-update-server import-key -          on the new one (paste it)
Devices, versions and policy stay behind: add the versions again on the
new server; the devices check in by themselves.

Uninstall
---------
From your computer over SSH (Linux, OpenWrt, Windows):
    ./uninstall.sh user@host            keeps the data and the server key
    ./uninstall.sh --purge user@host    deletes everything: every app then
                                        needs a new server code
On the server itself (Linux): sudo ./install.sh --uninstall [--purge].

Reset the portal
----------------
    sudo gundil-reset-portal            new admin account (one-time password)
    sudo gundil-reset-portal --all      also forget devices, policy, versions
    sudo gundil-reset-portal --all --new-key   ...and a new server key
Windows: .\reset-portal.ps1 [-All] [-NewKey] as Administrator.
A new server key cuts off every installed app until it gets the new code.

Files
-----
Data: /var/lib/gundil-intercom-update-server (Linux), /etc/gundil-intercom-update-server
(OpenWrt), %ProgramData%\Gundil\update-server (Windows),
~/.local/share/gundil-intercom-update-server (AppImage). Settings (optional):
/etc/gundil-intercom-update-server.conf, /etc/config/gundil-intercom-update-server (OpenWrt),
%ProgramData%\Gundil\update-server.conf (Windows).
