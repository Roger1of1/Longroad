#!/usr/bin/env bash
# Keep the Mac fully awake while a Longroad build runs (30 November 2026). The round on e5b3b3e7 was started at 03:19 PST, by a
# message to the Mac session, while the Mac mini was asleep: the message reached it in a dark wake (the display off, the Mac
# half awake for a maintenance window), and the round ran there. `caffeinate -i` in front of the command does not hold a dark
# wake, and the power log read "Entering Sleep state due to 'Dark Wake Thermal Emergency'" again and again (a dark wake keeps
# the fans quiet, so a build's heat sends the Mac back to sleep). `swift test` crawled from one short wake to the next, and the
# Mac session's two-hour limit on background commands stopped the round mid-test.
#
# So the scripts that build call this first, after the macOS check: tools/mac-close-out.sh, tools/widget-sim-check.sh and
# tools/testflight-upload.sh.
#   1. `caffeinate -u -t 5` declares a user at the Mac: a dark wake becomes a full wake (the display comes on for a few seconds,
#      then follows its own sleep setting), with the fans and the full clock speed of a Mac in use;
#   2. `caffeinate -ims -w <PID>` holds off idle, disk and system sleep until the calling script ends. The display may sleep;
#      the Mac stays awake.
#
# Usage: tools/mac-stay-awake.sh <calling script> <its PID>
#   Prints one line and exits 0; staying awake is a help, not a condition, so a Mac without caffeinate (or a test) goes on.
#   A PID that is not a whole number exits 2.
# Written for the bash 3.2 macOS ships.
set -u

WHO=${1:?usage: tools/mac-stay-awake.sh <calling script> <its PID>}
OWNER=${2:?usage: tools/mac-stay-awake.sh <calling script> <its PID>}
case "${OWNER}" in
  '' | *[!0-9]*) echo "mac-stay-awake: the PID is a whole number, not \"${OWNER}\"" >&2; exit 2 ;;
esac

if ! command -v caffeinate >/dev/null 2>&1; then
  echo "== ${WHO}: no caffeinate here, so nothing holds the Mac awake (tools/mac-stay-awake.sh)"
  exit 0
fi

caffeinate -u -t 5 >/dev/null 2>&1 &
nohup caffeinate -ims -w "${OWNER}" >/dev/null 2>&1 &
echo "== ${WHO}: the Mac is woken fully and kept awake until it ends (caffeinate -u, then -ims -w ${OWNER})"
exit 0
