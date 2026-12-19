#!/usr/bin/env bash
# What a step on Roger's Mac leaves on the work branch by itself (19 December 2026).
#
# A round pushes its result commit. The widget's simulator check and the archive pushed nothing, and a round that stopped in its
# first steps (the build lock, the T7's volume, a checkout that is not clean, the disk's room) left nothing either: their
# outcome reached the cloud session only when Roger pasted the terminal. On 17 and 18 December 2026 nothing was pasted. The
# record spoke for two days of a Beta "archived on 17 December" that had never been made, and nobody knew that the simulator
# check had passed twice (docs/progress.md, the night of 18 December). Since then each of those steps calls this script on its
# way out, and Roger can run it alone, as one short line.
#
# It writes the Mac's state into the message of one empty commit and pushes it to the work branch:
#   - the step, its exit status and how far it got (what the step passed in), and the lines the step left for its report
#     (<the step's log folder>/report-notes.txt: an archive's row for docs/release/builds.md);
#   - the checkout: its branch, head, commit count and uncommitted paths, and how it stands to the remote branch;
#   - a Longroad build that is running now (the build lock's owner);
#   - macOS, Xcode, and the room on the Mac's own disk and on the T7's build volume;
#   - the newest Longroad archives in ~/Library/Developer/Xcode/Archives and, for each, the names of its Info.plist's keys and
#     the distribution record Xcode wrote there, when there is one. No record is "no record", not "not uploaded": what Xcode
#     writes there was not seen on Roger's Mac when this was written, which is why the keys' names are listed;
#   - what the step's own folder says (a simulator check's verdict lines, an archive attempt's outcome, else its files and the
#     last lines of the newest), then the log root's newest folders, the newest simulator check's verdict lines and the newest
#     archive attempt's outcome.
#
# The commit is made on the remote branch's head with git's plumbing (commit-tree, then a push of that commit). The Mac's
# checkout, its index and its local branch are never touched: a report cannot dirty the tree an archive is built from, cannot
# conflict, and leaves nothing behind when its push fails (it is tried three times). The local branch is then one commit behind
# the remote. The next `git pull --rebase` brings it level (every command given to Roger starts with one), and a round that
# pushes its result over a report rebases once, as it does over a push from the cloud.
#
# Nothing secret goes into the message. The team ID (the environment, ~/.config/longroad/asc.env, the signing certificate, as
# tools/testflight-upload.sh finds it) and the App Store Connect key and issuer IDs (the environment, that file,
# LONGROAD_REPORT_REDACT), signing identities, e-mail addresses and the home folder's name are taken out of every line; in a
# distribution record, the value of a key that names a person, an account, a team or a signing item is not shown; the key
# files are never read; git's own error text, which can hold a remote's address, is never printed.
# The script reads. On the Mac it changes git's remote-tracking ref, and leaves a copy of the report in the step's log folder
# (mac-report.txt); nothing else. The repository is public, and a path the head does not hold (untracked, or new in the index)
# is Roger's own file name until he commits it: the report gives its folder and its kind, never its name. Device and other
# IDs in a log's lines (a UUID, a phone's identifier, a key file's name) are taken out too.
#
# Usage (in the checkout, on the Mac):
#   tools/mac-report.sh                          the Mac's state now (the step is "status"): the line for Roger to run
#   git fetch origin && git show origin/<work branch>:tools/mac-report.sh | bash
#                                                the same from the remote branch's copy of this script: for a checkout that is
#                                                behind, or not clean, or of before 19 December 2026. Nothing is pulled and the
#                                                checkout is not touched (`| bash -s -- --print` to pass arguments)
#   tools/mac-report.sh <step> <exit status> [<how far it got> [<the step's log folder>]]
#                                                called on their way out by tools/mac-close-out.sh (a round that stops before
#                                                its result is pushed), tools/widget-sim-check.sh and tools/testflight-upload.sh
#   tools/mac-report.sh --print [<the same>]     print the report; the remote is not asked and nothing is pushed
# Environment: LONGROAD_NO_REPORT=1 (no report: one line, exit 0; for a test that runs a step in a checkout with a real remote),
#   LONGROAD_BRANCH (the branch to report to; default the checked-out one; `main` and a detached head are refused, as nothing
#   goes to `main` without Roger's approval), LONGROAD_LOG_ROOT, LONGROAD_BUILD_VOLUME and LONGROAD_BUILD_LOCK (as the steps
#   read them), LONGROAD_REPORT_REDACT (more words to take out, separated by spaces), LONGROAD_PLISTBUDDY (default
#   /usr/libexec/PlistBuddy).
# Exit status: 0 whether or not the report could be pushed (a report is a help, not a condition; its last line says which), 1
#   when this is not a Mac, 2 on a usage error. Written for the bash 3.2 that macOS ships. Tested on Linux with stand-ins for
#   the Mac's tools and a bare repository for the remote (tools/mac-report/tests).
# The whole script is wrapped in { ... }: bash reads it to the end before running it. So it can be read from a pipe (the
# second usage line) while its commands' input is closed, and a pull that changes this file cannot make it run half old and
# half new lines.
{
set -u
# No command below reads the terminal or, when bash reads this script from a pipe, the rest of the script (ssh would).
exec </dev/null

USAGE="usage: tools/mac-report.sh [--print] [<step> <exit status> [<how far it got> [<the step's log folder>]]]"
PRINT_ONLY=0
if [ "${1:-}" = "--print" ]; then
  PRINT_ONLY=1
  shift
fi
if [ $# -gt 4 ]; then
  echo "${USAGE}" >&2
  exit 2
fi
STEP=${1:-status}
STATUS=${2:-}
WHAT=${3:-}
STEP_DIR=${4:-}
case "${STEP}" in
  '' | *[!A-Za-z0-9._-]*) echo "${USAGE}" >&2; exit 2 ;;
esac
case "${STATUS}" in
  *[!0-9]*) echo "${USAGE}" >&2; exit 2 ;;
esac
if [ "${STEP}" != status ] && [ -z "${STATUS}" ]; then
  echo "${USAGE}" >&2
  exit 2
fi
if [ "$(uname -s)" != Darwin ]; then
  echo "mac-report: run this on the Mac (this is $(uname -s))" >&2
  exit 1
fi
if [ "${LONGROAD_NO_REPORT:-}" = 1 ] && [ "${PRINT_ONLY}" = 0 ]; then
  echo "== mac-report: no report (LONGROAD_NO_REPORT=1)"
  exit 0
fi

# Why no report could be made or pushed: one line for Roger, who then pastes the terminal as before.
not_reported() {
  echo "== 这一步的结果没能自动报到分支上：$*" >&2
  echo "   (mac-report: nothing was pushed. Please paste the terminal's last screen to the cloud session.)" >&2
  exit 0
}

ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || not_reported "这里不是 git 仓库 (not in a git checkout)"
cd "${ROOT}" || not_reported "进不了仓库目录 (cannot enter ${ROOT})"
BRANCH=${LONGROAD_BRANCH:-$(git symbolic-ref --quiet --short HEAD || true)}
if [ "${PRINT_ONLY}" = 0 ]; then
  if [ -z "${BRANCH}" ] || [ "${BRANCH}" = main ]; then
    not_reported "这台 Mac 在 '${BRANCH:-a detached head}' 上；报告只推到工作分支，不推 main (a report goes to a work branch, never to main)"
  fi
  git remote get-url origin >/dev/null 2>&1 || not_reported "没有 origin 远端 (no remote named origin)"
fi
WORK=$(mktemp -d "${TMPDIR:-/tmp}/longroad-mac-report.XXXXXX") || not_reported "建不了临时目录 (no temporary folder)"
trap 'rm -rf "${WORK}"' EXIT

# Git asks nothing at the terminal (a report runs at the end of an unattended step) and gives up on a stalled transfer.
export GIT_TERMINAL_PROMPT=0
GIT_NET=(-c http.lowSpeedLimit=1000 -c http.lowSpeedTime=30)
# A remote reached over ssh asks for a passphrase at the terminal itself, past git: in batch mode it fails instead of waiting,
# and a report that waited would keep its step, and the build lock, alive. Left alone when the Mac names its own ssh command.
if [ -z "${GIT_SSH_COMMAND:-}" ] && [ -z "${GIT_SSH:-}" ] && [ -z "$(git config --get core.sshCommand 2>/dev/null || true)" ]; then
  export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=20"
fi

# The remote branch's head, fetched into the remote-tracking ref: the report's parent. Empty when the remote cannot be reached.
remote_head() {
  git "${GIT_NET[@]}" fetch -q origin "+refs/heads/${BRANCH}:refs/remotes/origin/${BRANCH}" >/dev/null 2>&1 || return 1
  git rev-parse --verify -q "refs/remotes/origin/${BRANCH}^{commit}"
}

# ---- The facts ------------------------------------------------------------------------------------------------------------
HEAD_SHA=$(git rev-parse --short HEAD 2>/dev/null || echo unknown)
HEAD_COUNT=$(git rev-list --count HEAD 2>/dev/null || echo "?")
HEAD_SUBJECT=$(git log -1 --format=%s 2>/dev/null | cut -c1-110)
DIRTY=$(git -c core.quotePath=false status --porcelain 2>/dev/null || true)
DIRTY_COUNT=$(printf '%s' "${DIRTY}" | grep -c . || true)
REMOTE_SHA=""
REMOTE_LINE="the remote branch was not asked (--print)"
if [ "${PRINT_ONLY}" = 0 ]; then
  REMOTE_SHA=$(remote_head || true)
  if [ -n "${REMOTE_SHA}" ]; then
    AHEAD=$(git rev-list --count "${REMOTE_SHA}..HEAD" 2>/dev/null || echo "?")
    BEHIND=$(git rev-list --count "HEAD..${REMOTE_SHA}" 2>/dev/null || echo "?")
    REMOTE_LINE="origin/${BRANCH} is at $(git rev-parse --short "${REMOTE_SHA}"): this checkout is ${AHEAD} ahead and ${BEHIND} behind"
  else
    not_reported "连不上 origin 的 ${BRANCH}（网络、登录，或远端没有这个分支；在终端跑 git fetch origin 看原因）(git fetch failed)"
  fi
fi

BUILD_VOLUME=${LONGROAD_BUILD_VOLUME:-"/Volumes/Longroad Build"}
if [ -n "${LONGROAD_LOG_ROOT:-}" ]; then
  LOG_ROOT=${LONGROAD_LOG_ROOT}
elif [ -d "${BUILD_VOLUME}/close-out-logs" ]; then
  LOG_ROOT="${BUILD_VOLUME}/close-out-logs"
else
  LOG_ROOT="${HOME}/longroad-close-out-logs"
fi
ARCHIVES_ROOT="${HOME}/Library/Developer/Xcode/Archives"
KEPT_ROOT="${BUILD_VOLUME}/Xcode Archives (from the Mac)"
PLISTBUDDY=${LONGROAD_PLISTBUDDY:-/usr/libexec/PlistBuddy}
LOCK=${LONGROAD_BUILD_LOCK:-/tmp/longroad-mac-build.lock}

# The uncommitted paths. One that the head holds is a name the branch's readers know already, and is named. A new one
# (untracked, or new in the index) is Roger's own file name until he commits it, and the repository is public: the report gives
# the nearest folder the head holds and the kind of file, never the name.
in_head() {
  git cat-file -e "HEAD:$1" 2>/dev/null
}
# A path as `git status --porcelain` prints it: one with a space is in double quotes. One with an escape in it is left as it
# is, is then found in no head, and is counted as new.
unquoted() {
  local inner
  case "$1" in
    \"*\\*\") printf '%s' "$1" ;;
    \"*\")
      inner=${1#\"}
      printf '%s' "${inner%\"}"
      ;;
    *) printf '%s' "$1" ;;
  esac
}
# Where the new path $1 is, and its kind: "docs/ui-screenshots/: .png", "the checkout's root: a folder".
new_path_place() {
  local path=${1%/} kind folder
  case "$1" in
    */) kind="a folder" ;;
    *)
      kind=${path##*/}
      case "${kind}" in
        ?*.*) kind=".${kind##*.}" ;;
        *) kind="a file with no extension" ;;
      esac
      case "${kind}" in
        . | .*[!A-Za-z0-9]* | .?????????*) kind="a file" ;;
      esac
      ;;
  esac
  folder=${path}
  while :; do
    case "${folder}" in
      */*) folder=${folder%/*} ;;
      *)
        folder=""
        break
        ;;
    esac
    ! in_head "${folder}" || break
  done
  if [ -n "${folder}" ]; then
    echo "${folder}/: ${kind}"
  else
    echo "the checkout's root: ${kind}"
  fi
}
dirty_lines() {
  local line state rest from to more
  printf '%s\n' "${DIRTY}" | while IFS= read -r line; do
    [ -n "${line}" ] || continue
    state=${line:0:2}
    rest=${line:3}
    case "${rest}" in
      *' -> '*)
        from=$(unquoted "${rest%% -> *}")
        to=$(unquoted "${rest#* -> }")
        ;;
      *)
        from=""
        to=$(unquoted "${rest}")
        ;;
    esac
    if in_head "${to}"; then
      echo "named ${state} ${rest}"
    elif [ -n "${from}" ] && in_head "${from}"; then
      echo "named ${state} ${from} -> a new path in $(new_path_place "${to}")"
    else
      echo "new ${state} in $(new_path_place "${to}")"
    fi
  done >"${WORK}/dirty"
  (grep '^named ' "${WORK}/dirty" || true) | head -12 | cut -c7-170 | sed 's/^/    /'
  (grep '^new ' "${WORK}/dirty" || true) | cut -c5- | LC_ALL=C sort | uniq -c | LC_ALL=C sort -rn \
    | sed -E 's/^ *([0-9]+) (.*)$/    \2 (\1)/' >"${WORK}/new-paths"
  head -12 "${WORK}/new-paths"
  more=$(($(grep -c . "${WORK}/new-paths" || true) - 12))
  [ "${more}" -le 0 ] || echo "    and ${more} more group(s) of new paths"
}

# The build lock's owner (tools/mac-build-lock.sh: a folder with pid, who and since; held while that PID still runs a step).
lock_line() {
  local pid who since
  pid=$(cat "${LOCK}/pid" 2>/dev/null || true)
  if [ -z "${pid}" ]; then
    echo "none (no build lock)"
    return 0
  fi
  who=$(cat "${LOCK}/who" 2>/dev/null || echo "?")
  since=$(cat "${LOCK}/since" 2>/dev/null || echo "?")
  if kill -0 "${pid}" 2>/dev/null; then
    case "$(ps -p "${pid}" -o command= 2>/dev/null || true)" in
      *mac-close-out* | *widget-sim-check* | *testflight-upload*)
        if [ "${who}" = "${STEP}" ]; then
          echo "this step itself (${who}, since ${since})"
        else
          echo "${who}, since ${since} (PID ${pid}, still running)"
        fi
        return 0
        ;;
    esac
  fi
  echo "none (the lock's last owner, ${who} since ${since}, has ended)"
}

mac_line() {
  local os xcode
  os=$(sw_vers -productVersion 2>/dev/null || true)
  xcode=$(xcodebuild -version 2>/dev/null | head -1 || true)
  echo "macOS ${os:-not known}, ${xcode:-Xcode not known}"
}

# Free room at path $1, named $2.
room_line() {
  local line
  line=$(df -Pk "$1" 2>/dev/null | awk 'NR == 2 { printf "%.1f GB free of %.1f GB", $4 / 1048576, $2 / 1048576 }')
  echo "  $2: ${line:-not known (df gave nothing)}"
}

# What Xcode wrote into archive $1's Info.plist: its top keys' names (names only: ApplicationProperties holds the signing
# identity and the team), then the distribution record's "key = value" lines on one line. A key whose name speaks of a person,
# an account, a team or a signing item keeps its name and loses its value.
HIDDEN_KEYS='[Nn]ame|[Uu]ser|[Aa]ccount|[Mm]ail|[Aa]pple|[Tt]eam|[Ii]dentity|[Ii]dentifier|ID|[Pp]rovider|[Cc]ertificate|[Pp]rofile|[Ss]igning|[Dd]eveloper'
distribution_record() {
  local keys record pairs
  if [ ! -f "$1/Info.plist" ]; then
    echo "no Info.plist in it"
    return 0
  fi
  if [ ! -x "${PLISTBUDDY}" ]; then
    echo "its Info.plist was not read (no PlistBuddy here)"
    return 0
  fi
  keys=$("${PLISTBUDDY}" -c 'Print' "$1/Info.plist" 2>/dev/null | sed -n 's/^    \([A-Za-z][A-Za-z0-9_]*\) = .*$/\1/p' \
    | head -20 | paste -s -d ' ' -)
  if record=$("${PLISTBUDDY}" -c 'Print :Distributions' "$1/Info.plist" 2>/dev/null) && [ -n "${record}" ]; then
    pairs=$(printf '%s\n' "${record}" | sed -n 's/^[[:space:]]*\([A-Za-z][A-Za-z0-9_]* = .*\)$/\1/p' \
      | grep -v -E ' = (Dict|Array) \{$' \
      | sed -E "s/^([A-Za-z0-9_]*(${HIDDEN_KEYS})[A-Za-z0-9_]*) = .*/\\1 = <not shown>/" \
      | paste -s -d ';' - | sed 's/;/; /g' | cut -c1-420)
    echo "Info.plist keys: ${keys:-none read}; distribution record: ${pairs:-present, with no value read}"
  else
    echo "Info.plist keys: ${keys:-none read}; no distribution record"
  fi
}

archives_lines() {
  local found=0 archive holds listed kept count
  listed=$( (ls -1dt "${ARCHIVES_ROOT}"/*/Longroad\ *.xcarchive 2>/dev/null || true) | head -4)
  while IFS= read -r archive; do
    [ -n "${archive}" ] || continue
    found=$((found + 1))
    if [ -d "${archive}/Products/Applications/Longroad.app" ]; then
      holds="holds Longroad.app"
    else
      holds="NO Longroad.app in it (an archive that failed, or one being made)"
    fi
    echo "  $(basename "$(dirname "${archive}")")/$(basename "${archive}"): ${holds}; $(distribution_record "${archive}")"
  done <<<"${listed}"
  [ "${found}" -gt 0 ] || echo "  none (no Longroad archive in ~/Library/Developer/Xcode/Archives)"
  if [ -d "${KEPT_ROOT}" ]; then
    kept=$( (ls -1dt "${KEPT_ROOT}"/*/Longroad\ *.xcarchive 2>/dev/null || true) )
    count=$(printf '%s' "${kept}" | grep -c . || true)
    if [ "${count}" -gt 0 ]; then
      echo "  moved to the T7: ${count} older archive(s), the newest $(basename "$(printf '%s\n' "${kept}" | head -1)")"
    else
      echo "  moved to the T7: none"
    fi
  fi
}

# The verdict lines of the simulator check whose folder is $1 (its run.log holds every line the script said).
sim_check_lines() {
  local lines
  if [ ! -f "$1/run.log" ]; then
    echo "    no run.log in it"
    return 0
  fi
  lines=$(grep -E '^widget-sim-check: (VERDICT|CHECK (PASSED|FAILED)|FAILED)' "$1/run.log" | tail -8 | cut -c1-420)
  if [ -z "${lines}" ]; then
    echo "    no verdict line in its run.log (a check that is running, or one that was stopped); its last lines:"
    lines=$(tail -n 3 "$1/run.log" | cut -c1-420)
  fi
  printf '%s\n' "${lines}" | sed 's/^/    /'
}

# How far the archive attempt whose folder is $1 got, from the logs tools/testflight-upload.sh leaves there.
archive_attempt_lines() {
  local line
  echo "    files: $(ls -1 "$1" 2>/dev/null | tr '\n' ' ')"
  if [ -f "$1/archive.log" ]; then
    line=$(grep -E '\*\* ARCHIVE (SUCCEEDED|FAILED) \*\*' "$1/archive.log" | tail -1)
    echo "    archive.log: ${line:-neither ARCHIVE SUCCEEDED nor ARCHIVE FAILED (a build that is running, or one that was stopped)}"
    grep -E 'error:' "$1/archive.log" | sort -u | head -8 | cut -c1-300 | sed 's/^/      /'
  else
    echo "    no archive.log: the script stopped before xcodebuild archive"
  fi
  if [ -f "$1/release-harness.log" ]; then
    grep -E '^(FAIL |Release harness:)' "$1/release-harness.log" | head -12 | cut -c1-300 | sed 's/^/    /'
  fi
  if [ -f "$1/export.log" ]; then
    grep -E 'EXPORT (SUCCEEDED|FAILED)|Upload succeeded|error:' "$1/export.log" | tail -4 | cut -c1-300 | sed 's/^/    export.log: /'
  fi
}

# What the step's own folder $1 says: a simulator check's verdict lines, an archive attempt's outcome, else (a round) its
# files' names and the last lines of the newest of them.
step_dir_lines() {
  local newest
  if [ -f "$1/run.log" ]; then
    sim_check_lines "$1"
    return 0
  fi
  case "$(basename "$1")" in
    upload-*)
      archive_attempt_lines "$1"
      return 0
      ;;
  esac
  echo "    files: $(ls -1 "$1" 2>/dev/null | head -20 | tr '\n' ' ')"
  newest=$( (ls -1t "$1" 2>/dev/null || true) | grep -v -x 'mac-report.txt' | head -1)
  if [ -n "${newest}" ] && [ -f "$1/${newest}" ]; then
    echo "    the newest, ${newest}, ends:"
    tail -n 5 "$1/${newest}" 2>/dev/null | cut -c1-300 | sed 's/^/      /'
  fi
}

logs_lines() {
  local newest
  if [ ! -d "${LOG_ROOT}" ]; then
    echo "  no such folder"
    return 0
  fi
  ls -1t "${LOG_ROOT}" 2>/dev/null | head -10 | sed 's/^/  /'
  newest=$( (ls -1dt "${LOG_ROOT}"/widget-sim-* 2>/dev/null || true) | head -1)
  if [ -z "${newest}" ]; then
    echo "  No simulator check's folder there."
  elif [ -n "${STEP_DIR}" ] && [ "${newest}" -ef "${STEP_DIR}" ]; then
    echo "  The newest simulator check is this step's folder (above)."
  else
    echo "  The newest simulator check, $(basename "${newest}"):"
    sim_check_lines "${newest}"
  fi
  newest=$( (ls -1dt "${LOG_ROOT}"/upload-* 2>/dev/null || true) | head -1)
  if [ -z "${newest}" ]; then
    echo "  No archive attempt's folder there."
  elif [ -n "${STEP_DIR}" ] && [ "${newest}" -ef "${STEP_DIR}" ]; then
    echo "  The newest archive attempt is this step's folder (above)."
  else
    echo "  The newest archive attempt, $(basename "${newest}"):"
    archive_attempt_lines "${newest}"
  fi
}

# ---- What is taken out of every line --------------------------------------------------------------------------------------
# The non-secret IDs of ~/.config/longroad/asc.env, read as tools/testflight-upload.sh reads them (not sourced).
CONFIG_FILE="${HOME}/.config/longroad/asc.env"
config_value() {
  [ -f "${CONFIG_FILE}" ] || return 0
  sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*[\"']\{0,1\}\([^\"'[:space:]]*\)[\"']\{0,1\}[[:space:]]*\$/\1/p" "${CONFIG_FILE}" | tail -1
}
# The team of the first signing certificate in the keychain, as tools/testflight-upload.sh finds it when no variable names
# one, and asked for here in that case only. Reading a certificate asks for no password.
certificate_team() {
  local kind team=""
  command -v security >/dev/null 2>&1 || return 0
  command -v openssl >/dev/null 2>&1 || return 0
  for kind in "Apple Development" "Apple Distribution"; do
    team=$( (security find-certificate -c "${kind}" -p 2>/dev/null || true) | (openssl x509 -noout -subject 2>/dev/null || true) \
      | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p' | head -1)
    [ -z "${team}" ] || break
  done
  printf '%s' "${team}"
}
{
  echo 's/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/<e-mail>/g'
  echo 's/(Apple Development|Apple Distribution|iPhone Developer|iPhone Distribution|Developer ID Application|Mac Developer): [^"()]*\([A-Z0-9]{10}\)/<signing identity>/g'
  echo 's/((DEVELOPMENT_TEAM|[Tt]eam ID|[Tt]eamID|[Tt]eam)[ :="'"'"']+)[A-Z0-9]{10}([^A-Za-z0-9]|$)/\1<team>\3/g'
  echo 's#/Users/[^/ ]+#~#g'
  echo 's/[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}/<uuid>/g'
  echo 's/[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}/<device id>/g'
  echo 's/AuthKey_[A-Za-z0-9]+/AuthKey_<removed>/g'
  set -f # the words are split on spaces and never read as file patterns
  KNOWN_TEAM="${DEVELOPMENT_TEAM:-}$(config_value LONGROAD_TEAM_ID)"
  [ -n "${KNOWN_TEAM}" ] || KNOWN_TEAM=$(certificate_team)
  for word in ${DEVELOPMENT_TEAM:-} ${ASC_KEY_ID:-} ${ASC_ISSUER_ID:-} $(config_value LONGROAD_TEAM_ID) $(config_value ASC_KEY_ID) \
    $(config_value ASC_ISSUER_ID) ${KNOWN_TEAM} ${LONGROAD_REPORT_REDACT:-}; do
    # A word of letters, digits, "-" and "_", six or more: safe inside a pattern, and too long to be a common word.
    case "${word}" in
      *[!A-Za-z0-9_-]* | '' | ? | ?? | ??? | ???? | ?????) continue ;;
    esac
    echo "s/${word}/<removed>/g"
  done
  set +f
} >"${WORK}/redact.sed"

# ---- The message ----------------------------------------------------------------------------------------------------------
# The month in English whatever the Mac's language is (the report is read in English).
NOW_LOCAL=$(LC_ALL=C date '+%H:%M:%S %Z on %e %B %Y' | sed 's/  */ /g')
NOW_UTC=$(date -u '+%Y-%m-%d %H:%M UTC')
if [ "${STEP}" = status ]; then
  TITLE="docs(progress): Mac status report (${BRANCH:-no branch} at ${HEAD_SHA})"
else
  TITLE="docs(progress): Mac step report: ${STEP}, exit status ${STATUS} (${BRANCH:-no branch} at ${HEAD_SHA})"
fi
{
  echo "${TITLE}"
  echo
  if [ "${STEP}" = status ]; then
    echo "The Mac's state, asked for by hand (tools/mac-report.sh)."
  else
    echo "${STEP} on Roger's Mac ended with exit status ${STATUS}${WHAT:+: ${WHAT}}"
  fi
  echo "Reported at ${NOW_LOCAL} (${NOW_UTC})."
  if [ -n "${STEP_DIR}" ] && [ -f "${STEP_DIR}/report-notes.txt" ]; then
    echo
    echo "From the step:"
    head -30 "${STEP_DIR}/report-notes.txt" | cut -c1-420 | sed 's/^/  /'
  fi
  echo
  echo "The checkout: ${BRANCH:-a detached head} at ${HEAD_SHA} (commit count ${HEAD_COUNT}): ${HEAD_SUBJECT}"
  echo "  ${REMOTE_LINE}"
  if [ "${DIRTY_COUNT}" -gt 0 ]; then
    echo "  ${DIRTY_COUNT} uncommitted path(s): one this head holds is named (at most 12), a new one is counted by its folder and kind:"
    dirty_lines
  else
    echo "  no uncommitted change"
  fi
  echo "A Longroad build running now: $(lock_line)"
  mac_line
  echo "Room:"
  room_line "${HOME}" "the Mac's own disk"
  if [ -d "${BUILD_VOLUME}" ]; then
    room_line "${BUILD_VOLUME}" "the T7's build volume"
  else
    echo "  the T7's build volume: not mounted (${BUILD_VOLUME})"
  fi
  echo
  echo "Longroad archives on the Mac, newest first (at most 4):"
  archives_lines
  echo
  if [ -n "${STEP_DIR}" ] && [ -d "${STEP_DIR}" ]; then
    echo "This step's folder, ${STEP_DIR}:"
    step_dir_lines "${STEP_DIR}"
  fi
  echo "The log root, ${LOG_ROOT}, newest first (at most 10):"
  logs_lines
  echo
  echo "Generated by tools/mac-report.sh: an empty commit on the remote branch's head; the Mac's checkout was not touched."
  echo "It shows what the Mac held when it was made. An upload is on record only where a line above shows one."
} >"${WORK}/raw" 2>/dev/null
# A log's tail can hold bytes that are not text (a NUL, which git refuses in a message; a colour code; a carriage return): the
# control bytes go, tabs and line ends stay. Both commands read bytes (LC_ALL=C), so a byte that is not UTF-8 stops neither:
# the patterns are ASCII, and every other byte passes as it is.
if ! LC_ALL=C tr -d '\000-\010\013-\037\177' <"${WORK}/raw" 2>/dev/null | LC_ALL=C sed -E -f "${WORK}/redact.sed" >"${WORK}/message" 2>/dev/null \
  || [ ! -s "${WORK}/message" ]; then
  not_reported "报告没写成 (the report could not be written)"
fi
# Kept beside the step's own logs too.
if [ -n "${STEP_DIR}" ] && [ -d "${STEP_DIR}" ]; then
  cp "${WORK}/message" "${STEP_DIR}/mac-report.txt" 2>/dev/null || true
fi
if [ "${PRINT_ONLY}" = 1 ]; then
  cat "${WORK}/message"
  exit 0
fi

# ---- The commit, on the remote's head, and its push -----------------------------------------------------------------------
PUSHED=""
attempt=1
while [ "${attempt}" -le 3 ]; do
  if [ "${attempt}" -gt 1 ]; then
    sleep 3
    REMOTE_SHA=$(remote_head || true)
  fi
  attempt=$((attempt + 1))
  [ -n "${REMOTE_SHA}" ] || continue
  TREE=$(git rev-parse --verify -q "${REMOTE_SHA}^{tree}") || continue
  COMMIT=$(git commit-tree "${TREE}" -p "${REMOTE_SHA}" -F "${WORK}/message" 2>/dev/null) || continue
  if git "${GIT_NET[@]}" push -q origin "${COMMIT}:refs/heads/${BRANCH}" >/dev/null 2>&1; then
    PUSHED=${COMMIT}
    break
  fi
done
if [ -z "${PUSHED}" ]; then
  not_reported "推了三次都没推上去（网络、登录，或 git 的 user.name / user.email 没设）(the push failed three times)"
fi
echo "== 这一步的结果已自动报到分支上，不用贴终端。回云端会话说一声就行。"
echo "   (mac-report: ${STEP} reported to ${BRANCH} as $(git rev-parse --short "${PUSHED}"))"
exit 0
}
