# <img src="docs/icon.png" width="44" alt=""> Gundil Intercom

A serverless, peer-to-peer **two-way audio intercom over TCP/IP** for
**Android, iPhone, Windows, Mac, Linux, Orange Pi PC and Raspberry Pi**. Pick who to talk
to and press **Connect**: both sides talk and listen at the same time, like a
phone call, until one of you hangs up. Intercoms answer automatically, like a
door station; you can turn that off to ring and accept instead. During a
call, Android, Windows and Linux can also turn on their **camera** for video.

![Desktop app connected to the "Gate" intercom while Gate is speaking](docs/screenshot.png)

| Platform | Runs | Echo handling |
|---|---|---|
| Android (phone/tablet) | App | Phone's hardware echo canceller (call audio mode) |
| Windows 10/11 | App + installer | Software echo suppression |
| Linux PC (x64) | App | Software echo suppression |
| Raspberry Pi 4/5, 64-bit OS | Headless node | Software echo suppression |
| Orange Pi PC/One/Zero, Raspberry Pi 2/3 or 32-bit OS | Headless node | Software echo suppression |

iPhone/iPad, Mac and the desktop app for 64-bit ARM (Raspberry Pi 4/5 `linux-arm64`, aarch64 AppImage) are no longer built or released: the last release with them is 1.13.0. The code (`ios/`, `macos/`) stays and still builds with Flutter.

## Features

- **Two-way audio (full duplex)**: press **Connect** and talk naturally, both
  directions at once, until either side presses **Hang up**.
- **Auto-answer**: an incoming connection opens at once, with a chime, like an
  intercom. Turn off *Answer automatically* in Settings to ring with
  **Accept / Decline** instead. While ringing, your microphone stays off.
- **Talk to one peer or to Everyone**: *Everyone* connects to all online
  intercoms at once. You hear all of them mixed together and they all hear you.
- **Groups**: any peer can create a named group (**Groups → New**) and pick
  its members. The group appears on every member's device, and any member
  can rename it, invite more peers (⋮ → *Edit / invite…*) or leave it.
  Calling a group connects everyone online in it, and **everyone hears
  everyone**, like a group conversation. Calling a group that is already
  talking joins the call. Members that can't reach each other directly
  (e.g. one on the LAN, one on a VPN) are heard through a member that
  reaches both.
- **IP cameras**: cameras have their own **Cameras** tab next to *Peers*;
  add one there with **Add camera**.
  - *TP-Link Tapo* (tested on a Tapo C200C): call it like a peer to hear its
    microphone and talk through its speaker, or include it when you call
    *Everyone*. It needs the camera's IP address and the password of your
    Tapo account, which stays on your device and is sent only to the camera.
    To see the **picture**, also enter the *camera account* from the Tapo
    app (camera settings → Advanced settings → Camera account); it also lets
    the app listen (RTSP) if a firmware update ever makes the camera refuse
    the Tapo password, since TP-Link doesn't document that protocol.
  - *Other (RTSP)*: most other IP cameras. Enter the camera's RTSP address
    (from its manual or app, e.g. `rtsp://192.168.1.20:554/stream1`) and,
    if it needs one, its user name and password. You see its picture;
    calling it lets you listen if its sound is G.711 (you can't talk to it,
    and *Everyone* leaves it out).
  - Select a camera and press **Turn on camera** to watch it, with or
    without a call (the button is only there for cameras). The picture has
    no sound: call the camera to hear it.
  - **Zoom** with the 🔍 **+ / −** buttons on the picture, by pinching, or by
    double-tapping a spot (2× there; double-tap again to zoom out); drag to
    look around while zoomed in (digital zoom, any camera).
  - **Pan & tilt** (Tapo only): the ✥ button on the picture shows arrows;
    press one to turn the camera a step, hold it to keep turning. It uses
    ONVIF (port 2020) with the camera account. Tapo cameras also have an
    **SD/HD** switch on the picture.
  - **When the picture won't open**, the app asks the camera itself, step
    by step, and shows under *No picture* where it stopped (also in the
    debug log): port closed, connected but never answering (stuck), camera
    account refused, or no free stream (too many viewers). If a Tapo that
    shows online fails 3 times in a row, the picture asks *"The camera
    isn't answering. Reboot camera?"*, the same as ⋮ → **Reboot camera**.
  - The **Test** button in the dialog says what works. The headless Pi node
    keeps cameras for calls, but shows no pictures.
- **Export / import the lists**: ⋮ → **Export peers** and ⋮ → **Export
  cameras** each save one list to its own JSON file (or copy it); ⋮ →
  **Import list** adds either one (or an older file with both) on another
  device (Android, Windows or Linux), keeping what's already there. Camera
  passwords are included unless you untick *Include camera passwords*, so
  keep the cameras file private.
- **Choose the microphone and sound output** (*Settings*): on Android the
  built-in microphone, a wired 3.5 mm headset, a USB microphone or a
  Bluetooth headset; on Windows, Mac and Linux any microphone and sound
  output the system lists (3.5 mm jack, USB, Bluetooth, …). The choice applies
  at once, also during a call, and is remembered; if that device is
  unplugged, the system default is used. On Android the sound output
  (speaker, earpiece, 3.5 mm / USB headset, Bluetooth) is picked with the
  output button during a call. The Pi node takes `mic-device` /
  `speaker-device` in its config (`--list-devices` shows the names).
- **Switch with one tap**: pick another peer and press Connect. The current
  line is hung up and the new one opens.
- **See who is speaking**: each participant (and *You*) has a card that
  lights up with a green ring and level bars while they talk, the status
  reads "*Gate is speaking*", and the peer list shows *Speaking…*. With
  *Everyone* you can tell the voices apart.
- **Know when someone connects**: an in-app "*Gate connected*" message. If
  the window is hidden, Windows, Linux and Mac show a notification, and the
  tray / menu bar icon names who's speaking. On Android, the background-mode
  notification shows "*Connected with Gate*" or "*Gate wants to talk*". The
  Orange Pi / Raspberry Pi node logs "*🔊 Gate is speaking*".
- **Video calls (Android, Windows and Linux)**: during a call, press
  **Camera on** to send your camera. It never turns on by itself: every call
  starts with the camera off. On Android, the **switch** button flips between
  the front and back camera. On Windows and Linux (PC and Raspberry Pi
  desktop app), the camera menu lists the built-in webcam and any USB
  webcam, so you can choose one. The other side sees your video (the
  headless node ignores it). With *Everyone* it works like the audio: the caller sees
  every member, and the members see the caller. Your own picture shows as a small self-view. Video
  adapts to the network: pictures are dropped rather than delaying the
  audio. On Android the camera pauses while the app is in the background.
  While your camera is on, the **SD/HD** button picks what you send:
  640×480 or 1280×720 (needs good Wi-Fi; remembered).
  Each peer's video can be zoomed (up to 3×): zoom buttons on the tile,
  pinch, double-tap a spot, and drag while zoomed in.
- **Encrypted calls**: every connection between intercoms is end-to-end
  encrypted (X25519 key exchange, ChaCha20-Poly1305), audio and video
  included, so nobody else on the network can listen in. The call screen
  shows 🔒 *Encrypted · 123 456*: the same 6-digit security code appears on
  both devices, and tapping it explains how to compare. Optionally set an
  **intercom password** (*Settings*, or `password` in the node's
  `node.conf`) on every device: then only intercoms with that password can
  connect at all; one with another password shows *Different intercom
  password*.
- **Volume**: adjust the **speaker** (how loud the other side plays) and
  the **microphone** (how loud you are heard) from 0 to 200%, any time:
  the 🔊 button in the app bar, or the volume button during a call. Changes
  apply at once and are remembered. Above 100% boosts quiet audio. Works on
  Android, Windows and Linux; on the headless node use `speaker-volume` /
  `mic-volume` in `node.conf`. (The device's own volume keys still work
  too.)
- **Mute** and a call timer.
- **Android audio output picker**: during a call, tap the output button to
  switch between **Speaker**, **Phone (earpiece)**, a **Bluetooth headset**
  (listed by name; its microphone is used too) and a **wired headset**. Calls
  start on Bluetooth if one is connected, else a wired headset, else the
  speaker. Connecting a headset mid-call switches to it, and if it
  disconnects the audio falls back automatically.
- **Echo handling**: Android uses the phone's echo canceller. PCs and boards
  use software echo suppression, which lowers your mic while the other side
  talks so they don't hear themselves. Turn it off with a headset.
- **Zero configuration**: intercoms on the same LAN/Wi-Fi find each other
  automatically with UDP broadcast. No server and no accounts.
- **Self-update (1.9.1+)**: your own update server (no public IP needed)
  decides which version every intercom runs, upgrade or downgrade, from an
  admin web page. See *Self-update* below.
- **Gateway web page**: `gundil-intercom-gateway` on Linux, Raspberry Pi, Orange Pi
  and Windows has its own settings page (`http://<device>:8781`, LAN only),
  like LuCI on OpenWrt. See *Cameras from outside (gateway)* below.
- **Battery saving on phones**: while no call is on, Android and iPhone slow
  down their keep-alives, more so on mobile data or in Low Power Mode.
- **Reliable**: a member that stops responding (crash, Wi-Fi lost) is dropped
  after 8 s. Unanswered calls time out after 30 s. Calling each other at the
  same moment just connects.
- **Starts with Windows (or Linux / Mac login)**: optional. It starts in the
  system tray or menu bar at sign-in, so the intercom is always ready to
  receive.
- **System tray (Windows, Linux) and menu bar (Mac)**: minimize or close the
  window and it keeps running there. Use the icon to open it again or quit.
  It shows who you're connected with, and a notification appears when a
  line opens while the window is hidden.
- **Peers stay in the list**: every peer that's been discovered or added by IP
  stays in the list across restarts, greyed out while offline, until you
  remove it. The app keeps retrying in the background, so a peer comes online
  automatically. This also works on networks that block broadcast.
- **Edit peers**: every peer has a ⋮ menu (or long-press) to rename it, change
  its IP/port, or remove it. If a saved device gets a new
  IP, the saved address updates itself once the device is seen again.

## Internet calls (outside home, no VPN)

Turn on **⚙ Settings → Internet calls (STUN + UDP hole punching)** on every
intercom. Then the intercoms find each other from anywhere, also on mobile
data. They need a shared secret, either:

- **the intercom password** (the same on every device, at least 10
  characters), or
- **no password and a home key**: pair each device once, nothing to type.

### Pairing (Internet calls without a password)

With no intercom password, Internet calls use a **home key**, a random
256-bit key. **⚙ Settings → Internet calls → Pairing**:

1. On the first intercom: **This is the first intercom** makes the key.
2. On each other device, once:
   - **Ask an intercom on this Wi-Fi**: the paired intercom shows *Allow
     Phone to use Internet calls?* with a code. Check both show the same
     code, then tap **Allow**. The key goes over the encrypted LAN link, and
     only after Allow.
   - or **Scan pairing QR** (phones) of the code shown by a paired intercom
     under **Show pairing code**,
   - or **Paste pairing code** (`GUNDIL-PAIR-…`, e.g. copied to a PC).
3. Paired devices show the same *home key 7F3A-91C2*.

The gateway and the headless node get the code too: `home_key =` in
`gateway.conf` or the router's LuCI page, `home-key =` in `node.conf`. A
lost phone: **New home key** on one intercom locks out every device with the
old key; then pair your own devices again. **Unpair this device** forgets
the key on that device only (to pair it again, or make it the first
intercom); the others keep working. With a password set, the password
is used and pairing isn't needed. On the LAN nothing changes: without a
password anyone on your Wi-Fi can connect, as before.

- **Finding each other:** each intercom announces itself on 5 public
  [Nostr](https://nostr.com) relays at once (`relay.damus.io`, `nos.lol`,
  `relay.primal.net`, `nostr.mom`, `relay.nostr.band`). The announcements
  are encrypted with a key from the password (scrypt) or the home key, so
  the relays only see random keys, a hash and ciphertext.
- **Connecting:** when you call, the two intercoms ask public STUN servers
  (Google, Cloudflare) for their public address, exchange them through the
  relays (encrypted), and punch a hole through both NATs with UDP. The call
  then goes **directly** between the two devices, end-to-end encrypted like
  on the LAN, with 64 kbit/s audio (IMA ADPCM) instead of 256.
- **On the LAN or a VPN** the direct connection is still used first.
- **What it needs:** NATs that keep one public port per socket ("cone",
  most home routers and many carriers, CGNAT included). **⋮ More → Check
  network** shows yours. Between two *symmetric* NATs a direct path isn't
  possible and the app says so; there's no relay server.
- **Battery:** while idle only the relay connections stay open; the direct
  link is made when a call starts and closed a minute after it ends.
- Peers seen only over the internet show **🌐**, and so do calls over it.
- The headless node: `internet = true` in its config (plus `home-key =`
  without a password).

### Cameras from outside (gateway)

Cameras can't punch holes themselves, so a device at home on the cameras'
LAN passes their connections through (picture, listen, talk, pan & tilt,
reboot), end-to-end encrypted:

- an intercom (the app on a PC, or the Pi node with `share-cameras = true`)
  with **⚙ Settings → Share home cameras over the internet** on, or
- **`gundil-intercom-gateway`**: a small program (one file, about 7 MB) for an
  **OpenWrt router**, a Raspberry Pi / Orange Pi, a Linux server or a
  Windows PC (as a service), when no intercom runs at home all the time.

Away from home, a camera that doesn't answer directly is reached through the
gateway (its line in the list says *via …* 🌐); back home it's direct again.
The gateway only forwards to devices on its own LAN (its private /24
networks), never to the internet or to itself. **Cameras on another
network** (a camera VLAN, a routed subnet): list them as *Other networks*
(`extra_subnets = 192.168.2.0/24, 10.20.0.0/16` in the config, the web page,
LuCI, or `deploy-gateway.sh --subnets …`). Only private networks are
accepted (10.x, 172.16–31.x, 192.168.x, 100.64–127.x), and the gateway
device must be able to reach them (it routes there, or is the router). Apps
before 1.11 understand only /24 networks there.

**From your computer over SSH** (any of the devices below):
`gateway/packaging/deploy-gateway.sh root@192.168.1.1 --home-key` finds out
whether the device runs OpenWrt (opkg or apk), Linux or Windows and its CPU,
downloads the matching package of the **newest release** (or `--version
X.Y.Z`, or `--package FILE`; without GitHub it uses its own version), installs it (with the LuCI page on OpenWrt), saves the
settings you give (`--home-key` or `--password`, which it asks for,
`--name`, `--share-cameras yes|no`, `--subnets "192.168.2.0/24"`,
`--update-server CODE`; other settings are
kept), restarts the gateway and runs the network check. Running it again
upgrades. From the next release it is also attached to each release as
`app-gundil-intercom-gateway-deploy.sh` (no version in its name), so this always gets
the current one:

```sh
curl -fLO https://github.com/monarsh/Gundil-Intercom/releases/latest/download/app-gundil-intercom-gateway-deploy.sh
chmod +x app-gundil-intercom-gateway-deploy.sh
./app-gundil-intercom-gateway-deploy.sh root@192.168.1.1                  # newest release
./app-gundil-intercom-gateway-deploy.sh --version 1.9.2 root@192.168.1.1  # a given one
```

To remove it again, from your computer (`app-gundil-intercom-gateway-uninstall.sh`,
in every release): `./app-gundil-intercom-gateway-uninstall.sh root@192.168.1.1`. It
stops the gateway and removes the program (and the LuCI page) on OpenWrt,
Linux or Windows, and keeps the settings and the home key so deploying again
picks up where it left off; `--purge` deletes them too. It asks first
(`-y` doesn't), and leaves an update server on the same device alone.

By hand:

**OpenWrt** (e.g. a router with an ARM 64-bit CPU, `…-openwrt-aarch64.ipk`):

```sh
scp gundil-intercom-gateway-*-openwrt-aarch64.ipk root@192.168.1.1:/tmp/
ssh root@192.168.1.1
opkg install /tmp/gundil-intercom-gateway-*-openwrt-aarch64.ipk
uci set gundil-intercom-gateway.main.password='your intercom password'   # or, without a password:
# uci set gundil-intercom-gateway.main.home_key='GUNDIL-PAIR-...'      (the app's pairing code)
uci set gundil-intercom-gateway.main.share_cameras=1
uci commit gundil-intercom-gateway
/etc/init.d/gundil-intercom-gateway start
gundil-intercom-gateway --check --config=/var/etc/gundil-intercom-gateway.conf
logread -e gundil
```

**Web page (LuCI):** also install `gundil-intercom-gateway-*-openwrt-luci.ipk` (the
same file for every router) and open **Services → Gundil Intercom gateway** in the
router's web interface. Set the intercom password, or paste the **Home
key** (pairing code) if your apps use none, tick **Share home cameras**,
press **Save & Apply**. The page shows whether the gateway runs,
and has **Check network**, **Show log**, **Restart**, **Check for updates**
and **Install update** buttons, so no SSH is needed after installing:

```sh
scp gundil-intercom-gateway-*-openwrt-aarch64.ipk gundil-intercom-gateway-*-openwrt-luci.ipk root@192.168.1.1:/tmp/
ssh root@192.168.1.1 'opkg install /tmp/gundil-intercom-gateway-*.ipk'
```

**OpenWrt 25 and newer** use `apk` instead of `opkg` (`opkg: not found`).
Take the `…-openwrt25-….apk` files instead; they aren't signed with
OpenWrt's key, so add `--allow-untrusted`:

```sh
scp gundil-intercom-gateway-*-openwrt25-aarch64.apk gundil-intercom-gateway-*-openwrt25-luci.apk root@192.168.1.1:/tmp/
ssh root@192.168.1.1 'apk add --allow-untrusted /tmp/gundil-intercom-gateway-*.apk'
```

Upgrades the same way; your settings in `/etc/config/gundil-intercom-gateway` are kept.
Remove with `apk del luci-app-gundil-intercom-gateway gundil-intercom-gateway`.

**Raspberry Pi / Orange Pi / Linux PC:** `tar xzf gundil-intercom-gateway-*-linux-*.tar.gz`,
`cd` into it, `sudo ./install.sh`. It starts the gateway and prints the
address of its **web page** and a one-time password (below); set the intercom
password or home key there. Or set `password` / `home_key` in
`/etc/gundil-intercom-gateway.conf` and `sudo systemctl restart gundil-intercom-gateway`.
Log: `journalctl -u gundil-intercom-gateway -f`.

**Windows:** unzip, run `gundil-intercom-gateway.exe install` in an Administrator
prompt. It runs as the *GundilIntercomGateway* service, starts with Windows, logs to
the Event Viewer, and prints the address of its **web page** with a one-time
password; set the intercom password or home key there (or in
`C:\ProgramData\Gundil\gateway.conf`, then restart the service).
`gundil-intercom-gateway.exe uninstall` removes it.

**Web page (Linux, Raspberry Pi, Orange Pi, Windows):**
`http://<device>:8781`, from the local network only (it refuses addresses
from the internet). OpenWrt keeps its LuCI page instead.

The page controls the gateway (password, home key, camera sharing, updates)
and is plain HTTP, so it answers only this device, the private LAN ranges
and Tailscale / carrier VPN addresses (`100.64.0.0/10`). Away from home, use
your VPN into home or an SSH tunnel (`ssh -L 8781:localhost:8781 user@device`,
then `http://localhost:8781`). If your VPN gives other addresses, list its
network in **Settings → Also open this page from** (or `web_allow = 10.8.0.0/24`
in the config; IPv4 or IPv6, at most /8 or /16 wide). Only networks you
trust; never forward port 8781 from the internet.

![The gateway's web page: the home key, name, camera sharing and updates](docs/gateway-web.png)

- **Sign-in** like the update server: one `admin` account with a
  **one-time password** after installing (in the log, and in
  `web-initial-password.txt` next to the gateway's state:
  `/var/lib/gundil-intercom-gateway/` on Linux, `C:\ProgramData\Gundil\` on
  Windows), which must be changed at the first sign-in; signed out after 30
  minutes without activity; locked for 5 minutes after 5 wrong passwords.
- **Status:** running or waiting for the settings, version, key (the home
  key's fingerprint, to compare with the app), relays, NAT type, the shared
  LAN; **Check network** and **Restart**.
- **Settings:** intercom password or home key (never shown again once
  saved), name, camera sharing, other networks, cameras to check, relays,
  self-update and the update server. **Save and restart** writes them into the config file
  (comments kept) and restarts the gateway in place; the page stays signed
  in.
- **Updates:** version, self-update and its server, the last check and what
  the server offers; **Check now**, and **Install** (installs the offered
  version now, also when the server says *Ask*; checked against the release
  signature; the gateway then restarts on it).
- **Log:** the gateway's recent log.
- **Lost the password?** On the device: `sudo gundil-intercom-gateway reset-admin`
  (Windows: `gundil-intercom-gateway.exe reset-admin` as Administrator). It removes
  the account and restarts the gateway, which makes a new one-time password.
- `web = off` in the config turns the page off; `web_listen = 0.0.0.0:8781`
  changes its address. Upgrading a gateway installed before the page: run
  `install.sh` (or `deploy-gateway.sh`) again once, so the page may save its
  settings.

Over SSH on any of them: `gundil-intercom-gateway update` asks the update server
what it offers, `gundil-intercom-gateway update --install` installs it and restarts
the gateway (as root / Administrator).

`gundil-intercom-gateway --check` shows the relays, the NAT type and the LAN it
shares; `check_hosts = 192.168.1.50:554` in the config also tries a camera.

## Self-update (update server)

From 1.9.1 every Gundil Intercom can update itself, upgrade or downgrade,
from **your own update server** (`gundil-intercom-update-server`). One server serves
all installs worldwide; it needs **no public IP and no port forwarding**:
the apps reach it like internet calls, through public Nostr relays, STUN and
UDP hole punching.

![The update server's web page: devices, their versions, and the updates
they were offered](docs/update-server.png)

**The server** runs on a Linux PC or server (x86_64), a Raspberry Pi or
Orange Pi, an OpenWrt router, a Windows PC (as a service) or as an AppImage.
Its files are in each release under `server-…` (the apps' files are under
`app-…`). It can run on the same machine as `gundil-intercom-gateway`
(for example both on your OpenWrt router): they are separate programs with
their own settings, data and LuCI pages, and use no fixed ports except the
admin page (TCP 8780).

- **Install** from your computer over SSH: `./deploy.sh root@192.168.1.1`
  (in `server-gundil-intercom-update-server-VERSION-tools.zip`). It finds out whether
  the target is Linux, OpenWrt or Windows and its CPU, uploads the right
  package of the **newest release** (or `--version X.Y.Z`; without GitHub it
  uses its own version) and installs it. `./deploy.sh --web-only user@host` copies only the
  web page files (`web/`), for example after you changed them. **Remove** it the
  same way: `./uninstall.sh user@host` (also in every release as
  `server-gundil-intercom-update-server-uninstall.sh`, next to
  `server-gundil-intercom-update-server-deploy.sh`). It keeps the data folder with the
  **server key**, so a new install has the same server code; `--purge`
  deletes everything, after which every app needs a new server code. A
  gateway on the same device is left alone. By hand:
  `sudo ./install.sh` (Linux), `apk add --allow-untrusted …openwrt25-….apk`
  (OpenWrt 25), `gundil-intercom-update-server.exe install` (Windows, as
  Administrator).
- **On OpenWrt, LuCI** (`…-openwrt25-luci.apk` / `…-openwrt-luci.ipk`):
  **Services → Gundil Intercom update server** shows whether it runs, its version and
  server code (Copy), the one-time password of a new admin account, and an
  **Open admin page** button; sets the admin page address, the data folder
  (e.g. a USB disk for kept files), the GitHub repository and relays; and has
  **Show log**, **Restart**, **Reset portal** and **Reset all**. Devices,
  versions and the policy stay on the server's own admin page.
- **Web page:** `http://<server>:8780`. There is one account, `admin`; no
  other users can be created. After a new install it has a **one-time
  password** (in the server's log and in `initial-password.txt` in its data
  folder), which must be changed at the first sign-in before anything else.
  The page **signs out after 30 minutes without activity**; 5 wrong passwords
  lock the sign-in for 5 minutes.
- **Automatic versions** (Versions tab → **Automatic**): *Add each new
  release from GitHub by itself* (checked a minute after start and every 6
  hours, or **Check now**), *Keep copies of every platform's files on this
  server* (about 1 GB per version: mind the data folder's free space), and
  *Keep only the newest version*, which removes older versions and their
  files once the new one's copies are complete. A version a device is
  pinned to, or that the policy names, is kept, so those devices still have
  something to install; if a copy fails, nothing is removed.
- **Move the server** to another machine with the **same server code**:
  the code is the public half of the server key, and the apps trust only
  the server holding the key, so the key moves. Old server: **Server tab →
  Export server key** (asks for the admin password again; the key is a
  secret). New server: **Import a server key** → it restarts with the same
  code, and the old key is kept as `keys.json.old-…`. Or
  `gundil-intercom-update-server export-key` / `import-key -` with the server
  stopped. Devices, versions and the policy don't move: add the versions
  again; the devices check in by themselves.
- **Update the server itself:** **Server tab → Update this server** shows
  its version and the newest release on GitHub (looked up when the tab
  opens; a new one is also noted in the log once a day). **Update to X**
  downloads this platform's file, checks it against the release's signed
  `SHA256SUMS.txt` (builds with the release key refuse anything else),
  replaces the program and its web page and restarts; sign in again.
  **Install new versions automatically** (off by default) checks GitHub
  every 6 hours and does the same by itself. The devices aren't affected:
  offer the new version to them on the Versions tab (or use Versions →
  Automatic). On Linux the service user now owns
  `/opt/gundil-intercom-update-server`; installs made before this button run `install.sh` or
  `deploy.sh` of the new version once, then the button works.
  - **Devices:** every device that checked in: name, platform, version, last
    seen; **pin** one device to a version.
  - **Policy:** per kind of device (Android, Windows, Mac, iPhone, Linux,
    headless node, gateway) the version to run (newest, or a specific one:
    older = **downgrade**) and the action: *Off*, *Ask* (the app shows it and
    the user installs) or *Install automatically* (when no call is on). Kinds
    you haven't set get the **newest version with *Ask***: people choose
    when to install, so a bad release can't spread by itself.
  - **Versions:** add releases from GitHub (optionally keep copies of the
    files on the server), or upload release files (with the release's
    `SHA256SUMS.txt` and `SHA256SUMS.txt.sig`). Each version shows whether
    it is **signed**.
  - **Server:** the **server code**, the network check, the log, the password.
- **Reset the portal:** `sudo gundil-reset-portal` gives a new admin account
  with a new one-time password (devices and versions are kept); `--all` also
  forgets devices, policy and versions; `--all --new-key` also makes a new
  server key (every app then needs the new server code). Windows:
  `reset-portal.ps1 [-All] [-NewKey]`.

**The apps** trust only the server whose code they have. Put the server code
(Server tab) into the GitHub repository variable `GUNDIL_UPDATE_SERVER`
(Settings → Secrets and variables → Actions → Variables): every build is then
made with it. Or paste it in an app: **⋮ More → Updates → Update server**.
Devices check in a minute after start and every 6 hours (⋮ More → Updates
→ Check now to ask at once). Every file is checked against the SHA-256 the
server sends over the encrypted link; files come from the server when it
keeps a copy, otherwise (or when that fails) from the GitHub release.

**Other update servers.** Anyone can run their own server and paste its code
into their apps (⋮ More → Updates → Update server; the gateway's
`update_server`, the node's `update-server`); clearing it goes back to the
built-in one.

**Signed releases.** Each release's `SHA256SUMS.txt` is signed
(`SHA256SUMS.txt.sig`, ECDSA P-256) with a key that only GitHub holds, and
every app, headless node and gateway built with the public key installs a
file only when the signature is good and the file's SHA-256 is in that
signed list. So an update server, even a stolen one or someone else's, can
only offer files of real releases; unsigned versions show as *not signed* on
the server and are refused by the devices. Setting it up, once:

1. On your computer: `tool/make_release_key.sh` makes the key and prints
   what to add.
2. GitHub, Settings → Secrets and variables → Actions: the **secret**
   `GUNDIL_RELEASE_SIGNING_KEY` (the private key's PEM) and the **variable**
   `GUNDIL_RELEASE_KEY` (the public key it printed).
3. Keep the private key file offline as a backup and delete it from the
   computer.

From then on every release build signs its `SHA256SUMS.txt`
(`tool/sign_release.sh`; the build fails if the secret is missing or doesn't
match the public key) and builds the public key into the apps. The
**sign-release** workflow (Actions → sign-release → Run, with a tag) signs an
older release without rebuilding it, so devices can still go back to it.
Builds without `GUNDIL_RELEASE_KEY` (forks, your own builds) don't check.

| Device | Upgrade | Downgrade |
|---|---|---|
| Windows (installed) | installs silently and restarts (Windows asks for administrator approval) | yes |
| Linux AppImage | replaces the file and restarts | yes |
| Headless node, gundil-intercom-gateway | replace their program and restart (*Install automatically* only: nobody to ask) | yes |
| Android | downloads; Android asks to tap **Install** | no (Android refuses an older version without uninstalling) |
| Mac | the zip goes to Downloads and is shown in Finder (the app can't replace itself) | same |
| iPhone, Windows portable, Linux tar.gz | shown only, install by hand | – |

Versions before 1.9.1 can't update themselves: a device downgraded to one
stays there until it's updated by hand.

## Orange Pi PC / Raspberry Pi (headless node)

Small Linux boards with a microphone and a speaker can be intercom stations
without a screen. The **headless node** joins the same intercom network,
**answers incoming connections automatically** (two-way, like a door
station), connects to a chosen intercom with a **GPIO button** (or USB
key/foot pedal), drives an optional LED, and starts on boot.

- Orange Pi PC (32-bit ARM, built-in mic + speaker jack):
  `gundil-intercom-node-linux-arm.tar.gz`
- Raspberry Pi (USB mic or USB sound card; jack, USB or HDMI speaker): `…-arm`
  for 32-bit Raspberry Pi OS, `…-arm64` for 64-bit

Setup, wiring, pin tables and audio troubleshooting are in
**[node/README.md](node/README.md)**.

```bash
tool/build_node.sh arm      # or arm64 / x64  -> build/node/*.tar.gz
```

## How it works

```
 ┌──────────── Device A ────────────┐            ┌──────────── Device B ────────────┐
 │ Flutter UI (lib/ui)              │            │                                  │
 │   │                              │  UDP 47800 │                                  │
 │ IntercomService ── Discovery ────┼─ broadcast ┼──── Discovery                    │
 │   │      │                       │   beacons  │                                  │
 │   │   PeerConnection ────────────┼─ TCP 47801 ┼──── PeerConnection               │
 │   │      (framed protocol)       │            │                                  │
 │ AudioEngine ─ FFI ─ intercom_audio (C, miniaudio)                                │
 │   PulseAudio/ALSA · WASAPI · AAudio/OpenSL ES                                    │
 └──────────────────────────────────┘            └──────────────────────────────────┘
```

| Layer | File | Notes |
|---|---|---|
| Discovery | `packages/intercom_core/lib/src/discovery.dart` | JSON beacon every 2 s to `255.255.255.255` and each interface's /24 broadcast address. A peer counts as offline after 7 s without a beacon. |
| Transport | `packages/intercom_core/lib/src/peer_connection.dart` | One persistent TCP socket per peer pair, `TCP_NODELAY`. |
| Protocol | `packages/intercom_core/lib/src/protocol.dart` | Each frame is `[type:1][length:4 BE][payload]`. |
| Encryption | `packages/intercom_core/lib/src/secure_channel.dart` | X25519 key exchange per connection, HKDF-SHA256, ChaCha20-Poly1305 per frame; optional password (PBKDF2) mixed into the keys. |
| Conversation logic | `packages/intercom_core/lib/src/intercom_core.dart` | Peers, connect / accept / hang up, liveness, audio pump. Pure Dart, shared by the app and the headless node. |
| Mixer | `packages/intercom_core/lib/src/mixer.dart` | Per-peer jitter buffers (60 ms prebuffer, 300 ms cap) mixed for the speaker; about 100 ms queued in the device. |
| Echo suppression | `packages/intercom_core/lib/src/echo_suppressor.dart` | Lowers the mic by about 22 dB while the far end talks, unless you speak clearly louder (barge-in). |
| Audio I/O | `packages/intercom_audio` | Flutter FFI plugin built on [miniaudio](https://miniaud.io), with lock-free ring buffers between the native audio threads and Dart. On Android it uses the voice-communication path, which has the echo canceller. |
| Android glue | `android/.../GundilApp.kt` etc. | Mic permission, Wi-Fi multicast lock, call audio mode and speaker routing, background service. |

### Wire protocol (v4)

Each connection starts with a **key exchange**: both sides send `0x10 KEY`
`[version=1][X25519 public key:32]` in plaintext. From the shared secret,
HKDF-SHA256 (salted with the PBKDF2 hash of the intercom password, or a fixed
value without one) derives a ChaCha20-Poly1305 key for each direction and the
6-digit security code. Every other frame then travels as `0x11 SEALED`:
ChaCha20-Poly1305 of `[type:1][payload]` with a 16-byte tag; the nonce is a
per-direction frame counter, so replayed, dropped or reordered frames are
rejected. A first frame that doesn't decrypt means a different password, and
the connection is closed. The frames below are what's inside.

| Code | Type | Payload |
|---|---|---|
| `0x01` | HELLO | `{"id","name","platform","port","v","video"}` (sent by both sides when the connection opens; `video` is true for apps that can show video) |
| `0x02` | OPEN | `{"sampleRate":16000,"group":bool}` (asks to open a two-way line) |
| `0x05` | ACCEPT | – (sent automatically when auto-answer is on) |
| `0x06` | REJECT | `{"reason":"busy"\|"declined"\|"timeout"}` |
| `0x03` | CLOSE | – (hang up) |
| `0x04` | AUDIO | PCM16 little-endian, mono, 16 kHz, about every 20 ms, **both directions** while connected |
| `0x08/0x09` | PING / PONG | – (every second while connected; 8 s of silence = lost) |
| `0x0A` | VIDEO | `[rotation:1][JPEG]`, about 640×480 at up to 15 fps while the camera is on; just the rotation byte = camera off. Only sent to peers whose HELLO has `"video":true` |
| `0x0C` | GROUP | `{"id","name","members":[{"id","name"}],"updated","owner"}` (a group's details; the newest copy wins. HELLO lists `"groups":{id:updated}` so peers send newer copies on connect) |
| `0x0D` | ROSTER | `{"groupId","members":[{"id","name","port","addrs"}]}` (group call: who the sender is connected to; the others connect to those with OPEN `"join":true`) |
| `0x0E` | RELAY_AUDIO | `[id length:1][id][PCM]` (group call: audio of a member the receiver can't reach directly) |
| `0x0B` | VIDEO_ACK | – (one per VIDEO frame; at most 2 unacknowledged pictures per peer, so video never queues up in front of the audio) |

Each device is in at most one conversation, so a second caller gets *busy*.
With *Everyone*, the caller is the hub: each member streams to the hub and the
hub's mixer combines them. A group call is a mesh instead: OPEN carries
`"groupId"`, every member connects to every other one and mixes what it
hears. **All devices must run protocol v4** (this
version, with encryption); older builds show as "Needs update".

UDP discovery beacons (name, platform, port) stay unencrypted so intercoms can
find each other; they carry no audio or video.

## Building

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install)
(stable, 3.32 or newer). The audio library is vendored, so it needs no extra
packages.

```bash
flutter pub get
flutter test                      # unit + end-to-end (localhost TCP) tests
```

**Linux** (needs `clang cmake ninja-build pkg-config libgtk-3-dev`):

```bash
flutter build linux --release
./build/linux/x64/release/bundle/gundil_intercom
```

**Linux AppImage** (one file that runs on most distributions, x86_64; the
script also builds aarch64 on an ARM machine):

```bash
flutter build linux --release
tool/build_appimage.sh        # -> build/GundilIntercom-1.0.0-x86_64.AppImage
```

To run it: `chmod +x GundilIntercom-*.AppImage && ./GundilIntercom-*.AppImage`.
It uses the system's GTK 3 and sound system (PipeWire, PulseAudio or ALSA),
which every desktop distribution has. On distributions without FUSE 2
(e.g. Ubuntu 22.04+), install `libfuse2` (`libfuse2t64` on 24.04), or run it
with `--appimage-extract-and-run`. *Settings → Start automatically at login*
works from the AppImage too.

**Windows** (needs Visual Studio 2022 with "Desktop development with C++"):

```powershell
flutter build windows --release
build\windows\x64\runner\Release\gundil_intercom.exe
```

To build the installer (`setup.exe`) as well, install
[Inno Setup 6](https://jrsoftware.org/isinfo.php) and run:

```powershell
iscc /DMyAppVersion=1.0.0 installer\windows\gundil_intercom.iss
# -> build\installer\gundil-intercom-setup-1.0.0.exe
```

The installer puts the app in Program Files, adds a Start-menu shortcut (a
desktop shortcut is optional) and a Windows Firewall rule for the intercom's
ports, and registers a normal uninstaller. CI copies the Visual C++ runtime
DLLs into the bundle, so the app also runs on a fresh Windows install.

**Android** (needs the Android SDK with the NDK; minSdk 24):

```bash
flutter build apk --release --split-per-abi
adb install build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Every push runs `.github/workflows/build.yml`, which tests the code and uploads
these artifacts: the Linux x86_64 **AppImage** and x64 tarball (the arm64
desktop app is no longer built: last release 1.13.0), the Windows installer (`gundil-intercom-windows-setup`), a
portable Windows folder, Android APKs, and the headless node for 32-bit and
64-bit ARM boards.

## Usage

1. Start the app on two or more devices on the **same LAN or Wi-Fi**. They
   appear in each other's list within about 2 seconds.
2. Choose **Everyone**, a group or one peer in the list and press
   **CONNECT**.
3. The other side opens automatically (or rings, if it has *Answer
   automatically* turned off). Both of you can now talk and listen at the
   same time. The timer and level meters show the line is live.
   Press **Camera on** for video (and the switch button for the other
   camera on Android, or the camera menu on Windows and Linux to pick a
   webcam). The first time, Android asks for camera permission. On Linux
   your user needs access to `/dev/video*` (desktop logins normally have
   it; otherwise `sudo usermod -aG video $USER` and log in again).
4. Press **HANG UP** (either side) to end it. **Mute** turns your
   microphone off without hanging up.
5. If a peer doesn't appear, press **+ Add peer** in the *Peers* tab and enter the IP
   address shown in that device's *Settings*. A peer you add stays in the list
   until you remove it, even after the app restarts.
6. Use a peer's **⋮** menu to **Edit** it (name, IP, port) or **Remove** it.
   Discovered peers stay in the list on their own.

### Windows system tray

While Gundil Intercom runs, its icon is in the notification area (bottom
right; Windows may tuck it under the **^** arrow at first. Drag it onto the
taskbar to keep it visible).

- **Minimize** or **close (X)**: the window hides to the tray and the
  intercom keeps receiving. You get a one-time balloon saying so.
- **Click** the tray icon: open the window.
- **Right-click** the tray icon: **Open** / **Exit**. *Exit* really quits.
- **Hover**: shows the status, e.g. "Gundil Intercom — Office-PC is talking".
- Starting the app again while it's in the tray just opens the running window
  (only one copy runs at a time).

To have the X button quit the app instead, turn off **Settings → Minimize to
tray**.

### Linux system tray

On Linux (PC and Raspberry Pi desktop app) the intercom also lives in the
tray, through the standard *StatusNotifierItem* tray protocol:

- **Close (X)**, or **minimize** on X11: the window hides to the tray and the
  intercom keeps receiving. A one-time notification says so.
- **Click** the tray icon for its menu: the status line (e.g. "Gundil
  Intercom — Gate is speaking"), **Open Gundil Intercom** and **Exit**.
  A middle click opens the window directly on most desktops.
- A notification appears when a line opens or someone rings while the
  window is hidden.
- Starting the app again (menu, desktop icon) opens the running window: only
  one copy runs at a time.

It works out of the box on Ubuntu, KDE Plasma, Xfce, Cinnamon, MATE and
LXQt. It needs:

- the `libayatana-appindicator3-1` library (already installed on most
  desktops; otherwise `sudo apt install libayatana-appindicator3-1`, or
  `libappindicator-gtk3` on Fedora/Arch),
- a desktop with a tray. **Plain GNOME** (Fedora, Debian) needs the
  *AppIndicator and KStatusNotifierItem Support* extension (Ubuntu ships it).
  **Raspberry Pi OS** shows tray icons on its X11 (LXDE) desktop; on the
  newer Wayland panel it depends on the version.

Without a tray, nothing changes: the window minimizes to the taskbar, the
*Minimize to tray* setting isn't shown and closing the window quits. If the
tray disappears while the window is hidden (panel restarted, extension
turned off), the window comes back by itself.

### Mac menu bar

On macOS the intercom has a menu bar icon (top right of the screen):

- **Close** or **minimize**: the window hides to the menu bar, its Dock icon
  goes away, and the intercom keeps receiving.
- **Click** the menu bar icon for its menu: the status line (e.g. "Gundil
  Intercom — Gate is speaking"), **Open Gundil Intercom** and **Quit**.
- Opening the app again (Finder, Launchpad, Spotlight) shows the running
  window.
- A notification appears when a line opens or someone rings while the window
  is hidden; click it to open the window. macOS asks once whether to allow
  notifications.
- App Nap is off while it runs, so talk plays at once with the window hidden.
  The Mac can still sleep; while it sleeps nothing is received.

To have the close button quit the app instead, turn off **Settings → Keep
running in the menu bar**. **Cmd+Q** always quits.

### Start automatically

- **Windows**: tick *"Start Gundil Intercom automatically when I sign in"* in
  the installer, or turn on **Settings → Start with Windows** in the app
  later. It starts hidden in the system tray. (This uses the per-user
  `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` entry. You can also
  turn it off in Task Manager → *Startup apps*.)
- **Linux**: **Settings → Start automatically at login** creates
  `~/.config/autostart/gundil-intercom.desktop`. It starts hidden in the
  tray (or minimized when the desktop has no tray).
- **macOS 13 or later**: **Settings → Start automatically at login** adds the
  app to *System Settings → General → Login Items*. It starts hidden in the
  menu bar.
- **Android**: see *Background mode on Android* below.
- **iPhone**: see *Background mode on iPhone* below.

Without the installer, you can do it by hand on Windows: press **Win+R**, type
`shell:startup`, and put a shortcut to `gundil_intercom.exe` in that folder.
Add `--minimized` to the shortcut's target if you want it to start minimized.

### Background mode on Android

By default Android pauses an app shortly after you leave it, so it stops
answering. To keep the intercom always reachable:

1. Open **⚙ Settings → Run in background**. Android shows a permanent
   notification, *"Gundil Intercom is ready"*, which it requires for any
   app that keeps running. Tap the notification to open the app.
2. When asked, **allow unrestricted battery use**. Without this, Android cuts
   the app's network while the screen is off.
3. Optionally turn on **Start when phone turns on**, so the intercom starts
   listening after a reboot without opening the app.

In background mode the app keeps running after you press Back or swipe it out
of recent apps. Other intercoms can connect and hold a two-way conversation
with the screen off: it auto-answers, and you can hang up from the app. To
stop it, turn **Run in background** off.

**Battery:** while no call is on, the phone sends as little as it can, and
more slowly on mobile data, where every packet keeps the radio awake for
seconds:

| While idle | Wi-Fi | Mobile data (also with a VPN) |
|---|---|---|
| Wi-Fi power saving | on (off only during a call) | – |
| Keep-alive to linked intercoms | every 15 s | every 30 s |
| Retry of saved intercoms that are offline | every 30 s | every 60 s |
| LAN announcement | every 10 s | none |
| Camera online check | every 30 s | every 2 min |

The other intercoms (1.8.3 or newer) follow the phone's pace on the link
between them. Older ones keep pinging every 5 s, which still works but saves
less, so update them too. A call starts and rings just as fast; an intercom
or camera that comes back can take up to a minute to show as online.
Removing saved intercoms and cameras you no longer use saves more.

Android only lets an app use the microphone in the background if the
background service was started while the app was on screen. After the phone
reboots, background mode comes back but the microphone isn't allowed yet:
incoming connections are heard, but your side is silent until you open
the app once.

Some phone brands (Xiaomi, Huawei, Oppo/Realme, Vivo, Samsung) have extra
power savers. If the intercom still goes quiet, set the app's battery mode
to *No restrictions* / *Unrestricted* and allow *Autostart* in the phone's
settings. https://dontkillmyapp.com has steps for each brand.

How it works: `android/.../IntercomService.kt` is a foreground service
(`specialUse` + `microphone` types) that keeps one long-lived Flutter engine
(`GundilApp.kt`) running and holds a partial wake lock and a Wi-Fi lock.
`BootReceiver.kt` starts it after boot.

Set `P2P_INTERCOM_PROFILE=<name>` to run several separate instances on the same
computer, for example while testing.

### Background mode on iPhone

iOS pauses an app soon after it leaves the screen. To keep the iPhone
answering calls with the screen locked, open **⚙ Settings → Run in
background**.

- **How it works:** the app plays silence in the background (iOS lets an app
  that plays sound keep running). The microphone stays closed until a call,
  so iOS shows no microphone indicator.
- **Other apps:** music and videos in other apps keep playing. During a call
  the intercom takes the sound, as before.
- **Interruptions:** after a phone call, Siri or an alarm, it starts again by
  itself.
- **Battery:** it costs some battery, because the iPhone never fully sleeps
  while it's on. To cost as little as possible, while no call is on it uses
  the same idle pace as Android (see the table above): Wi-Fi or mobile data
  is detected by itself. With **Low Power Mode** on (Settings → Battery) it
  uses the mobile-data pace on Wi-Fi too. Calls ring just as fast. The
  debug log shows the pace, e.g. "On wifi (low power mode): saving battery
  while idle (keep-alive every 30 s)".
- **When it stops:** iOS can still close the app when it runs short of memory,
  or when you swipe it away in the app switcher. Open it once to start again;
  the setting is remembered.

### Firewall and network notes

- Allow **TCP 47801** (audio) and **UDP 47800** (discovery). Windows asks the
  first time you run the app. Allow *Private networks*.
- Guest Wi-Fi with "client isolation" blocks traffic between devices.
- If port 47801 is already taken, the app uses a random port and advertises it
  in its beacons.
- Audio is uncompressed (about 256 kbit/s in each direction while connected)
  and **end-to-end encrypted**, like video. Set an intercom password to keep
  unknown devices from connecting at all.
  It is meant for trusted local networks.

## Versioning

Releases use semantic versioning, `MAJOR.MINOR.PATCH`, tagged `vX.Y.Z`:

- **PATCH** (1.9.1 → 1.9.2): fixes, small tweaks, wording, packaging.
- **MINOR** (1.9.x → 1.10.0): new features or settings that still work with
  older intercoms.
- **MAJOR** (1.x → 2.0.0): breaking changes: older intercoms can't connect,
  saved settings must be reset, a platform is dropped.

Fixes are collected and released together, not one number per fix: the
version is raised only when a release is actually made. A release can be
rebuilt with more fixes under the same number shortly after it came out, but
self-update compares version numbers, so devices that already installed the
first build must install the rebuild by hand. The Android build number (`+N` in `pubspec.yaml`) goes up by one with
every release. Every release is first tried on real devices from a **test build**: run the
workflow by hand with `test` set to `vX.Y.Z-test.N`. It publishes a
pre-release with the Android APKs, the gateway and the update server, named
like a release, so the deploy scripts install it with `--version
X.Y.Z-test.N`. Test builds aren't signed; the update server, self-update and
"newest release" all skip them, and a test build counts as older than its
release. When the real release is published, the build deletes the test
pre-releases (and their tags) of that version and older ones. The version is kept equal in `pubspec.yaml`,
`packages/intercom_core/pubspec.yaml` and
`packages/intercom_core/lib/src/version.dart` (checked by
`test/version_test.dart`), with notes in
`.github/release/changelog/vX.Y.Z.md`.

## Project layout

```
lib/                        Flutter app
  main.dart                 app entry, theme
  src/                      Flutter glue: ChangeNotifier wrapper, settings,
                            platform bridges, autostart, self-update
  ui/                       home page, peer list, connect/hang-up panel
packages/intercom_core/     pure-Dart engine: protocol, discovery, two-way
                            logic, FFI audio bindings, and the headless node
                            (bin/gundil_node.dart, GPIO, config)
packages/intercom_audio/    Flutter plugin that builds the C audio library
                            (miniaudio) for Linux, Windows and Android
node/                       headless node install files (systemd, setup
                            scripts, README for Orange Pi)
tool/build_node.sh          builds node tarballs (arm, arm64, x64)
gateway/                    Go: gundil-intercom-gateway (cameras from outside) and,
                            with -tags updateserver, gundil-intercom-update-server
                            (web/ is its admin page; packaging/ builds both)
docs/                       README pictures (test/readme_screenshot_test.dart
                            makes screenshot.png)
android/ ios/ linux/        platform runners
macos/ windows/
test/                       app tests (protocol, multi-node integration)
```

## License

MIT. miniaudio is public domain / MIT-0.
