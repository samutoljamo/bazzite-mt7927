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
    *)
        fail "verify.sh does not understand phase=${PHASE}"
        ;;
esac

if [[ "${FAIL}" -ne 0 ]]; then
    exit 1
fi
