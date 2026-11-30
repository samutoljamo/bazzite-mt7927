#!/bin/bash
# Unit tests for deprecation staging that do not need a built image.
set -ouex pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STAGE="${ROOT}/build_files/deprecation/stage.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

run_stage() {
    local phase="$1"
    shift
    DEPRECATION_PHASE="${phase}" \
        CTX="${ROOT}/build_files" \
        OUTPUT_DIR="${TMP}/${phase}" \
        "$@" \
        "${STAGE}"
}

# off leaves no files behind.
run_stage off
[[ -z "$(find "${TMP}/off" -type f 2>/dev/null)" ]] \
    || fail "off phase staged files"

# announce installs the rotating tip and renders every placeholder.
run_stage announce \
    env \
    DEPRECATION_DATE=2027-06-01 \
    DEPRECATION_URL=https://example.invalid/migration \
    DEPRECATION_COMMAND='sudo bootc switch ghcr.io/ublue-os/bazzite:stable'

TIP="${TMP}/announce/usr/share/ublue-os/motd/tips/99-mt7927-deprecation.md"
[[ -f "${TIP}" ]] || fail "announce phase did not install the MOTD tip"
grep -q 'retired on 2027-06-01' "${TIP}" || fail "date was not rendered"
grep -q 'ghcr.io/ublue-os/bazzite:stable' "${TIP}" || fail "command was not rendered"
grep -q 'https://example.invalid/migration' "${TIP}" || fail "URL was not rendered"

# Empty optional values still produce readable text.
run_stage announce env -u DEPRECATION_DATE -u DEPRECATION_URL -u DEPRECATION_COMMAND
TIP="${TMP}/announce/usr/share/ublue-os/motd/tips/99-mt7927-deprecation.md"
grep -q 'retired soon' "${TIP}" || fail "empty date did not fall back to 'soon'"
grep -q 'See the migration guide' "${TIP}" || fail "empty command did not fall back"

# Unknown phases must fail loudly rather than silently shipping no notice.
if run_stage typo >/dev/null 2>&1; then
    fail "unknown phase was accepted"
fi

echo "Deprecation staging tests passed."
