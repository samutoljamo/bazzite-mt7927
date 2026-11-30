#!/bin/bash
# Show the deprecation notice in the user's graphical session, at most once per
# boot. Installed by /etc/xdg/autostart only in the desktop and last-call phases.
set -ou pipefail

ENV_FILE=/usr/share/mt7927/deprecation.env
if [[ ! -r "${ENV_FILE}" ]]; then
    exit 0
fi
# shellcheck disable=SC1090
. "${ENV_FILE}"

# Once per boot, not once per login. The runtime directory is per-user and is
# cleared at logout/boot depending on the desktop, so fall back to /tmp with the
# uid in the name.
marker="${XDG_RUNTIME_DIR:-/tmp}/mt7927-deprecation-notified-${UID}"
if [[ -e "${marker}" ]]; then
    exit 0
fi

title="MT7927 images are being retired"
body="These MT7927 images are being retired ${MT7927_NOTICE_DATE}."
body+=$'\n'"Official Bazzite and Bluefin images now support MT7927 Wi-Fi and Bluetooth."
if [[ -n "${MT7927_NOTICE_COMMAND:-}" ]]; then
    body+=$'\n\n'"Switch with: ${MT7927_NOTICE_COMMAND}"
fi
body+=$'\n'"Migration guide: ${MT7927_NOTICE_URL}"

shown=0
if command -v notify-send >/dev/null 2>&1; then
    notify-send \
        --urgency="${MT7927_NOTICE_URGENCY:-normal}" \
        --app-name="MT7927 images" \
        --icon=dialog-warning \
        "${title}" "${body}" || true
    shown=1
elif command -v kdialog >/dev/null 2>&1; then
    kdialog --title "${title}" --sorry "${body}" || true
    shown=1
elif command -v zenity >/dev/null 2>&1; then
    zenity --warning --no-wrap --title "${title}" --text "${body}" || true
    shown=1
fi

# Optional extra nudge for the last-call phase. Still dismissible and still at
# most once per boot; this never blocks the session.
if [[ "${MT7927_NOTICE_DIALOG:-0}" == "1" ]]; then
    if command -v zenity >/dev/null 2>&1; then
        zenity --warning --no-wrap --title "${title}" --text "${body}" || true
        shown=1
    elif command -v kdialog >/dev/null 2>&1; then
        kdialog --title "${title}" --sorry "${body}" || true
        shown=1
    fi
fi

# If no notifier was available, leave the marker unset so the next login has
# another chance on a desktop that does have one.
if [[ "${shown}" -eq 1 ]]; then
    touch "${marker}"
fi
