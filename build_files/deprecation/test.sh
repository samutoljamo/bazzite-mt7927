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
    rm -rf "${TMP}/${phase}"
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

# terminal appends to the base image's template instead of replacing it.
printf '# Welcome to Test\n' > "${TMP}/template.md"
run_stage terminal env \
    MOTD_TEMPLATE="${TMP}/template.md" \
    DEPRECATION_DATE=2027-06-01 \
    DEPRECATION_COMMAND='sudo bootc switch example:stable'
TPL="${TMP}/terminal/usr/share/ublue-os/motd/template.md"
[[ -f "${TPL}" ]] || fail "terminal phase did not install a MOTD template"
grep -q '# Welcome to Test' "${TPL}" || fail "terminal phase replaced the base template"
grep -q 'being retired on 2027-06-01' "${TPL}" || fail "terminal notice was not appended"
[[ ! -e "${TMP}/terminal/usr/share/ublue-os/motd/tips/99-mt7927-deprecation.md" ]] \
    || fail "terminal phase also installed the rotating tip"

# If the base has no template, fall back to /etc/motd.d for TTY/SSH logins.
run_stage terminal env \
    MOTD_TEMPLATE="${TMP}/missing-template.md" \
    DEPRECATION_DATE=2027-06-01
FALLBACK="${TMP}/terminal/etc/motd.d/99-mt7927-deprecation.motd"
[[ -f "${FALLBACK}" ]] || fail "terminal phase did not install the /etc/motd.d fallback"
grep -q 'being retired on 2027-06-01' "${FALLBACK}" || fail "fallback notice is empty or malformed"

# desktop keeps the terminal notice and adds a once-per-boot notification.
run_stage desktop env \
    MOTD_TEMPLATE="${TMP}/template.md" \
    DEPRECATION_DATE=2027-06-01 \
    DEPRECATION_URL=https://example.invalid/migration \
    DEPRECATION_COMMAND='sudo bootc switch example:stable'
NOTICE="${TMP}/desktop/usr/libexec/mt7927-deprecation-notice"
AUTOSTART="${TMP}/desktop/etc/xdg/autostart/mt7927-deprecation-notice.desktop"
ENV_FILE="${TMP}/desktop/usr/share/mt7927/deprecation.env"
[[ -x "${NOTICE}" ]] || fail "desktop phase did not install an executable notice"
[[ -f "${AUTOSTART}" ]] || fail "desktop phase did not install the autostart file"
[[ -f "${ENV_FILE}" ]] || fail "desktop phase did not install the notice environment"
grep -q "MT7927_NOTICE_URGENCY=normal" "${ENV_FILE}" || fail "desktop urgency is not normal"
grep -q "MT7927_NOTICE_DIALOG=0" "${ENV_FILE}" || fail "desktop phase enabled the dialog"
grep -q 'being retired on 2027-06-01' "${TMP}/desktop/usr/share/ublue-os/motd/template.md" \
    || fail "desktop phase dropped the terminal notice"

# last-call escalates the notification and can opt into the modal dialog.
run_stage last-call env \
    MOTD_TEMPLATE="${TMP}/template.md" \
    DEPRECATION_DATE=2027-06-01 \
    DEPRECATION_URL=https://example.invalid/migration \
    DEPRECATION_COMMAND='sudo bootc switch example:stable' \
    DEPRECATION_DIALOG=1
ENV_FILE="${TMP}/last-call/usr/share/mt7927/deprecation.env"
grep -q "MT7927_NOTICE_URGENCY=critical" "${ENV_FILE}" || fail "last-call urgency is not critical"
grep -q "MT7927_NOTICE_DIALOG=1" "${ENV_FILE}" || fail "last-call dialog opt-in was ignored"
grep -q 'being retired on 2027-06-01' "${TMP}/last-call/usr/share/ublue-os/motd/template.md" \
    || fail "last-call phase dropped the terminal notice"

# The dialog stays opt-in.
run_stage last-call env \
    -u DEPRECATION_DIALOG \
    MOTD_TEMPLATE="${TMP}/template.md" \
    DEPRECATION_DATE=2027-06-01
ENV_FILE="${TMP}/last-call/usr/share/mt7927/deprecation.env"
grep -q "MT7927_NOTICE_DIALOG=0" "${ENV_FILE}" || fail "last-call enabled the dialog by default"

# Unknown phases must fail loudly rather than silently shipping no notice.
if run_stage typo >/dev/null 2>&1; then
    fail "unknown phase was accepted"
fi

echo "Deprecation staging tests passed."
