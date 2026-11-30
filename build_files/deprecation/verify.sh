#!/bin/bash
# Verify the deprecation files baked into a built image.
set -ouex pipefail

IMAGE="${1:?usage: verify.sh IMAGE PHASE}"
PHASE="${2:-off}"
FAIL=0

has_file() {
    podman run --rm "${IMAGE}" test -e "$1"
}

fail() {
    echo "FAIL: $*"
    FAIL=1
}

pass() {
    echo "PASS: $*"
}

tip=/usr/share/ublue-os/motd/tips/99-mt7927-deprecation.md

case "${PHASE}" in
    off)
        if has_file "${tip}"; then
            fail "deprecation tip present with phase=off"
        else
            pass "no deprecation notice with phase=off"
        fi
        ;;
    announce)
        if has_file "${tip}"; then
            if podman run --rm "${IMAGE}" grep -q 'being retired' "${tip}"; then
                pass "announcement tip is present and readable"
            else
                fail "announcement tip is present but empty or malformed"
            fi
        else
            fail "announcement tip is missing"
        fi
        ;;
    terminal)
        if podman run --rm "${IMAGE}" grep -q 'being retired' /usr/share/ublue-os/motd/template.md 2>/dev/null; then
            pass "terminal notice is present in the MOTD template"
        elif podman run --rm "${IMAGE}" grep -q 'being retired' /etc/motd.d/99-mt7927-deprecation.motd 2>/dev/null; then
            pass "terminal notice is present in /etc/motd.d"
        else
            fail "terminal notice is missing from both MOTD locations"
        fi
        if has_file "${tip}"; then
            fail "terminal phase unexpectedly installed the rotating tip"
        else
            pass "terminal phase did not install the rotating tip"
        fi
        ;;
    desktop)
        if podman run --rm "${IMAGE}" grep -q 'being retired' /usr/share/ublue-os/motd/template.md 2>/dev/null; then
            pass "desktop phase includes the terminal notice"
        elif podman run --rm "${IMAGE}" grep -q 'being retired' /etc/motd.d/99-mt7927-deprecation.motd 2>/dev/null; then
            pass "desktop phase includes the terminal notice"
        else
            fail "desktop phase is missing the terminal notice"
        fi
        if has_file /usr/libexec/mt7927-deprecation-notice \
            && has_file /etc/xdg/autostart/mt7927-deprecation-notice.desktop; then
            pass "desktop notice is installed"
        else
            fail "desktop notice or autostart entry is missing"
        fi
        if podman run --rm "${IMAGE}" grep -q 'MT7927_NOTICE_URGENCY=normal' /usr/share/mt7927/deprecation.env; then
            pass "desktop notice uses normal urgency"
        else
            fail "desktop notice urgency is not normal"
        fi
        ;;
    last-call)
        if podman run --rm "${IMAGE}" grep -q 'being retired' /usr/share/ublue-os/motd/template.md 2>/dev/null; then
            pass "last-call phase includes the terminal notice"
        elif podman run --rm "${IMAGE}" grep -q 'being retired' /etc/motd.d/99-mt7927-deprecation.motd 2>/dev/null; then
            pass "last-call phase includes the terminal notice"
        else
            fail "last-call phase is missing the terminal notice"
        fi
        if has_file /usr/libexec/mt7927-deprecation-notice \
            && has_file /etc/xdg/autostart/mt7927-deprecation-notice.desktop; then
            pass "last-call notice is installed"
        else
            fail "last-call notice or autostart entry is missing"
        fi
        if podman run --rm "${IMAGE}" grep -q 'MT7927_NOTICE_URGENCY=critical' /usr/share/mt7927/deprecation.env; then
            pass "last-call notice uses critical urgency"
        else
            fail "last-call notice urgency is not critical"
        fi
        ;;
    *)
        fail "verify.sh does not understand phase=${PHASE}"
        ;;
esac

if [[ "${FAIL}" -ne 0 ]]; then
    exit 1
fi
