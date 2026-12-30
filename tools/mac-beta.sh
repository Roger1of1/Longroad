#!/usr/bin/env bash
# One line on Roger's Mac from the checks to the upload window, and on to the full round (28 December 2026).
#
# A branch that has never been on a Mac stops the first rounds: a compile error, a test that has only run on Linux. Each stop
# used to cost Roger a paste (the round, the round again, the widget's check, the archive). This script takes the steps in
# order, and where one is not green it keeps the terminal, waits for the fix the cloud session pushes to the branch, pulls it
# and goes on. So the line is pasted once:
#
#   cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && tools/mac-beta.sh
#
# What it runs, each through its own script, which leaves its outcome on the branch as before:
#   1. tools/mac-close-out.sh --with-app --skip-replay: the package's tests, the app and widget in Debug, Release, Internal and
#      Beta, the release harness;
#   2. tools/widget-sim-check.sh: the drawn widget in a simulator, as soon as the builds have passed: also while a fix for red
#      tests is on its way, and before those tests run again;
#   3. tools/testflight-upload.sh --archive-only: the Beta's archive, and the Organizer open at it. The upload is Roger's click
#      (Distribute App, TestFlight Internal Only); this script never uploads;
#   4. once Roger presses Return to say it is uploaded: the full round (--skip-replay --ui-tests --slow), waiting for fixes in
#      the same way. UI tests that were red run again alone first (about 20 minutes, LONGROAD_UI_ONLY); once they pass, all of
#      them run again, since only the whole suite counts;
#   5. the two long runs that need this Mac once (--long-runs, about 25 minutes): their result is reported and holds nothing;
#   6. the widget's check once more, where the app has changed since it passed: what the next package and a merge will ask.
# Nothing is archived before 1 and 2 are green for what the head builds. A warning in a build does not hold the Beta (it does
# hold the full round); a red test, a build that fails, a harness finding or a failed widget check does.
#
# Its memory is the branch: the rounds' result commits and the steps' reports (tools/mac-report.sh), read when it starts. So the
# same line pasted again goes on where it stopped, and a step is run again only when something it builds has changed since
# (papers, `docs/` and other tools do not count). After a fix to the app alone, the package's tests that were green are not run
# again, and the other way round. A step that failed waits until something that can change its outcome is pushed; for another
# run without a change, a commit whose message has the line `Mac: run again`, or Return in the terminal.
#
# A package that is made goes to its upload whatever has come to the branch since, and after the upload the full round is next:
# later fixes are for the next package. That one is asked for by a commit whose message has the line `Mac: new package`; the
# line pasted again then begins with the checks (29 December 2026: fixes for the full round wait on the branch while the archive
# waits for Roger, and the same line would have spent an hour on another one before it opened this one). A window that is still
# open takes the ask up by itself, once the step it is in has ended (the same evening: the widget stood still on Roger's phone
# while the full round ran, and the next package was not to wait for another paste).
#
# A package that Roger waits for, and that only a phone can judge, need not wait for step 1 (30 December 2026: "先出新包"): where
# the message that asks for it also has the line `Mac: tests later`, the widget's check comes first, the archive right after
# it (half an hour in all, not an hour and a half), and the tests, the four builds and the harness come with the full round
# after the upload, which builds and tests everything anyway. The check builds the Internal app itself, and the archive's own
# script the Beta, with the harness on it. For the phone of the person who asked; nothing goes to other people that way.
#
# Usage: tools/mac-beta.sh [--full]
#   --full   only step 4, the full round (the Beta is uploaded, or none is wanted)
# Environment: LONGROAD_BETA_POLL (seconds between two looks at the branch, default 30), LONGROAD_BETA_MAX_POLLS (looks before
#   it gives up waiting, default 1440: twelve hours), and what the three scripts read.
# Exit status: 0 everything it set out to do is done (or the archive is made and there is no terminal to press Return in);
#   1 another copy is running, or this is not a Mac; 2 a usage error, or not on a work branch; 4 it waited too long; 129, 130 and
#   143 the terminal was closed, ^C, terminated.
# The whole script is wrapped in { ... }: bash reads it to the end before running it, so a pull that changes this file cannot
# make it run half old and half new lines; when a pull did change it, it goes on as the new copy (`exec`). Written for the
# bash 3.2 macOS ships: variables are written ${VAR}, no associative arrays. Tested on Linux with stand-ins (tools/mac-beta/tests).
{
set -u

FULL_ONLY=0
for argument in "$@"; do
  case "${argument}" in
    --full) FULL_ONLY=1 ;;
    *) echo "usage: tools/mac-beta.sh [--full]" >&2; exit 2 ;;
  esac
done
if [ "$(uname -s)" != Darwin ]; then
  echo "mac-beta: run this on the Mac (this is $(uname -s))" >&2
  exit 1
fi
cd "$(git rev-parse --show-toplevel)" || exit 1
BRANCH=$(git symbolic-ref --quiet --short HEAD || true)
case "${BRANCH}" in
  '' | main) echo "mac-beta: check out the work branch first (this Mac is on '${BRANCH:-a detached head}')" >&2; exit 2 ;;
esac
POLL=${LONGROAD_BETA_POLL:-30}
MAX_POLLS=${LONGROAD_BETA_MAX_POLLS:-1440}
SELF=$(git hash-object tools/mac-beta.sh)

say() {
  echo "== $(date +%H:%M) $*"
}

stop() {  # $1 the exit status
  trap - INT HUP TERM
  echo
  echo "== 停了。想接着来，再贴同一行就行：做过的、过了的不会重做。"
  exit "$1"
}
trap 'stop 129' HUP
trap 'stop 130' INT
trap 'stop 143' TERM

# One copy at a time in this checkout: a second window with the same line says so and ends.
PID_FILE=$(git rev-parse --git-path longroad-mac-beta.pid)
OTHER=$(cat "${PID_FILE}" 2>/dev/null || true)
case "${OTHER}" in
  '' | *[!0-9]* | "$$") ;;
  *)
    case "$(ps -p "${OTHER}" -o command= 2>/dev/null || true)" in
      *mac-beta*) echo "== 另一个终端窗口里已经在跑了，这边不用再开。" >&2; exit 1 ;;
    esac
    ;;
esac
echo "$$" >"${PID_FILE}"

# ---- What is known of each step -----------------------------------------------------------------------------------------
# GREEN_<step> and RED_<step> hold the commit a step last passed or failed on. The steps: tests (the package's fast suite),
# builds (the four configurations and the harness), check (the widget in the simulator), archive, and of the full round slow
# (the package's full suite) and ui (the builds without a warning, and the UI tests).
STEPS="tests builds check archive slow ui"
for step in ${STEPS}; do
  printf -v "GREEN_${step}" '%s' ""
  printf -v "RED_${step}" '%s' ""
done
WHY=""
# Where the package is: wanted (none is made yet, or a newer one is asked for), made (it waits for its upload), uploaded.
PACKAGE=wanted
# The commit that asked for a package last, as `learn_from_the_branch` found it; empty: none did.
ASKED=unread
# Not empty: that one is asked for before the tests (`Mac: tests later`).
TESTS_LATER=""
# The UI tests that were red in the last result that ran any, as LONGROAD_UI_ONLY takes them. More than so many are run with all.
UI_RED_ONES=""
UI_RED_AT_MOST=40
# The commit whose long runs are on the branch, whatever came out: that is read, not run again.
LONG_RUNS_AT=""

known() {  # $1 GREEN or RED, $2 a step
  local name="$1_$2"
  printf '%s' "${!name}"
}
passed() {  # $1 a step, $2 the commit
  printf -v "GREEN_$1" '%s' "$2"
  printf -v "RED_$1" '%s' ""
}
failed() {  # $1 a step, $2 the commit
  printf -v "GREEN_$1" '%s' ""
  printf -v "RED_$1" '%s' "$2"
}
forget_the_failure() {
  printf -v "RED_$1" '%s' ""
}

# What no step builds.
PAPERS=(':(exclude)docs' ':(exclude)tools' ':(exclude)examples' ':(exclude).github' ':(exclude).claude' ':(exclude)*.md')

# Whether the paths after $2 differ between the commits $1 and $2. A comparison git cannot make counts as a difference.
differs() {
  local from=$1 to=$2
  shift 2
  ! git diff --quiet "${from}" "${to}" -- "$@" 2>/dev/null
}
app_differs() {
  differs "$1" "$2" . "${PAPERS[@]}" ':(exclude)Tests' ':(exclude)UITests'
}

# A step's last pass still stands for the head: nothing it builds has changed since.
stands() {
  local green
  green=$(known GREEN "$1")
  [ -n "${green}" ] || return 1
  case "$1" in
    tests | slow) ! differs "${green}" HEAD Sources Tests Package.swift ;;
    ui) ! app_differs "${green}" HEAD && ! differs "${green}" HEAD UITests ;;
    *) ! app_differs "${green}" HEAD ;;
  esac
}

# Since step $1 failed, something that can change its outcome has come (up to the commit $2), or the cloud asks for another run.
# The package's tests read the app's files too (the guard tests), and a round that stops at its first compile error tried
# nothing after it: so anything but papers brings a failed round back.
mended() {
  local red
  red=$(known RED "$1")
  [ -n "${red}" ] || return 1
  case "$1" in
    tests | builds | slow | ui)
      differs "${red}" "$2" . "${PAPERS[@]}" && return 0
      differs "${red}" "$2" tools/mac-close-out.sh tools/ui-again tools/check-release-harness.sh tools/generate-project.sh && return 0
      ;;
    check)
      app_differs "${red}" "$2" && return 0
      differs "${red}" "$2" UITests tools/widget-sim-check.sh tools/widget-sim-check tools/generate-project.sh && return 0
      ;;
    archive)
      app_differs "${red}" "$2" && return 0
      differs "${red}" "$2" tools/testflight-upload.sh tools/check-release-harness.sh tools/generate-project.sh docs/release/builds.md \
        && return 0
      ;;
  esac
  git log --format=%B "${red}..$2" 2>/dev/null | grep -q '^Mac: run again$'
}

due() {
  ! stands "$1" || return 1
  [ -z "$(known RED "$1")" ] || mended "$1" HEAD
}

# The UI tests a result (its message $1, its line on the UI tests $2) names as red; none when all passed, when it names none, or
# when they are so many that running them alone saves nothing.
learn_the_red_ones() {
  UI_RED_ONES=""
  case "$2" in *'TEST FAILED'*) ;; *) return 0 ;; esac
  UI_RED_ONES=$(grep '^Red UI tests: ' <<<"$1" | head -1 | sed 's/^Red UI tests: //' | tr -cd 'A-Za-z0-9_/ ')
  [ "$(wc -w <<<"${UI_RED_ONES}")" -le "${UI_RED_AT_MOST}" ] || UI_RED_ONES=""
}

# What the result commit $1 of a round says of the commit $2 it validated. WHY names what is not green, for the terminal.
learn_from_a_round() {
  local body tests builds config
  body=$(git log -1 --format=%B "$1")
  WHY=""
  ! grep -q '^Long runs: ' <<<"${body}" || LONG_RUNS_AT=$2
  if grep -q '^Stopped after the compile step' <<<"${body}"; then
    WHY="还没编译过"
    for config in tests builds slow ui; do failed "${config}" "$2"; done
    return
  fi
  tests=$(grep '^swift test: ' <<<"${body}" | head -1)
  case "${tests}" in
    '' | 'swift test: not run'*) ;;
    *'(swift test exit status 0)')
      passed tests "$2"
      case "${tests}" in *'full suite'*) passed slow "$2" ;; esac
      ;;
    *)
      WHY="有测试没过"
      failed tests "$2"
      case "${tests}" in *'full suite'*) failed slow "$2" ;; esac
      ;;
  esac
  # A few UI tests alone: green, they make way for the whole suite; red, they wait for a fix. They never stand for it.
  local ui
  ui=$(grep '^UI tests: ' <<<"${body}" | head -1)
  case "${ui}" in
    'UI tests: only '*)
      learn_the_red_ones "${body}" "${ui}"
      case "${ui}" in
        *'TEST FAILED'* | *'no TEST result line'* | *'not run'*) WHY="还有界面测试没过"; failed ui "$2" ;;
        *'TEST SUCCEEDED'*) forget_the_failure ui ;;
        *) WHY="还有界面测试没过"; failed ui "$2" ;;
      esac
      return 0
      ;;
  esac
  # The shipping variants were tried only when the harness has its line (a round without --with-app builds Debug alone).
  grep -q '^Release harness: ' <<<"${body}" || return 0
  builds=$(grep '^App and widget: ' <<<"${body}" | head -1)
  for config in Debug Release Internal Beta; do
    case "${builds}" in
      *"${config}: ** BUILD SUCCEEDED **"*) ;;
      *) WHY="${WHY}${WHY:+，}${config} 没编译过" ;;
    esac
  done
  grep '^Release harness: ' <<<"${body}" | head -1 | grep '(exit status 0)' | grep -qv 'not checked' \
    || WHY="${WHY}${WHY:+，}安装包的内容检查没过"
  case "${WHY}" in
    '' | 有测试没过) passed builds "$2" ;;
    *) failed builds "$2" ;;
  esac
  [ -n "${ui}" ] || return 0
  learn_the_red_ones "${body}" "${ui}"
  case "${ui}" in
    *'TEST FAILED'* | *'no TEST result line'* | *'not run'*) WHY="${WHY}${WHY:+，}有界面测试没过" ;;
    *'TEST SUCCEEDED'*) ;;
    *) WHY="${WHY}${WHY:+，}有界面测试没过" ;;
  esac
  grep -q '([1-9][0-9]* warnings)' <<<"${builds}" && WHY="${WHY}${WHY:+，}编译有警告"
  case "${WHY}" in
    '' | 有测试没过) passed ui "$2" ;;
    *) failed ui "$2" ;;
  esac
}

# The branch's record, oldest first: what the Mac's own commits of the last hundred say of this branch. Only the result of a
# round and the reports of the three steps count; a step that could not start (another build running, no room) is not a failure
# of what it would have built, so it is simply due again.
learn_from_the_branch() {
  local commit subject at asked last=""
  asked=" $(git log -100 --format=%H --grep='^Mac: new package$' | tr '\n' ' ')"
  ASKED=$(the_newest_ask HEAD)
  TESTS_LATER=""
  if [ -n "${ASKED}" ] && git log -1 --format=%B "${ASKED}" | grep -q '^Mac: tests later$'; then TESTS_LATER=yes; fi
  while IFS=' ' read -r commit subject; do
    case "${asked}" in *" ${commit} "*) last=${commit}; PACKAGE=wanted; printf -v GREEN_archive '%s' "" ;; esac
    at=${subject##* at }
    at=${at%)}
    case "${at}" in '' | *[!0-9a-f]*) continue ;; esac
    git cat-file -e "${at}^{commit}" 2>/dev/null || continue
    case "${subject}" in
      "docs(progress): Mac validation results (${BRANCH} at "*) learn_from_a_round "${commit}" "${at}" ;;
      "docs(progress): Mac step report: widget-sim-check, exit status 0 (${BRANCH} at "*) passed check "${at}" ;;
      "docs(progress): Mac step report: widget-sim-check, exit status 3 (${BRANCH} at "*) failed check "${at}" ;;
      # An archive from before the last ask, and its upload, do not answer that one.
      "docs(progress): Mac step report: testflight-upload, exit status 0 (${BRANCH} at "*)
        if has "${at}" "${last}"; then passed archive "${at}"; PACKAGE=made; fi
        ;;
      "docs(progress): Mac step report: upload, exit status 0 (${BRANCH} at "*)
        if has "${at}" "${last}"; then PACKAGE=uploaded; fi
        ;;
    esac
  done < <(git log --reverse -100 --format='%H %s')
  WHY=""
}

# Whether the commit $1 has the commit $2 in it; with no $2 it has.
has() {
  [ -z "$2" ] || git merge-base --is-ancestor "$2" "$1" 2>/dev/null
}

# ---- The branch ---------------------------------------------------------------------------------------------------------
# The newest commit of $1 that asks for a package.
the_newest_ask() {
  git log -1 --format=%H --grep='^Mac: new package$' "$1" 2>/dev/null
}

# Whether a package has been asked for since this copy read the branch. With --full none is made.
asked_anew() {
  [ "${FULL_ONLY}" = 0 ] && [ "${ASKED}" != unread ] && [ "$(the_newest_ask "origin/${BRANCH}")" != "${ASKED}" ]
}

# Between two steps: a package asked for meanwhile comes first. The new copy pulls, and reads the branch again.
take_up_an_ask() {
  git fetch -q origin "${BRANCH}" 2>/dev/null || true
  asked_anew || return 0
  say "云端要再出一个新包，先做它"
  LONGROAD_BETA_REEXEC=1 exec bash tools/mac-beta.sh
}

# Pulls the branch, sends up a result that stayed here, and goes on as the branch's copy of this script when that changed.
bring_up_to_date() {
  if ! git pull -q --rebase origin "${BRANCH}"; then
    say "分支拉不下来（原因在上面）。我每 ${POLL} 秒再试一次；想停就按 Control+C。"
    while :; do
      a_while || true
      git pull -q --rebase origin "${BRANCH}" >/dev/null 2>&1 && break
    done
  fi
  if [ -n "$(git rev-list "origin/${BRANCH}..HEAD" 2>/dev/null)" ]; then
    git push -q origin "${BRANCH}" || true
  fi
  if [ "$(git hash-object tools/mac-beta.sh)" != "${SELF}" ]; then
    say "这个脚本自己有新版，换成新版接着跑"
    if [ "${FULL_ONLY}" = 1 ]; then
      LONGROAD_BETA_REEXEC=1 exec bash tools/mac-beta.sh --full
    fi
    LONGROAD_BETA_REEXEC=1 exec bash tools/mac-beta.sh
  fi
  take_up_an_ask
}

# One interval between two looks at the branch. Succeeds when Return was pressed in the terminal.
a_while() {
  if [ -t 0 ]; then
    read -r -t "${POLL}" _
  else
    sleep "${POLL}"
    return 1
  fi
}

# Waits until one of the failed steps named can be tried again: a fix on the branch, a new version of this script, the cloud's
# `Mac: run again`, or Return.
wait_for_a_fix() {
  local step looks=0
  say "云端已经收到这个结果，正在修。窗口留着就行：修正一到，它自己拉下来接着跑。（想马上再试一次按回车，想停按 Control+C）"
  while :; do
    if a_while; then
      for step in "$@"; do forget_the_failure "${step}"; done
      say "好，再试一次"
      return
    fi
    git fetch -q origin "${BRANCH}" 2>/dev/null || true
    for step in "$@"; do
      if mended "${step}" "origin/${BRANCH}"; then
        say "修正到了，接着跑"
        return
      fi
    done
    [ "$(git rev-parse -q --verify "origin/${BRANCH}:tools/mac-beta.sh" 2>/dev/null)" = "${SELF}" ] || return
    if asked_anew; then return; fi
    looks=$((looks + 1))
    if [ "${looks}" -ge "${MAX_POLLS}" ]; then
      bash tools/mac-report.sh mac-beta 4 "it waited ${looks} times ${POLL} s for a fix of: $*" || true
      say "等太久了，先停在这里。修好以后再贴同一行，会从这一步接着来。"
      exit 4
    fi
  done
}

# ---- The steps ----------------------------------------------------------------------------------------------------------
# A step stopped by hand (the terminal closed, ^C, terminated) stops this script too.
stopped_by_hand() {
  case "$1" in 129 | 130 | 143) stop "$1" ;; esac
}

# One round for whichever of its two halves is due: $1 the package's tests (tests, or slow in the full round), $2 the builds
# (builds, or ui with the UI tests; none: the tests alone).
run_the_round() {
  local before status half builds=${2:-} args="--skip-replay" halves=""
  if [ -n "${builds}" ] && due "${builds}"; then
    halves="${builds}"
    if [ "${builds}" = ui ]; then args="${args} --ui-tests"; else args="${args} --with-app"; fi
  fi
  if due "$1"; then
    halves="${halves} $1"
    [ "$1" != slow ] || args="${args} --slow"
  else
    args="${args} --skip-tests"
  fi
  for half in ${halves}; do forget_the_failure "${half}"; done
  before=$(git rev-parse HEAD)
  # shellcheck disable=SC2086 # a list of flags
  LONGROAD_UI_ONLY="" bash tools/mac-close-out.sh ${args}
  status=$?
  stopped_by_hand "${status}"
  read_the_result "${before}" ${halves}
  if [ -n "${WHY}" ]; then say "这一轮没全过：${WHY}。"; else say "这一轮过了。"; fi
}

# The UI tests that were red, alone.
run_the_red_ones() {
  local before status
  forget_the_failure ui
  before=$(git rev-parse HEAD)
  LONGROAD_UI_ONLY="${UI_RED_ONES}" bash tools/mac-close-out.sh --skip-replay --ui-tests --skip-tests
  status=$?
  stopped_by_hand "${status}"
  read_the_result "${before}"
  if [ -n "${WHY}" ]; then
    [ -n "$(known RED ui)" ] || failed ui "${before}"
    say "${WHY}。"
  else
    say "上次没过的界面测试，这次都过了。"
  fi
}

# Reads what the round that began at the commit $1 left on the branch; the rest are the halves it was to answer for.
read_the_result() {
  local before=$1 result at half
  shift
  WHY=""
  result=$(git log -1 --format=%H --grep='^docs(progress): Mac validation results (' "${before}..HEAD")
  if [ -n "${result}" ]; then
    at=$(git log -1 --format=%s "${result}")
    at=${at##* at }
    learn_from_a_round "${result}" "${at%)}"
  else
    WHY="这一步没能开始，原因在上面"
  fi
  # Whatever the round did not answer for counts as failed here, so that no round is started twice for nothing.
  for half in "$@"; do
    if [ -z "$(known RED "${half}")" ] && ! stands "${half}"; then failed "${half}" "${before}"; fi
  done
}

run_the_check() {
  local at status
  at=$(git rev-parse HEAD)
  bash tools/widget-sim-check.sh
  status=$?
  stopped_by_hand "${status}"
  tell_what_a_stopped_round_found
  if [ "${status}" = 0 ]; then
    passed check "${at}"
    say "小组件检查过了。"
  else
    failed check "${at}"
    say "小组件检查没过（原因在上面）。"
  fi
}

# What a round that was stopped by hand had already found red among its UI tests: it ended before its result, so its log on the
# T7 alone knows (30 December 2026: a round of six hours, stopped for a package that had to come first). Told once, for the newest
# log of UI tests there is, where no result on the branch speaks of that round: the red ones' names in the report, and in files with
# it what each said and which tests took the longest.
STOPPED_ROUND_TOLD=""
tell_what_a_stopped_round_found() {
  local log folder at told work red one
  [ -z "${STOPPED_ROUND_TOLD}" ] || return 0
  log=$(ls -1t "${LONGROAD_LOG_ROOT:-${LONGROAD_BUILD_VOLUME:-/Volumes/Longroad Build}/close-out-logs}"/20*/ui-tests.log 2>/dev/null | head -1)
  [ -n "${log}" ] || return 0
  STOPPED_ROUND_TOLD=yes
  folder=$(basename "$(dirname "${log}")")
  at=${folder##*-}
  told=$(git log -100 --format=%B)
  case "${told}" in
    *"Mac validation results (${BRANCH} at ${at})"* | *"The UI tests of the stopped round ${folder}: "*) return 0 ;;
  esac
  red=$( (grep -ahoE "Test Case '-\[LongroadUITests\.[A-Za-z0-9_]+ [A-Za-z0-9_]+\]' failed" "${log}" "${log%.log}-wide.log" 2>/dev/null || true) \
    | sed -E "s/^.*LongroadUITests\.([A-Za-z0-9_]+) ([A-Za-z0-9_]+)\].*$/\1\/\2/" | sort -u)
  work=$(mktemp -d "${TMPDIR:-/tmp}/longroad-stopped.XXXXXX") || return 0
  mkdir -p "${work}/stopped-${folder}/evidence"
  {
    echo "The UI tests of the stopped round ${folder}: $(grep -ac "^Test Case '.*' passed (" "${log}") passed, $(grep -ac "^Test Case '.*' failed (" "${log}") failed, on the first simulator."
    if [ -n "${red}" ]; then
      echo "Red, on either simulator (what each said: red-ui-tests.txt beside this):"
      tr '\n' ' ' <<<"${red}" | fold -s -w 400
      echo
    fi
  } >"${work}/stopped-${folder}/report-notes.txt"
  if [ -n "${red}" ]; then
    (grep -ahE ': error: |^Test Case .* failed \(' "${log}" "${log%.log}-wide.log" 2>/dev/null || true) | sed 's#^.*/UITests/#UITests/#' \
      | awk '!seen[$0]++ && kept++ < 400' | cut -c1-600 >"${work}/stopped-${folder}/evidence/red-ui-tests.txt"
  fi
  for one in "${log}" "${log%.log}-wide.log"; do
    [ -f "${one}" ] || continue
    echo "$(basename "${one}"), in seconds, the longest first:"
    sed -nE "s/^Test Case '-\[LongroadUITests\.([A-Za-z0-9_]+) ([A-Za-z0-9_]+)\]' (passed|failed|skipped) \(([0-9.]+) seconds\).*$/\4 \1\/\2 \3/p" \
      "${one}" | sort -rn | awk '{ sum += $1 } NR <= 60 { print } END { printf "%d tests, %.0f minutes in all\n\n", NR, sum / 60 }'
  done >"${work}/stopped-${folder}/evidence/slowest-ui-tests.txt"
  bash tools/mac-report.sh stopped-round 0 "what its UI tests had found before it was stopped" "${work}/stopped-${folder}" || true
  rm -rf "${work}"
}

run_the_archive() {
  local at status
  at=$(git rev-parse HEAD)
  bash tools/testflight-upload.sh --archive-only
  status=$?
  stopped_by_hand "${status}"
  if [ "${status}" = 0 ]; then
    passed archive "${at}"
    JUST_ARCHIVED=1
  else
    failed archive "${at}"
    say "包没出来（原因在上面）。"
  fi
}

# Everything that must be green before an archive.
until_the_checks_are_green() {
  while :; do
    bring_up_to_date
    # The package that comes before the tests: the check alone holds it.
    if [ -n "${TESTS_LATER}" ]; then
      if stands check; then return; fi
      if due check; then
        say "这个包先出，别的测试等你传完再跑。先看小组件在模拟器里会不会动（大约 20 分钟，会弹出一个模拟器，不用管它）"
        run_the_check
      else
        wait_for_a_fix check
      fi
      continue
    fi
    # With the builds green, the widget's check comes before a second run of the tests: of the two it is the one nothing on
    # Linux can foretell, so its fix and theirs come in one push. And a check that was red comes first of all when its fix is
    # there (28 December 2026): it builds the Internal app itself, in 12 minutes, where the round takes the better part of an
    # hour. While it stays red, no shipping build is made of a head that its next fix will change again; the package's tests
    # hold nothing of the widget's, so they run while its fix is on the way.
    if due check && { stands builds || [ -n "$(known RED check)" ]; }; then
      say "第 2 步：小组件在模拟器里的检查（大约 20 分钟，会弹出一个模拟器，不用管它）"
      run_the_check
    elif [ -n "$(known RED check)" ] && ! stands builds; then
      if due tests; then
        say "小组件的修正还在路上，这台 Mac 先把测试跑了（大约 35 分钟）"
        run_the_round tests
      else
        wait_for_a_fix tests check
      fi
    elif due tests || due builds; then
      say "第 1 步：编译和测试（大约 40 分钟到一小时）"
      run_the_round tests builds
    elif stands tests && stands builds && stands check; then
      return
    else
      wait_for_a_fix tests builds check
    fi
  done
}

until_there_is_an_archive() {
  [ "${PACKAGE}" = wanted ] || return 0
  while :; do
    until_the_checks_are_green
    if stands archive; then break; fi
    if [ -n "${TESTS_LATER}" ]; then say "接着出 Beta 包（大约 10 分钟）"; else say "检查全绿。第 3 步：出 Beta 包（大约 10 分钟）"; fi
    run_the_archive
    if stands archive; then break; fi
    wait_for_a_fix archive
  done
  PACKAGE=made
}

# The upload is Roger's click. Return in the terminal says it is done; what was typed before the question does not count. For an
# archive of an earlier start the Organizer is opened again.
until_it_is_uploaded() {
  local newest
  if [ "${PACKAGE}" = uploaded ]; then
    say "这个包已经传过了，接着跑整轮检查。"
    return 0
  fi
  if [ "${JUST_ARCHIVED}" = 0 ]; then
    newest=$(ls -1dt "${HOME}/Library/Developer/Xcode/Archives"/*/Longroad\ *.xcarchive 2>/dev/null | head -1)
    [ -z "${newest}" ] || open "${newest}" || true
  fi
  echo
  say "包做好了，上传窗口（Xcode 的 Organizer）已经打开，选中的就是它。请你点："
  echo "     1. Distribute App"
  echo "     2. TestFlight Internal Only，然后 Distribute"
  echo "     3. 等它说上传成功，回到这个窗口按一下回车。"
  echo "   按了回车，这台 Mac 会接着跑整轮检查（大约六个小时，适合夜里跑），结果自动报到分支上。现在不想跑，直接关掉这个窗口就行。"
  if [ ! -t 0 ]; then
    say "这里没有键盘可以按回车：传好以后，整轮检查用 tools/mac-beta.sh --full"
    exit 0
  fi
  while read -r -t 1 _; do :; done
  read -r _ || stop 129
  PACKAGE=uploaded
  bash tools/mac-report.sh upload 0 "Roger pressed Return in the terminal: the Beta is uploaded" || true
}

until_the_full_round_is_green() {
  while :; do
    bring_up_to_date
    if [ -n "${UI_RED_ONES}" ] && due ui; then
      say "先只重跑上次没过的界面测试（大约 20 分钟）：${UI_RED_ONES}"
      run_the_red_ones
    elif due slow || due ui; then
      say "整轮检查：慢测试、界面测试、截图（大约六个小时）"
      run_the_round slow ui
    elif stands slow && stands ui; then
      return
    else
      wait_for_a_fix slow ui
    fi
  done
}

# The experiment's simulations and the sleep-regularity replays, once for what they compute.
the_long_runs() {
  local before status
  [ -z "${LONG_RUNS_AT}" ] \
    || differs "${LONG_RUNS_AT}" HEAD Sources/Experiment Sources/AgeEngine Sources/EngineReplayLab Tests/ExperimentTests || return 0
  say "最后一步：两段只需跑一次的长计算（大约 25 分钟）"
  before=$(git rev-parse HEAD)
  bash tools/mac-close-out.sh --skip-tests --skip-replay --long-runs
  status=$?
  stopped_by_hand "${status}"
  read_the_result "${before}"
  if [ -n "${WHY}" ]; then say "长计算没跑成：${WHY}。不影响整轮检查的结果，云端会接着处理。"; else say "长计算跑完了，结果在分支上。"; fi
}

# The app has changed since the widget's check passed (the fixes of the full round): checked once more, while the window is open.
the_check_once_more() {
  [ -n "$(known GREEN check)" ] && due check || return 0
  say "顺便再查一次小组件：它的代码在上次检查以后变过（大约 20 分钟）"
  run_the_check
}

# ---- Start --------------------------------------------------------------------------------------------------------------
if [ -z "${LONGROAD_BETA_REEXEC:-}" ]; then
  bash tools/mac-stay-awake.sh mac-beta "$$" || true
  if [ "${FULL_ONLY}" = 1 ]; then
    say "这个窗口会把整轮检查跑到全绿（一轮大约六个小时）。"
  else
    say "这个窗口会一步步跑到弹出上传窗口：编译和测试，小组件检查，出 Beta 包。"
  fi
  echo "   哪一步没过，它就停下来等云端推修正，拉下来接着跑；你不用管，也不用再贴别的。"
  echo "   想停按 Control+C；再贴同一行，会从停的地方接着来。"
fi
bring_up_to_date
learn_from_the_branch
JUST_ARCHIVED=0
if [ "${FULL_ONLY}" = 0 ]; then
  until_there_is_an_archive
  until_it_is_uploaded
fi
until_the_full_round_is_green
say "整轮检查全绿，结果在分支上。"
the_long_runs
take_up_an_ask
the_check_once_more
take_up_an_ask
if [ -n "$(known RED check)" ]; then
  say "都跑完了，这个窗口可以关了。小组件检查没过的地方，云端会接着修。"
else
  say "都跑完了，这个窗口可以关了。要不要合进 main，等你点头。"
fi
rm -f "${PID_FILE}"
exit 0
}
