#!/bin/bash
# Stage pick-up-and-notice files into the image for the current deprecation phase.
#
# Phases are additive and deliberately conservative:
#   off       no notice at all
#   announce  rotating MOTD tip (the base image already has an opt-out)
#
# Later branches extend this script with terminal, desktop, and last-call
# phases. Keeping the phase in one place means the build workflows only have to
# pass a string, and a variant can be at a different phase from its neighbours.
set -ouex pipefail

PHASE="${DEPRECATION_PHASE:-off}"
if [[ "${PHASE}" == "off" ]]; then
    echo "Deprecation notices: off"
    exit 0
fi

: "${OUTPUT_DIR:?OUTPUT_DIR must be set}"
: "${CTX:?CTX must be set}"

DATE="${DEPRECATION_DATE:-}"
URL="${DEPRECATION_URL:-https://github.com/samutoljamo/bazzite-mt7927/blob/main/DEPRECATION.md}"
COMMAND="${DEPRECATION_COMMAND:-}"
DIALOG="${DEPRECATION_DIALOG:-0}"

if [[ -n "${DATE}" ]]; then
    DATE_TEXT="on ${DATE}"
else
    DATE_TEXT="soon"
fi

if [[ -n "${COMMAND}" ]]; then
    COMMAND_TEXT="Switch with \`${COMMAND}\`"
else
    COMMAND_TEXT="See the migration guide for the switch command."
fi

# Escape the characters that have meaning on the right-hand side of sed s|||.
sed_escape() {
    printf '%s' "$1" | sed 's/[\\&|]/\\&/g'
}

render_notice() {
    sed \
        -e "s|@DATE_TEXT@|$(sed_escape "${DATE_TEXT}")|g" \
        -e "s|@COMMAND_TEXT@|$(sed_escape "${COMMAND_TEXT}")|g" \
        -e "s|@URL@|$(sed_escape "${URL}")|g" \
        "${CTX}/deprecation/notice.md"
}

install_tip() {
    local dest="${OUTPUT_DIR}/usr/share/ublue-os/motd/tips/99-mt7927-deprecation.md"
    mkdir -p "$(dirname "${dest}")"
    render_notice > "${dest}"
    chmod 0644 "${dest}"
    echo "Deprecation: installed MOTD tip"
}

# Append to the base image's template at build time instead of shipping our own
# copy. That keeps the rest of the banner in sync with whatever Bazzite/Bluefin
# ship, while the notice is guaranteed to appear on every shell that shows the
# MOTD (and still disappears when the user toggles it off).
install_motd_template() {
    local src="${MOTD_TEMPLATE:-/usr/share/ublue-os/motd/template.md}"
    local dest="${OUTPUT_DIR}/usr/share/ublue-os/motd/template.md"

    if [[ -f "${src}" ]]; then
        mkdir -p "$(dirname "${dest}")"
        cp "${src}" "${dest}"
        printf '\n' >> "${dest}"
        render_notice >> "${dest}"
        echo "Deprecation: appended notice to ${src}"
        return
    fi

    # Some bases may not have the ublue MOTD template yet. pam_motd still gives
    # TTY and SSH logins a notice through /etc/motd.d.
    local fallback="${OUTPUT_DIR}/etc/motd.d/99-mt7927-deprecation.motd"
    mkdir -p "$(dirname "${fallback}")"
    render_notice > "${fallback}"
    chmod 0644 "${fallback}"
    echo "Deprecation: ${src} missing; installed /etc/motd.d fallback"
}

install_desktop_notice() {
    local urgency="$1"
    local dialog="${2:-0}"
    local env_file="${OUTPUT_DIR}/usr/share/mt7927/deprecation.env"

    mkdir -p "$(dirname "${env_file}")"
    {
        printf 'MT7927_NOTICE_DATE=%q\n' "${DATE_TEXT}"
        printf 'MT7927_NOTICE_URL=%q\n' "${URL}"
        printf 'MT7927_NOTICE_COMMAND=%q\n' "${COMMAND}"
        printf 'MT7927_NOTICE_URGENCY=%q\n' "${urgency}"
        printf 'MT7927_NOTICE_DIALOG=%q\n' "${dialog}"
    } > "${env_file}"
    chmod 0644 "${env_file}"

    install -Dm755 \
        "${CTX}/deprecation/mt7927-notice.sh" \
        "${OUTPUT_DIR}/usr/libexec/mt7927-deprecation-notice"
    install -Dm644 \
        "${CTX}/deprecation/mt7927-notice.desktop" \
        "${OUTPUT_DIR}/etc/xdg/autostart/mt7927-deprecation-notice.desktop"

    echo "Deprecation: installed graphical notice (urgency=${urgency})"
}

case "${PHASE}" in
    announce)
        install_tip
        ;;
    terminal)
        install_motd_template
        ;;
    desktop)
        install_motd_template
        install_desktop_notice normal 0
        ;;
    last-call)
        install_motd_template
        install_desktop_notice critical "${DIALOG}"
        ;;
    *)
        echo "Unsupported DEPRECATION_PHASE: ${PHASE}" >&2
        exit 1
        ;;
esac
