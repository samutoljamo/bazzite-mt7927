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

case "${PHASE}" in
    announce)
        install_tip
        ;;
    *)
        echo "Unsupported DEPRECATION_PHASE: ${PHASE}" >&2
        exit 1
        ;;
esac
