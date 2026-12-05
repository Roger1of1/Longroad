#!/usr/bin/env bash
# One Longroad build at a time on the Mac (27 November 2026). After Claude Code restarted on the Mac at 21:41 PST on
# 26 November 2026, the old Mac session resumed its round and a new session started one in the same second. Both used the same
# DerivedData folder and log names, and one stopped on "build.db … database is locked" with a "Stopped after the compile
# step" result (bf8b8e0e). The scripts that build with that cache call this first, before they pull, generate or build
# anything: tools/mac-close-out.sh, tools/widget-sim-check.sh and tools/testflight-upload.sh.
#
# Usage: tools/mac-build-lock.sh <calling script> <its PID>
#   Free, or left by a process that has ended: takes the lock for that PID, prints one line and exits 0.
#   Already held by that PID (a round running the branch's copy of itself, with `exec`): exits 0.
#   Held by another Longroad script that is still running: names it and exits 1.
# The lock is a folder, LONGROAD_BUILD_LOCK (default /tmp/longroad-mac-build.lock; macOS empties /tmp when it starts). Nobody
# removes it at the end. It counts as held only while the PID written in it is alive and still runs one of those scripts, so a
# round that was killed, or a restart, leaves nothing to clean up.
# Written for the bash 3.2 macOS ships.
set -u

WHO=${1:?usage: tools/mac-build-lock.sh <calling script> <its PID>}
OWNER=${2:?usage: tools/mac-build-lock.sh <calling script> <its PID>}
case "${OWNER}" in
  '' | *[!0-9]*) echo "mac-build-lock: the PID is a whole number, not \"${OWNER}\"" >&2; exit 2 ;;
esac
LOCK=${LONGROAD_BUILD_LOCK:-/tmp/longroad-mac-build.lock}

holder() {
  cat "${LOCK}/pid" 2>/dev/null || true
}

# Whether PID $1 is alive and still runs one of the Longroad scripts (a PID reused after the script ended does not count).
runs_a_build() {
  local line
  [ -n "$1" ] && kill -0 "$1" 2>/dev/null || return 1
  line=$(ps -p "$1" -o command= 2>/dev/null || true)
  case "${line}" in
    *mac-close-out* | *widget-sim-check* | *testflight-upload*) return 0 ;;
  esac
  return 1
}

take() {
  mkdir "${LOCK}" 2>/dev/null || return 1
  printf '%s\n' "${OWNER}" >"${LOCK}/pid"
  printf '%s\n' "${WHO}" >"${LOCK}/who"
  date '+%Y-%m-%d %H:%M:%S %Z' >"${LOCK}/since"
}

refuse() {
  local pid=$1
  {
    echo "${WHO}：这台 Mac 上已经有一个 Longroad 编译在跑，这一个没有开始（another Longroad build is running on this Mac, so"
    echo "  this one stops before it pulls or builds anything):"
    echo "  $(cat "${LOCK}/who" 2>/dev/null || echo '?') since $(cat "${LOCK}/since" 2>/dev/null || echo '?'), PID ${pid}:" \
      "$(ps -p "${pid}" -o command= 2>/dev/null | cut -c1-160)"
    echo "  Two at once share the build cache, and one stops on \"build.db … database is locked\" (26 November 2026)."
    echo "  Wait for it to end, or stop it with \`kill ${pid}\` if it is stuck."
  } >&2
  exit 1
}

if ! take; then
  HOLDER=$(holder)
  if [ "${HOLDER}" = "${OWNER}" ]; then
    echo "== ${WHO}: already holds the build lock (${LOCK})"
    exit 0
  fi
  if [ -z "${HOLDER}" ]; then
    # Another script has just made the folder and not yet written its PID.
    sleep 1
    HOLDER=$(holder)
  fi
  ! runs_a_build "${HOLDER}" || refuse "${HOLDER}"
  # Left by a script that has ended: move it aside (one atomic step) and take it.
  STALE="${LOCK}.stale.$$"
  if mv "${LOCK}" "${STALE}" 2>/dev/null; then
    rm -rf "${STALE}"
  fi
  if ! take; then
    HOLDER=$(holder)
    [ -n "${HOLDER}" ] || HOLDER="?"
    refuse "${HOLDER}"
  fi
fi
# Two scripts that found the same stale lock at the same moment can both have taken it, the later one moving the earlier one's
# aside: a second later, only the one whose PID is in it keeps it.
sleep 1
HOLDER=$(holder)
[ "${HOLDER}" = "${OWNER}" ] || refuse "${HOLDER:-?}"
echo "== ${WHO}: holds the build lock (${LOCK}); one Longroad build at a time on this Mac"
exit 0
