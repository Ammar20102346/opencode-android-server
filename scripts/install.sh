#!/data/data/com.termux/files/usr/bin/bash
# One-shot installer: OpenCode server on Android via Termux + Alpine (proot), no root.
# Tested on: Honor X9c (Android 16, ARM64), OpenCode 2.7.0.
set -euo pipefail

BASE="$HOME/.local/share/opencode-mobile"
BIN_DIR="$HOME/bin"

say() { printf '\033[1;36m[*]\033[0m %s\n' "$*"; }
ok()  { printf '\033[1;32m[+]\033[0m %s\n' "$*"; }
die() { printf '\033[1;31m[!]\033[0m %s\n' "$*" >&2; exit 1; }

# --- sanity checks -----------------------------------------------------------
command -v pkg >/dev/null 2>&1 || die "Run this inside Termux on Android."
case "$(uname -m)" in
  aarch64|arm64) ARCH="arm64" ;;
  *) die "Unsupported architecture: $(uname -m). This guide targets ARM64 phones." ;;
esac

# --- 1. Termux packages ------------------------------------------------------
say "Installing Termux packages (proot-distro, curl, tar)..."
pkg update -y >/dev/null 2>&1 || true
pkg install -y proot-distro curl tar >/dev/null

# --- 2. Alpine ---------------------------------------------------------------
if ! proot-distro login alpine -- true >/dev/null 2>&1; then
  say "Installing Alpine Linux (proot-distro)..."
  proot-distro install alpine
fi

say "Configuring DNS and installing Alpine packages..."
proot-distro login alpine -- sh -c '
  printf "nameserver 1.1.1.1\nnameserver 8.8.8.8\n" > /etc/resolv.conf
  apk add --no-cache bash curl git tar libstdc++ libgcc ca-certificates
'

# --- 3. OpenCode inside Alpine ----------------------------------------------
say "Installing OpenCode inside Alpine..."
if ! proot-distro login alpine -- bash -lc '
  set -e
  export PATH="$HOME/.opencode/bin:$PATH"
  curl -fsSL https://opencode.ai/v2/install | bash
  source ~/.profile 2>/dev/null || true
  mkdir -p /root/code
  ln -sf "$HOME/.opencode/bin/opencode" /usr/local/bin/opencode
  opencode --version
'; then
  say "Alpine download failed; falling back to a Termux-side download..."
  mkdir -p "$HOME/.cache/oc-install"
  curl -fL --retry 3 -o "$HOME/.cache/oc-install/oc.tar.gz" \
    "https://opencode.ai/update/api/latest/cli/opencode/opencode-linux-${ARCH}-musl.tar.gz"
  tar -xzf "$HOME/.cache/oc-install/oc.tar.gz" -C "$HOME/.cache/oc-install"
  [ -f "$HOME/.cache/oc-install/opencode" ] || die "opencode binary not found in archive"
  proot-distro login alpine --bind "$HOME:/host" -- sh -c '
    mkdir -p /root/.opencode/bin /root/code
    cp /host/.cache/oc-install/opencode /root/.opencode/bin/opencode
    chmod +x /root/.opencode/bin/opencode
    ln -sf /root/.opencode/bin/opencode /usr/local/bin/opencode
    /usr/local/bin/opencode --version
  '
fi

# --- 4. Server password ------------------------------------------------------
say "Preparing server password and directories..."
umask 077
mkdir -p "$BASE" "$BIN_DIR" "$HOME/.termux/boot"
[ -s "$BASE/server-password" ] || \
  head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n' > "$BASE/server-password"
chmod 600 "$BASE/server-password"

# --- 5. Helper scripts -------------------------------------------------------
say "Installing helper scripts..."
cat > "$BIN_DIR/oc-app-server" <<'SCRIPT'
#!/data/data/com.termux/files/usr/bin/bash
# Runs the OpenCode server inside Alpine (proot) for OpenCode Mobile on this phone.
set -eu
BASE="$HOME/.local/share/opencode-mobile"
PW_FILE="$BASE/server-password"
[ -s "$PW_FILE" ] || { echo "missing $PW_FILE" >&2; exit 1; }
mkdir -p "$BASE"
exec proot-distro login alpine \
  --bind "$HOME:/host" \
  --bind "$BASE:/oc-mobile" \
  -- env -i \
  HOME=/root TERM=xterm-256color \
  PATH=/root/.opencode/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  bash -lc 'cd /root/code && OPENCODE_PASSWORD="$(cat /oc-mobile/server-password)" exec /usr/local/bin/opencode serve --hostname 0.0.0.0 --port 4096'
SCRIPT

cat > "$BIN_DIR/oc-ctl" <<'SCRIPT'
#!/data/data/com.termux/files/usr/bin/bash
# Start/stop/status helper for the OpenCode phone server.
# No wake lock is acquired on purpose so the phone can sleep normally.
set -u
BASE="$HOME/.local/share/opencode-mobile"
LOG="$BASE/server.log"
PW_FILE="$BASE/server-password"
LAUNCHER="$HOME/bin/oc-app-server"
PORT=4096
PAT='opencode serve --hostname 0.0.0.0 --port 4096'

running() { pgrep -f "$PAT" >/dev/null 2>&1; }

case "${1:-status}" in
  start)
    if running; then echo "already running"; exit 0; fi
    mkdir -p "$BASE"; touch "$LOG"
    if command -v setsid >/dev/null 2>&1; then
      setsid nohup "$LAUNCHER" </dev/null >>"$LOG" 2>&1 &
    else
      nohup "$LAUNCHER" </dev/null >>"$LOG" 2>&1 &
    fi
    echo "starting..."
    for i in $(seq 1 30); do
      sleep 1
      if curl -sS --max-time 2 -o /dev/null --user "opencode:$(cat "$PW_FILE")" "http://127.0.0.1:$PORT/api/info" 2>/dev/null; then echo "ready: http://127.0.0.1:$PORT"; exit 0; fi
    done
    echo "failed to become ready; see: oc-ctl logs" >&2; exit 1
    ;;
  stop)
    pkill -f 'opencode serve --hostname 127.0.0.1 --port 4096' 2>/dev/null || true
    pkill -f "$PAT" 2>/dev/null || true
    command -v termux-wake-unlock >/dev/null 2>&1 && termux-wake-unlock || true
    echo "stopped"
    ;;
  status)
    if running; then echo "process: running"; else echo "process: stopped"; fi
    if [ -s "$PW_FILE" ]; then
      curl -sS --max-time 3 --user "opencode:$(cat "$PW_FILE")" "http://127.0.0.1:$PORT/api/info" || true; echo
    fi
    ;;
  logs) tail -n "${2:-40}" "$LOG" ;;
  restart) "$0" stop; sleep 2; "$0" start ;;
  *) echo "usage: oc-ctl start|stop|restart|status|logs [N]" ;;
esac
SCRIPT

cat > "$HOME/.termux/boot/oc-autostart" <<'SCRIPT'
#!/data/data/com.termux/files/usr/bin/sh
# Runs at boot when Termux:Boot is installed and opened once.
command -v sshd >/dev/null 2>&1 && sshd 2>/dev/null
"$HOME/bin/oc-ctl" start >/dev/null 2>&1
SCRIPT

chmod 700 "$BIN_DIR/oc-app-server" "$BIN_DIR/oc-ctl" "$HOME/.termux/boot/oc-autostart"

# --- 5b. Termux:Widget launcher shortcuts ------------------------------------
say "Installing Termux:Widget shortcuts..."
mkdir -p "$HOME/.shortcuts/tasks" "$HOME/.shortcuts/icons" "$HOME/.termux/widget/dynamic_shortcuts"

cat > "$HOME/.shortcuts/OpenCode" <<'SCRIPT'
#!/data/data/com.termux/files/usr/bin/bash
# Start the OpenCode server, then open the OpenCode app.
"$HOME/bin/oc-ctl" start >/dev/null 2>&1
am start -n ai.opencode.mobilecode/ai.opencode.app.MainActivity >/dev/null 2>&1 || true
exit 0
SCRIPT
cp "$HOME/.shortcuts/OpenCode" "$HOME/.termux/widget/dynamic_shortcuts/OpenCode"

cat > "$HOME/.shortcuts/tasks/oc-start" <<'SCRIPT'
#!/data/data/com.termux/files/usr/bin/bash
# Start the OpenCode server in the background only.
"$HOME/bin/oc-ctl" start >/dev/null 2>&1
SCRIPT

chmod 700 "$HOME/.shortcuts/OpenCode" "$HOME/.termux/widget/dynamic_shortcuts/OpenCode" "$HOME/.shortcuts/tasks/oc-start"

# Start server when Termux opens (fallback if Termux:Boot is blocked).
if ! grep -q 'oc-ctl.*start' "$HOME/.bashrc" 2>/dev/null; then
  cat >> "$HOME/.bashrc" <<'RC'

# Auto-start OpenCode phone server when Termux opens (if not already running)
if [ -x "$HOME/bin/oc-ctl" ]; then
  "$HOME/bin/oc-ctl" start >/dev/null 2>&1 || true
fi
RC
fi

# --- 6. Start ----------------------------------------------------------------
say "Starting OpenCode server..."
"$BIN_DIR/oc-ctl" start

echo
ok "Done!"
echo "  Server URL : http://127.0.0.1:4096"
echo "  Username   : opencode"
echo "  Password   : $(cat "$BASE/server-password")"
echo
echo "Connect the OpenCode Mobile app: Servers -> Add server ->"
echo "  address http://127.0.0.1:4096, username opencode, password above."
echo
echo "On the computer (USB debugging enabled), run scripts/adb-setup.sh once to stop"
echo "Android from freezing Termux in the background (no VPN / no wake-lock needed):"
echo "  bash scripts/adb-setup.sh"
echo
echo "Auto-start: install Termux:Boot (same source as Termux), open it once, and allow"
echo "Termux auto-launch + unrestricted battery."
echo "1x1 shortcut: open Termux:Widget -> CREATE SHORTCUTS, then long-press the"
echo "Termux:Widget icon and drag 'OpenCode' to the home screen."
