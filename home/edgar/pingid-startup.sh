#!/usr/bin/env bash
set -euo pipefail

unlock_code_file="${PINGID_UNLOCK_CODE_FILE:?}"
ydotool_socket="${XDG_RUNTIME_DIR:?}/ydotool.socket"
export YDOTOOL_SOCKET="$ydotool_socket"

"${PINGID_WINE:?}" "${PINGID_EXECUTABLE:?}" >/dev/null 2>&1 &

window_id=""
unlock_code=""
workspace_changed=0

find_pingid_window() {
  niri msg --json windows 2>/dev/null |
    jq -r '[.[] | select(.title == "PingID")][0].id // empty' 2>/dev/null || true
}

cleanup() {
  unset unlock_code || true
  if [[ "$workspace_changed" == 1 ]]; then
    niri msg action focus-workspace-previous >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

for _ in {1..240}; do
  if [[ -r "$unlock_code_file" ]]; then
    unlock_code="$(<"$unlock_code_file")"
  fi
  window_id="$(find_pingid_window)"
  if [[ -n "$window_id" && -n "$unlock_code" && -S "$ydotool_socket" ]]; then
    break
  fi
  sleep 0.25
done

if [[ -z "$window_id" ]]; then
  printf '%s\n' "PingID window was not found after waiting 60 seconds." >&2
  exit 1
fi

if [[ -z "$unlock_code" ]]; then
  printf '%s\n' "SOPS secret pingid-unlock-code was unavailable after waiting 60 seconds." >&2
  exit 1
fi

if [[ ! "$unlock_code" =~ ^[0-9]{6}$ ]]; then
  printf '%s\n' "SOPS key pingid-unlock-code must be a quoted six-digit string." >&2
  exit 1
fi

if [[ ! -S "$ydotool_socket" ]]; then
  printf '%s\n' "ydotoold socket was not ready after waiting 60 seconds." >&2
  exit 1
fi

niri msg action focus-workspace pingid
workspace_changed=1
niri msg action move-window-to-workspace --window-id "$window_id" --focus false pingid
niri msg action focus-window --id "$window_id"
sleep 0.2

press_key() {
  ydotool key -d 0 "$1:1" "$1:0"
  sleep 0.05
}

# Follow PingID's login tab order, then enter digits with AZERTY-safe keypad codes.
press_key 15
press_key 15
press_key 28
sleep 0.2

# Use evdev keypad codes so French AZERTY does not turn digits into symbols.
for ((i = 0; i < ${#unlock_code}; i++)); do
  case "${unlock_code:i:1}" in
    0) keycode=82 ;;
    1) keycode=79 ;;
    2) keycode=80 ;;
    3) keycode=81 ;;
    4) keycode=75 ;;
    5) keycode=76 ;;
    6) keycode=77 ;;
    7) keycode=71 ;;
    8) keycode=72 ;;
    9) keycode=73 ;;
  esac
  press_key "$keycode"
done
sleep 0.2

# Move focus to PingID's Next button and activate it.
press_key 15
press_key 28
sleep 0.5

unset unlock_code
niri msg action focus-workspace-previous
workspace_changed=0
