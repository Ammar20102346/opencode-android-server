# OpenCode Server on Android (no root, no PC)

[English](README.md) | [العربية](README.ar.md)

Run **OpenCode 2** as a background server on an Android phone using **Termux + Alpine (proot-distro)**, and connect the official **OpenCode Mobile** app locally — no root, no VPN, and no permanent wake lock.

```text
Phone
├── OpenCode Mobile app  ──HTTP──▶  http://127.0.0.1:4096
│                                        │
└── Termux                                ▼
    └── Alpine Linux (proot, no root)
        └── opencode serve + your projects in /root/code
```

Tested on: **Honor X9c (Android 16, ARM64)**, Termux 0.119 (F-Droid), Alpine 3.25, OpenCode **2.7.0**.

---

## Requirements

- **ARM64** phone, Android 10+.
- ~2 GB free storage; 4 GB+ RAM recommended.
- **Termux + Termux:Boot + Termux:Widget from the same source** (preferably [F-Droid](https://f-droid.org/packages/com.termux/)). Do not mix Google Play builds with F-Droid add-ons — they must share the same signature.
- [OpenCode Mobile](https://play.google.com/store/apps/details?id=ai.opencode.mobilecode) from Google Play.
- A model provider connected in OpenCode (`/connect` or an API key).

---

## Install

### 1) Server (in Termux)

```bash
pkg install -y curl
curl -fsSL -o install.sh https://raw.githubusercontent.com/Ammar20102346/opencode-android-server/main/scripts/install.sh
bash install.sh
```

The script installs Alpine and OpenCode, generates a random password, creates the helper scripts and launcher shortcuts, and starts the server. At the end it prints:

```text
Server URL : http://127.0.0.1:4096
Username   : opencode
Password   : <48 hex chars>
```

### 2) Stop Termux from being frozen (important — no VPN, no wake lock)

Android freezes background apps, so the server stops answering unless Termux is open. Fix it once from a computer over **ADB**:

```bash
# Enable Developer options + USB debugging on the phone, then connect it via USB
bash scripts/adb-setup.sh
```

Or manually:

```bash
adb shell settings put global cached_apps_freezer disabled
adb shell cmd deviceidle whitelist +com.termux
adb shell cmd deviceidle whitelist +ai.opencode.mobilecode
adb shell am set-standby-bucket com.termux active
adb shell am set-standby-bucket ai.opencode.mobilecode active
adb shell cmd appops set com.termux RUN_ANY_IN_BACKGROUND allow
adb shell cmd appops set ai.opencode.mobilecode RUN_ANY_IN_BACKGROUND allow
adb shell appops set com.termux SYSTEM_ALERT_WINDOW allow
```

- Disabling `cached_apps_freezer` keeps Termux resident in memory instead of frozen; the phone still sleeps normally (Doze works) and battery impact is negligible.
- `SYSTEM_ALERT_WINDOW` lets Termux:Widget launch shortcuts from the background.
- There is no per-app option to disable freezing for Termux only.

### 3) Connect the OpenCode app

In the app: **☰ → Manage Servers… → Add server / Enter a Server Manually**:

| Field | Value |
|---|---|
| Server address | `http://127.0.0.1:4096` |
| Username | `opencode` |
| Password | output of `cat ~/.local/share/opencode-mobile/server-password` |

After saving, the app connects automatically every time — on any Wi‑Fi or mobile data, with no VPN and no changing address.

> **Why not QR?** The official app rejects pairing codes whose only address is `localhost`/`127.0.0.1`. A LAN address changes with DHCP/randomized MAC. One-time manual entry is the stable option.

### 4) Start on boot

- Open **Termux:Boot** once.
- `~/.termux/boot/oc-autostart` starts `sshd` (if installed) and the server.
- Battery → **Unrestricted** for Termux; under **App launch / Auto-start** enable: Auto-launch + Secondary launch + Run in background.
- Some OEM skins delay the boot broadcast. If the server isn't up after a reboot, tap the **OpenCode** shortcut below or open Termux once.

### 5) 1×1 home-screen shortcut (optional)

Scripts are ready:
- `~/.termux/widget/dynamic_shortcuts/OpenCode` — starts the server and opens the app.
- `~/.shortcuts/OpenCode` — same, as a regular shortcut.
- `~/.shortcuts/tasks/oc-start` — starts the server in the background only.

Steps:
1. Make sure Termux has **Display over other apps** (done by `adb-setup.sh`).
2. Open **Termux:Widget** → **CREATE SHORTCUTS**.
3. Long-press the **Termux:Widget** app icon → drag **OpenCode** to the home screen (1×1).
4. Tap it → the server starts and the app opens connected.

---

## Daily use

```bash
~/bin/oc-ctl status          # process + authenticated /api/info check
~/bin/oc-ctl start           # start in background
~/bin/oc-ctl stop
~/bin/oc-ctl restart
~/bin/oc-ctl logs 80
```

Or inside Alpine:

```bash
proot-distro login alpine --bind "$HOME:/host" -- bash -lc 'cd /root/code && opencode'
```

One-off prompt (also works over SSH):

```bash
proot-distro login alpine -- bash -lc 'cd /root/code && OPENCODE_PASSWORD="$(cat /host/.local/share/opencode-mobile/server-password)" opencode --server http://127.0.0.1:4096 run "explain this repo"'
```

### SSH (optional)

```bash
pkg install -y openssh
mkdir -p ~/.ssh && chmod 700 ~/.ssh
# add your public key to ~/.ssh/authorized_keys (chmod 600)
sshd    # port 8022
```

For remote access use Tailscale — do not expose 8022 or 4096 to the internet. If Tailscale is on, the app can use the device's Tailscale address instead of `127.0.0.1`, but it is not required for local use.

---

## Battery

- **No wake lock**: the phone sleeps normally with the screen off, and the server answers when you open the app (with the freezer disabled).
- **No VPN**: Tailscale is not needed for local access.
- If Android kills Termux after a long sleep: tap the OpenCode shortcut (or open Termux once) and the server returns immediately.

---

## Security

- The server binds `0.0.0.0` behind a random 48-hex Basic-Auth password.
- To keep it phone-only: change `--hostname 0.0.0.0` to `--hostname 127.0.0.1` in `~/bin/oc-app-server`.
- The password lives in `~/.local/share/opencode-mobile/server-password` (mode 600) and does not appear in `ps`.
- Never expose ports 4096 or 8022 to the internet. For remote access use Tailscale or a tunnel (Cloudflare Tunnel / OpenTunnel).
- SSH: keys only, disable password login.

---

## Troubleshooting

| Problem | Fix |
|---|---|
| `curl: (6) Could not resolve host` in Alpine | `printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n' > /etc/resolv.conf` then retry, or use `curl -4`. |
| `opencode: command not found` | Check `/usr/local/bin/opencode --version`. |
| `Error loading shared library` | `apk add libstdc++ libgcc`. |
| App can't connect | `~/bin/oc-ctl status`; verify username `opencode` and password; try `http://127.0.0.1:4096`. |
| Disconnects in background / after sleep | Run `adb-setup.sh` (disable `cached_apps_freezer`). |
| Termux:Widget error `Creating directory ... failed` | Termux and add-ons are from different sources — install all from F-Droid. |
| Termux:Widget won't run the shortcut | Grant Termux "Display over other apps": `adb shell appops set com.termux SYSTEM_ALERT_WINDOW allow`. |
| Server not running after reboot | Open Termux:Boot once, or tap the OpenCode shortcut; check battery/background permissions. |
| `Port 4096 in use` | `~/bin/oc-ctl stop` then `~/bin/oc-ctl start`. |
| `proot error: execve("/bin/sh")` | You ran the command inside Alpine; `exit` back to Termux first. |

Logs:
- `~/.local/share/opencode-mobile/server.log` (Termux)
- `/root/.local/share/opencode/log/` (inside Alpine)
- Check: `curl -u "opencode:$(cat ~/.local/share/opencode-mobile/server-password)" http://127.0.0.1:4096/api/info`

---

## Uninstall

```bash
~/bin/oc-ctl stop
rm -rf ~/bin/oc-app-server ~/bin/oc-ctl ~/.termux/boot/oc-autostart \
       ~/.termux/widget/dynamic_shortcuts/OpenCode ~/.shortcuts/OpenCode ~/.shortcuts/tasks/oc-start \
       ~/.local/share/opencode-mobile
proot-distro remove alpine
```

Remove the auto-start block from `~/.bashrc` as well. To re-enable freezing: `adb shell settings put global cached_apps_freezer default`.

---

## Files

- [`scripts/install.sh`](scripts/install.sh) — one-shot installer.
- [`scripts/adb-setup.sh`](scripts/adb-setup.sh) — ADB setup (freezer + exemptions + shortcut permission).
- [`scripts/oc-app-server`](scripts/oc-app-server) — launches the server inside Alpine.
- [`scripts/oc-ctl`](scripts/oc-ctl) — start/stop/restart/status/logs.
- [`scripts/oc-autostart`](scripts/oc-autostart) — Termux:Boot hook.

## License

MIT — see [LICENSE](LICENSE).
