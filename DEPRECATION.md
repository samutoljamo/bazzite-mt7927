# Deprecation plan

These images exist to fill gaps in the official Bazzite and Bluefin images. When
the official image for a variant covers MT7927 on its own, that variant should be
retired. This document is the runbook for doing that without surprising users.

The plan is **complete** and scheduled builds are frozen. The final images,
including the `:eol` tag, remain published; nothing is deleted. The rest of this
document is kept as the record of how the retirement was run.

The default phase in [`.github/deprecation.json`](.github/deprecation.json) is
`off`, so no notice is baked into any image unless a variant is added there.

## Start condition

Do not start a variant's clock until the official replacement actually works for
that exact variant and channel. At minimum:

- the official image boots from a clean `bootc switch`;
- Wi-Fi comes up and survives a reboot;
- Bluetooth comes up and can pair with a device;
- the required firmware is present in the official image;
- for NVIDIA LTS variants, the official base is on a 7.2+ kernel or has another
  supported path (for example, `-nvidia-open` on a Turing-or-newer GPU).

A driver being merged upstream is not enough. Verify the channel the variant
tracks (`stable`, `testing`, or `gts`) and the desktop/GPU combination.

Do not retire all variants on one date just because the first one is ready.
Bazzite's NVIDIA LTS images still need the out-of-tree driver, and Bluetooth
firmware was still missing from `linux-firmware` when this plan was written.

## Timeline

Use this per variant, from the day the start condition is met (`T0`):

| Milestone | When | What ships | What users see |
|---|---|---|---|
| `T0` | Announcement | Normal daily builds | README banner, pinned issue, registry metadata, rotating MOTD tip |
| `T0 + 2 weeks` | Terminal notice | Normal daily builds | Permanent notice in the MOTD |
| `T0 + 3 months` | First nudge | Normal daily builds | Normal desktop notification, once per boot |
| `T0 + 5 months` | Last call | Last-call build | Critical desktop notification, once per boot, plus the MOTD |
| `T0 + 6 months` | End of life | Builds stop for that variant | Final image keeps the last-call notice |
| after | Frozen | No builds | Final tags stay published; nothing is deleted |

Six months is the default because bootc users do not necessarily reboot daily.
Three months is the aggressive minimum. If a variant's users are known to update
frequently, compress the schedule, but do not skip the last-call period.

The last-call build should run for **at least 30 days** before builds stop. That
gives users who update irregularly a chance to see the strong notice, and it
leaves a final image that still warns anyone who updates after EOL.

## Phases

Phases are additive. A variant at `desktop` also gets the terminal notice; a
variant at `last-call` also gets everything before it.

| Phase | In-image behavior |
|---|---|
| `off` | Nothing. This is the default. |
| `announce` | A rotating MOTD tip. It appears occasionally, not every shell. |
| `terminal` | A permanent notice in the Bazzite/Bluefin MOTD template (with `/etc/motd.d` fallback). It still honours `ujust toggle-user-motd`. |
| `desktop` | Terminal notice plus one normal desktop notification per boot. |
| `last-call` | Terminal notice plus one critical desktop notification per boot. A modal dialog can be enabled per variant with `"dialog": true`. |

Nothing in any phase blocks login, blocks `bootc switch`, or prevents rollback.

## Branch stack

The implementation is split into stacked branches so each milestone can be
reviewed and merged when its date arrives:

| Branch | Milestone | Merge when |
|---|---|---|
| `deprecation/01-announce` | Phase plumbing, docs, announce tip | `T0` |
| `deprecation/02-terminal` | Permanent MOTD notice | `T0 + 2 weeks` |
| `deprecation/03-desktop` | Normal desktop notification | `T0 + 3 months` |
| `deprecation/04-last-call` | Critical notification and `:eol` tag | `T0 + 5 months` |
| `deprecation/05-freeze` | Stop scheduled builds | `T0 + 6 months`, after the last variant's last-call period |

Merge them in order. Each branch builds on the previous one. If a milestone
slips, do not merge a later branch early: the phase names are still accepted,
but the behaviour they describe will not be in the image until its branch lands.

## Per-variant configuration

CI resolves the phase from `.github/deprecation.json` after checkout, using the
lowercase image name, for example `bazzite-mt7927` or
`bluefin-dx-nvidia-open-mt7927`.

```json
{
  "default": {
    "phase": "off",
    "date": "",
    "url": "https://github.com/samutoljamo/bazzite-mt7927/blob/main/DEPRECATION.md",
    "command": ""
  },
  "images": {
    "bazzite-mt7927": {
      "phase": "announce",
      "date": "2027-06-01",
      "url": "https://github.com/samutoljamo/bazzite-mt7927/issues/123",
      "command": "sudo bootc switch ghcr.io/ublue-os/bazzite:stable"
    }
  }
}
```

Fields:

- `phase`: `off`, `announce`, `terminal`, `desktop`, or `last-call`.
- `date`: the retirement date shown to users. Empty renders as "soon".
- `url`: the migration guide or pinned issue.
- `command`: the exact switch command for this variant. Empty falls back to
  "See the migration guide for the switch command."
- `dialog`: optional, `true` to add a modal once per boot in the last-call
  phase.

Add only variants whose official replacement has passed the start condition.
Variants left out of `images` inherit `default.phase`, which is `off`.

## Turning it on at T0

1. Verify the start condition for the variants you are retiring.
2. Add those variants to `.github/deprecation.json` with phase `announce`, the
   retirement date, the migration issue URL, and the exact switch command.
3. Merge `deprecation/01-announce`.
4. Create and pin the migration issue. Include per-variant status, the
   retirement date, the switch commands, and a note that NVIDIA LTS users may
   still need these images.
5. Update the GHCR package description manually to mention the deprecation and
   link the issue. The build labels update automatically, but GHCR's package
   description is not driven by labels.
6. Let the next scheduled build publish. Confirm the image has the rotating tip
   in `/usr/share/ublue-os/motd/tips/99-mt7927-deprecation.md` and that the
   ArtifactHub deprecation label is `true`.

At each later milestone, merge the next branch and, if needed, bump the phase
for the relevant variants. Do not bump a variant to a phase whose branch has not
been merged.

## Verification

Unit tests for the staging logic do not need an image:

```bash
just test-deprecation
```

To inspect a build locally:

```bash
DEPRECATION_PHASE=announce \
DEPRECATION_DATE=2027-06-01 \
DEPRECATION_URL=https://example.invalid/migration \
DEPRECATION_COMMAND='sudo bootc switch ghcr.io/ublue-os/bazzite:stable' \
just build bazzite-mt7927 latest

DEPRECATION_PHASE=announce just test bazzite-mt7927 latest
```

CI performs the same check after every build, using the phase it resolved for
that matrix job.

Useful manual checks inside the image:

```bash
cat /usr/share/ublue-os/motd/tips/99-mt7927-deprecation.md
grep -n 'being retired' /usr/share/ublue-os/motd/template.md
cat /usr/share/mt7927/deprecation.env
```

## End of life

- Immediately before merging `deprecation/05-freeze`, run the Bazzite and Bluefin
  build workflows once with `workflow_dispatch` using the final config. Confirm
  the last-call build published the notice and the `:eol` tag for every retired
  variant.
- Scheduled and push builds are disabled in `deprecation/05-freeze`. Do not
  merge it until the last variant has completed its last-call period.
- Leave `:stable`, the dated tags, and the final image published. Deleting tags
  breaks pinned users and rollbacks.
- The last-call build also pushed `:eol` so there is a stable name for the final
  image.
- Keep the pinned migration issue and this document in place after builds stop.
- `workflow_dispatch` remains as a deliberate escape hatch; it is not a schedule.

## Guardrails

Do not add any of these:

- `wall` or broadcast messages;
- repeated popups beyond once per boot;
- root-owned desktop notifications;
- blocking `bootc switch` or `bootc upgrade`;
- forced reboots;
- hostname, shell prompt, or login changes;
- deletion of old image tags.

The notice is part of the image, so it disappears when a user switches to an
official image. If they roll back, it comes back, which is correct.
