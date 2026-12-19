#!/usr/bin/env bash
# Room on the Mac's own disk before a Mac script builds or tests (25 November 2026). On 24 November 2026 the Beta archive
# filled the Mac's disk to the last byte; the Mac session then could not run a single command (Claude Code writes its
# temporary files there) until Roger typed one at the Mac. The scripts that write to that disk call this first:
# tools/mac-close-out.sh, tools/testflight-upload.sh and tools/widget-sim-check.sh.
#
# Usage: tools/mac-disk-room.sh <calling script> <MB needed>
#   Enough room: prints one line and exits 0.
#   Too little: clears the caches a round may clear (docs/working-with-roger.md: Xcode's default DerivedData for Longroad,
#   the UI tests' uitest-* stores in the simulators, the Homebrew and node-gyp download caches), looks again, and exits 0 if
#   that was enough. Otherwise it names the largest folders under ~/Library/Developer, then what rebuilds itself and holds
#   none of Roger's files (the simulators' caches and the iPhone's debug symbols with their sizes, the simulators whose iOS
#   is gone) and the one command that clears them, and exits 1, before anything is built, so the disk never fills. Nothing
#   else is deleted: anything more is Roger's call. (6 December 2026: a round stopped 0.5 GB short and Roger needed that
#   command from a session; the message now carries it.)
# Written for the bash 3.2 macOS ships.
set -u

WHO=${1:?usage: tools/mac-disk-room.sh <calling script> <MB needed>}
NEED_MB=${2:?usage: tools/mac-disk-room.sh <calling script> <MB needed>}
case "${NEED_MB}" in
  '' | *[!0-9]*) echo "mac-disk-room: the room needed is a whole number of MB, not \"${NEED_MB}\"" >&2; exit 2 ;;
esac

free_mb() {
  df -Pk "${HOME}" | awk 'NR == 2 { print int($4 / 1024) }'
}

FREE=$(free_mb)
if [ "${FREE}" -ge "${NEED_MB}" ]; then
  echo "== ${WHO}: ${FREE} MB free on the Mac's own disk (needs ${NEED_MB} MB)"
  exit 0
fi

echo "== ${WHO}: ${FREE} MB free on the Mac's own disk, under the ${NEED_MB} MB it needs: clearing the regenerable caches"
rm -rf "${HOME}/Library/Developer/Xcode/DerivedData/"Longroad-*
if [ -d "${HOME}/Library/Developer/CoreSimulator/Devices" ]; then
  find "${HOME}/Library/Developer/CoreSimulator/Devices" -maxdepth 8 -type d -name 'uitest-*' \
    -path '*/data/Containers/Data/Application/*/tmp/uitest-*' -prune -exec rm -rf {} + 2>/dev/null
fi
rm -rf "${HOME}/Library/Caches/Homebrew/downloads" "${HOME}/Library/Caches/node-gyp"

FREE=$(free_mb)
if [ "${FREE}" -ge "${NEED_MB}" ]; then
  echo "   now ${FREE} MB free"
  exit 0
fi
{
  echo "${WHO}: only ${FREE} MB free on the Mac's own disk after clearing the regenerable caches; ${NEED_MB} MB are needed."
  echo "  Stopping before anything is built, so that the disk does not fill. The largest folders in ~/Library/Developer:"
  du -sh "${HOME}/Library/Developer/"* 2>/dev/null | sort -rh | head -5 | sed 's/^/    /'
  echo "  These rebuild themselves and hold none of Roger's files; clearing them is his call:"
  for pair in "CoreSimulator/Caches|the simulators' caches, rebuilt when a simulator next starts" \
              "Xcode/iOS DeviceSupport|the iPhone's debug symbols, copied again when Xcode next debugs on it"; do
    folder="${HOME}/Library/Developer/${pair%%|*}"
    if [ -d "${folder}" ]; then
      echo "    $(du -sh "${folder}" 2>/dev/null | cut -f1)  ~/Library/Developer/${pair%%|*}: ${pair#*|}"
    fi
  done
  echo "    and the simulators whose iOS is no longer installed (they cannot start): xcrun simctl delete unavailable"
  echo "  All of them in one command, then the same command as before:"
  echo "    xcrun simctl delete unavailable; rm -rf ~/Library/Developer/CoreSimulator/Caches" \
    "~/Library/Developer/Xcode/\"iOS DeviceSupport\""
} >&2
exit 1
