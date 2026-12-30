# OpenCode Server on Android (no root, no PC)

Run **OpenCode 2** as a background server on an Android phone using **Termux + Alpine (proot-distro)**, then connect the official **OpenCode Mobile** app to it — locally, without a computer, without root and without a VPN.

```text
Android phone
├── OpenCode Mobile app  ──HTTP──▶  http://127.0.0.1:4096
│                                        │
└── Termux                                ▼
    └── Alpine Linux (proot, no root)
        └── opencode serve (v2.x)  ◀── your projects in /root/code
```

Tested on: **Honor X9c (Android 16, ARM64)**, Termux, `proot-distro` 5.x, Alpine 3.25, OpenCode **2.7.0**.

---

## What you get

- Official OpenCode server running **on the phone itself** — no computer needed.
- Official **OpenCode Mobile** app connects over loopback `127.0.0.1:4096`, so it keeps working on **any Wi‑Fi, mobile data, or after reboot**, with no VPN and no changing LAN IPs.
- Starts automatically at boot (Termux:Boot) or whenever Termux opens.
- Password-protected HTTP server + reusable control scripts.
- No root, no bootloader unlock, no custom ROM.

## Requirements

- Android phone, **ARM64** (almost all modern phones), Android 10+.
- ~2 GB free storage, 4 GB+ RAM recommended.
- **Termux** installed from [F-Droid](https://f-droid.org/packages/com.termux/) or [GitHub releases](https://github.com/termux/termux-app/releases).
- **Termux:Boot** from the **same source** as Termux (F-Droid or GitHub), opened once.
- [OpenCode Mobile](https://play.google.com/store/apps/details?id=ai.opencode.mobilecode) from Google Play (official app).
- An AI provider connected in OpenCode (`/connect` in TUI, or API key; the default free model works too).

---

## Quick install

Inside **Termux**:

```bash
pkg install -y curl
curl -fsSL -o install.sh https://raw.githubusercontent.com/Ammar20102346/opencode-android-server/main/scripts/install.sh
bash install.sh
```

The installer will:

1. Install `proot-distro` and an **Alpine** container.
2. Fix DNS inside Alpine and install `bash curl git tar libstdc++ libgcc ca-certificates`.
3. Install the official OpenCode binary (with a Termux-download fallback if Alpine networking fails).
4. Create a random **server password** in `~/.local/share/opencode-mobile/server-password`.
5. Install helper scripts in `~/bin/` and the boot hook in `~/.termux/boot/oc-autostart`.
6. Start the server and print its URL, username and password.

At the end you will see something like:

```text
Server URL : http://127.0.0.1:4096
Username   : opencode
Password   : <random 48-char hex>
```

---

## Connect the OpenCode app

1. Open **OpenCode** → menu **☰** → **Manage Servers…** → **Add server** (or on the welcome screen, *Enter a Server Manually*).
2. Enter:

   | Field | Value |
   |---|---|
   | Name | `Phone` (anything) |
   | Server address | `http://127.0.0.1:4096` |
   | Username | `opencode` |
   | Password | output of `cat ~/.local/share/opencode-mobile/server-password` |

3. Tap **Connect** / **Save and connect**.
4. Remove any old computer server from the list (`⋯ → Remove`) if you want the phone to be fully independent.
5. Send a message in a project (e.g. `/root/code/test`).

After this, opening the app connects automatically: the credentials are saved and the server is on the same phone.

### Why not the pairing QR?

The official app **rejects pairing codes whose only address is loopback** (`127.0.0.1` / `localhost`) — it assumes the server is on another computer ("That server only listens on localhost…"). You can still pair with a LAN/Tailscale URL, but that address changes when DHCP/MAC changes. Manual entry with `127.0.0.1` is the stable, network-independent setup.

---

## Auto-start and battery (important)

The installer does **not** hold a wake lock. That means the phone sleeps normally when the screen is off and battery drain stays close to normal.

- `Termux:Boot` runs `~/.termux/boot/oc-autostart`, which starts `sshd` (if installed) and the OpenCode server after reboot.
- Opening Termux also runs `oc-ctl start` from `~/.bashrc` as a fallback.

To make autostart reliable on aggressive Android skins (Honor/MagicOS, Xiaomi/HyperOS, Samsung, …):

- **Open Termux:Boot once** after installing it.
- Settings → Apps → **Termux** → Battery → **Unrestricted**.
- Settings → Apps → **App launch / Auto-start** (Honor: *Settings → Battery → App launch*): disable automatic management and enable **Auto-launch**, **Secondary launch**, **Run in background** for **Termux** (and Termux:Boot if listed).
- Do not swipe Termux away from recents.

Because the server is local and only needed while you use the app, it resumes when you turn the screen on. If Android kills Termux after a long sleep, open Termux once (or run `oc-ctl start`) — the server comes back.

> **Security note:** `oc-app-server` binds to `0.0.0.0` so LAN/Tailscale/loopback all work. It is protected by the generated Basic‑Auth password. If you only ever use the app on the phone, change `--hostname 0.0.0.0` to `--hostname 127.0.0.1` in `~/bin/oc-app-server`. Never forward port 4096 directly to the internet; use Tailscale or a tunnel (Cloudflare Tunnel, OpenTunnel) if you need remote access.

---

## Daily commands

```bash
~/bin/oc-ctl status      # process + authenticated /api/info check
~/bin/oc-ctl start       # start in background (no wake lock)
~/bin/oc-ctl stop        # stop server
~/bin/oc-ctl restart
~/bin/oc-ctl logs 80     # tail server log
```

Run `opencode` CLI inside Alpine:

```bash
proot-distro login alpine --bind "$HOME:/host" -- bash -lc 'cd /root/code/test && opencode'
```

Run a one-off prompt from the server (works over SSH too):

```bash
proot-distro login alpine -- bash -lc 'cd /root/code/test && OPENCODE_PASSWORD="$(cat /host/.local/share/opencode-mobile/server-password)" opencode --server http://127.0.0.1:4096 run "explain this repo"'
```

> Note: inside the Alpine session the password file is at `/host/.local/share/opencode-mobile/server-password` if you need it there.

### Connect over SSH (optional)

Install `openssh` in Termux (`pkg install openssh`), run `sshd` and add your public key to `~/.ssh/authorized_keys`. Use Tailscale for remote access instead of exposing port 8022.

---

## Manual setup (what the installer does)

Run in **Termux**, not inside Alpine:

```bash
pkg update && pkg install -y proot-distro curl tar
proot-distro install alpine
```

Inside Alpine:

```bash
proot-distro login alpine
printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n' > /etc/resolv.conf
apk add --no-cache bash curl git tar libstdc++ libgcc ca-certificates
curl -fsSL https://opencode.ai/v2/install | bash
source ~/.profile
ln -sf "$HOME/.opencode/bin/opencode" /usr/local/bin/opencode
mkdir -p /root/code && cd /root/code
opencode --version
```

If Alpine DNS fails, download the musl binary in Termux instead:

```bash
# Termux
curl -fL -o ~/oc.tar.gz https://opencode.ai/update/api/latest/cli/opencode/opencode-linux-arm64-musl.tar.gz
mkdir -p ~/oc && tar -xzf ~/oc.tar.gz -C ~/oc
# Alpine
mkdir -p ~/.opencode/bin
cp /host/oc/opencode ~/.opencode/bin/opencode   # after logging in with --bind "$HOME:/host"
chmod +x ~/.opencode/bin/opencode
```

The helper scripts in [`scripts/`](scripts) are the exact files installed on the phone:

- [`scripts/install.sh`](scripts/install.sh) — one-shot installer.
- [`scripts/oc-app-server`](scripts/oc-app-server) — launches `opencode serve` inside Alpine with a password file.
- [`scripts/oc-ctl`](scripts/oc-ctl) — start/stop/status/logs helper.
- [`scripts/oc-autostart`](scripts/oc-autostart) — Termux:Boot hook.

---

## Troubleshooting

| Problem | Fix |
|---|---|
| `curl: (6) Could not resolve host` inside Alpine | `printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n' > /etc/resolv.conf` then retry; use `curl -4`. |
| `opencode: command not found` | Ensure `/usr/local/bin/opencode` symlink exists and target runs: `/usr/local/bin/opencode --version`. |
| `Error loading shared library` | `apk add libstdc++ libgcc`. |
| App says "Could not connect to server" | Make sure you typed **Username** `opencode` and the password (the sheet may need scrolling). Check `~/bin/oc-ctl status`. Try `http://127.0.0.1:4096`. |
| Server stopped after reboot | Open Termux once, or make sure Termux:Boot was opened once and Termux has auto-start + unrestricted battery. |
| App fails after switching Wi‑Fi | The app was saved with a LAN IP. Edit the server in the app and use `http://127.0.0.1:4096` (or re-add manually). |
| `Port 4096 in use` | `~/bin/oc-ctl stop`, then `~/bin/oc-ctl start`; inspect `~/bin/oc-ctl logs`. |
| `proot error: execve("/bin/sh")` | You ran `proot-distro login` from **inside** Alpine. Run `exit` back to Termux first. |
| Pairing QR fails with "only listens on localhost" | Expected — the official app rejects loopback pairing codes. Use manual server entry with `127.0.0.1`. |

Logs:

- Server log: `~/.local/share/opencode-mobile/server.log`
- OpenCode logs: `/root/.local/share/opencode/log/` inside Alpine.
- Admin/API check: `curl -u "opencode:$(cat ~/.local/share/opencode-mobile/server-password)" http://127.0.0.1:4096/api/info`

---

## Uninstall

In Termux:

```bash
~/bin/oc-ctl stop
rm -rf ~/bin/oc-app-server ~/bin/oc-ctl ~/.termux/boot/oc-autostart
proot-distro remove alpine
```

Also remove the auto-start block from `~/.bashrc` and delete `~/.local/share/opencode-mobile` (contains the server password and log).

---

## License

MIT — see [LICENSE](LICENSE).
