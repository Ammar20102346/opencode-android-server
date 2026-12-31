#!/usr/bin/env bash
# Run on a computer with adb + a USB-connected Android phone (USB debugging allowed).
# Stops Android from freezing Termux in the background and enables the Termux:Widget
# shortcut flow, without a VPN or a permanent wake lock.
set -euo pipefail

if ! command -v adb >/dev/null 2>&1; then
  echo "adb not found. Install Android platform-tools first." >&2
  exit 1
fi

adb get-state >/dev/null 2>&1 || {
  echo "No device found. Enable USB debugging, connect the phone and accept the prompt." >&2
  exit 1
}

echo "[*] Disabling cached-apps freezer (keeps Termux responsive in background)..."
adb shell settings put global cached_apps_freezer disabled

echo "[*] Whitelisting Termux and OpenCode from Doze / background restrictions..."
adb shell cmd deviceidle whitelist +com.termux
adb shell cmd deviceidle whitelist +ai.opencode.mobilecode
adb shell am set-standby-bucket com.termux active
adb shell am set-standby-bucket ai.opencode.mobilecode active
adb shell cmd appops set com.termux RUN_ANY_IN_BACKGROUND allow
adb shell cmd appops set ai.opencode.mobilecode RUN_ANY_IN_BACKGROUND allow

echo "[*] Granting 'Display over other apps' to Termux (needed by Termux:Widget)..."
adb shell appops set com.termux SYSTEM_ALERT_WINDOW allow

echo "[+] Done. Current values:"
adb shell settings get global cached_apps_freezer
adb shell cmd deviceidle whitelist | grep -E 'com\.termux|ai\.opencode' || true
