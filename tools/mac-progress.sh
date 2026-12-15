#!/usr/bin/env bash
# A sign of life while a long step of a Longroad build writes only to its log (15 December 2026). In a full round the UI tests
# run for about 90 minutes and the widest iPhone's pass for 10 more, with xcodebuild's output in the log file, so the terminal
# said nothing for an hour and a half. Roger, at that terminal, two and a half hours into a round that was fine: "为什么终端还没
# 跑好，是卡了吗" (why is it not done, is it stuck).
#
# The round starts this beside such a step and stops it when the step ends:
#   bash tools/mac-progress.sh <log file> <the caller's PID> [<seconds between lines>] &
# After every interval (default 300 seconds) it prints one line: the minutes so far and how many tests the log has seen end
# (xcodebuild's "Test Case '…' passed (…)", "failed" and "skipped" lines, and the "Test case '…' passed on '…' (…)" it writes
# when the tests run in parallel). The count tells a run that moves from one that hangs: the same count on line after line is
# one long test, or a stuck one.
#
# It ends when the caller tells it to (SIGTERM, once the step is done), taking its own sleep with it, and by itself at the next
# interval once the caller's PID is gone, so a round that died or was interrupted cannot leave a line that goes on saying
# "still running". (Started with `&` by a script, it does not see Ctrl-C: bash has such a job ignore SIGINT.) Wrong arguments
# exit 2; everything else exits 0, and the caller does not look at it anyway.
# Written for the bash 3.2 macOS ships.
set -u

USAGE="usage: tools/mac-progress.sh <log file> <the caller's PID> [<seconds between lines>]"
LOG=${1:?${USAGE}}
OWNER=${2:?${USAGE}}
EVERY=${3:-300}
case "${OWNER}" in
  '' | *[!0-9]*) echo "mac-progress: the PID is a whole number, not \"${OWNER}\"" >&2; exit 2 ;;
esac
case "${EVERY}" in
  '' | *[!0-9]* | 0) echo "mac-progress: the seconds between lines are a whole number above 0, not \"${EVERY}\"" >&2; exit 2 ;;
esac

# The sleep runs in the background and is waited for, so a signal is handled at once and the sleep does not outlive this script
# (a sleep left behind would hold the caller's output open for up to an interval when that output is a pipe).
SLEEPER=""
stop() {
  [ -z "${SLEEPER}" ] || kill "${SLEEPER}" 2>/dev/null
  exit 0
}
trap stop TERM INT HUP

STARTED=$(date +%s)
while :; do
  sleep "${EVERY}" >/dev/null 2>&1 &
  SLEEPER=$!
  wait "${SLEEPER}" 2>/dev/null
  SLEEPER=""
  kill -0 "${OWNER}" 2>/dev/null || exit 0
  ENDED=$(grep -ciE "Test case .* (passed|failed|skipped) " "${LOG}" 2>/dev/null)
  echo "   … 还在跑（still running）：已过 $(( ($(date +%s) - STARTED) / 60 )) 分钟，${ENDED:-0} 个测试已结束"
done
