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
# It writes the Mac's state into the message of one commit and pushes it to the work branch:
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
# With it go the pictures and tables the step left to be looked at (<the step's log folder>/evidence/; 28 December 2026: a check
# that failed on a picture said so in numbers, and nobody but Roger could open the picture): under
# docs/ui-screenshots/<that folder's name>/, at most EVIDENCE_FILES of EVIDENCE_BYTES in all, .png, .jpg, .txt and .json, the
# texts with the same things taken out as the message. Without them the commit is empty.
#
# The commit is made on the remote branch's head with git's plumbing (commit-tree, then a push of that commit). The Mac's
# checkout, its index and its local branch are never touched: a report cannot dirty the tree an archive is built from, cannot
# conflict, and leaves nothing behind when its push fails (it is tried three times at most). The local branch is then one
# commit behind the remote. The next `git pull --rebase` brings it level (every command given to Roger starts with one), and a
# round that pushes its result over a report rebases once, as it does over a push from the cloud.
#
# Nothing secret goes into the message. The team ID (the environment, ~/.config/longroad/asc.env, the signing certificate, as
# tools/testflight-upload.sh finds it) and the App Store Connect key and issuer IDs (the environment, that file,
# LONGROAD_REPORT_REDACT), signing identities, e-mail addresses and the home folder's name are taken out of every line; in a
# distribution record, the value of a key that names a person, an account, a team or a signing item is not shown; the key
# files are never read; git's own error text, which can hold a remote's address, is never put into a report.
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
# When the report cannot be pushed (the remote cannot be asked, or refuses, or the login may not push), it is printed on the
#   terminal instead, between two rules, with the same things taken out: one paste hands it over. The last lines say why. The
#   kind of the failure is read from git's words, which are not shown (for a kind this script does not know: its first two
#   lines, with every address taken out). When the IDs cannot be taken out, nothing of the report is shown or pushed. A
#   script that stops by itself (a mistake in it that `set -u` catches, a signal) says what it was doing and keeps bash's
#   exit status.
# What the Mac's tools write to their error stream while the report is gathered is a part of the report ("What the Mac's
#   tools complained of"): a tool of macOS that does not behave as Linux's shows there by itself.
# The whole script is wrapped in { ... }: bash reads it to the end before running it. So it can be read from a pipe (the
# second usage line) while its commands' input is closed, and a pull that changes this file cannot make it run half old and
# half new lines.
{
set -u
# Every tool below reads bytes and speaks English, whatever the Mac's language is. In a UTF-8 locale macOS's cut, sed and tr
# stop at a line that is not UTF-8 ("Illegal byte sequence"), and a build's log can hold one; git's words are read for the
# kind of a failure (why_git_failed).
export LC_ALL=C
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

EVIDENCE_FILES=24
EVIDENCE_BYTES=4000000
SAID=0             # 1 once the script has said whether the report went
STAGE="starting"   # what the script is doing, for a stop it did not plan
WRITING=0          # 1 while the report is written: its errors go to a file then, and the terminal's are kept as number 3
WORK=""
REDACT_WORDS=""

# Why no report could be made or pushed, for Roger. When the report itself was written, it is printed first, between two
# rules: one paste of those lines hands over what the push would have (it holds what a pushed report holds, no more).
not_reported() {
  SAID=1
  if [ -n "${WORK}" ] && [ -s "${WORK}/message" ]; then
    {
      echo "---------- mac-report: the report that could not be pushed ----------"
      sed 's/^/  | /' "${WORK}/message"
      echo "---------- mac-report: end of the report ----------"
      echo "== 这一步的结果没能自动报到分支上：$*"
      echo "   报告就在上面两条横线之间：请把那一段贴到云端会话。"
      echo "   (mac-report: nothing was pushed. Please paste the lines between the two rules above to the cloud session.)"
    } >&2
  else
    {
      echo "== 这一步的结果没能自动报到分支上：$*"
      echo "   请把终端最后一屏贴到云端会话。"
      echo "   (mac-report: nothing was pushed. Please paste the terminal's last screen to the cloud session.)"
    } >&2
  fi
  exit 0
}

# The words of the list further down (the team, the key and issuer IDs) and the home folder's name, taken out of a line with
# the shell alone: for the few lines of a tool's own complaint that are shown on the terminal, where sed or its patterns may be
# what failed.
scrubbed() {
  local line word tilde='~'
  while IFS= read -r line || [ -n "${line}" ]; do
    [ -z "${HOME:-}" ] || line=${line//"${HOME}"/${tilde}}
    set -f
    for word in ${REDACT_WORDS}; do
      line=${line//"${word}"/<removed>}
    done
    set +f
    printf '%s\n' "${line}"
  done
}

# The script's way out. When it ends without having said whether the report went (a mistake in it that `set -u` stops, a
# signal), it says so: what it was doing, and the last complaints of that step, where bash's own words name the line.
# A signal that ends the script while the report is written leaves the error stream on that part's file: the terminal's own
# is taken back first.
ending() {
  local status=$?
  if [ "${SAID}" = 0 ]; then
    [ "${WRITING}" = 0 ] || exec 2>&3
    {
      echo "== 这一步的结果没能自动报到分支上：报告脚本自己中途停了 (mac-report stopped while ${STAGE}, exit status ${status})"
      if [ -n "${WORK}" ] && [ -s "${WORK}/complaints" ]; then
        tail -n 4 "${WORK}/complaints" 2>/dev/null | cut -c1-300 | scrubbed | sed 's/^/   | /'
      fi
      echo "   请把这几行贴到云端会话。"
      echo "   (mac-report: nothing was pushed. Please paste these lines to the cloud session.)"
    } >&2
  fi
  [ -z "${WORK}" ] || rm -rf "${WORK}"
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
trap ending EXIT
STAGE="reading the checkout"

# Git asks nothing at the terminal (a report runs at the end of an unattended step) and gives up on a stalled transfer.
export GIT_TERMINAL_PROMPT=0
GIT_NET=(-c http.lowSpeedLimit=1000 -c http.lowSpeedTime=30)
# A remote reached over ssh asks for a passphrase at the terminal itself, past git: in batch mode it fails instead of waiting,
# and a report that waited would keep its step, and the build lock, alive. Left alone when the Mac names its own ssh command.
if [ -z "${GIT_SSH_COMMAND:-}" ] && [ -z "${GIT_SSH:-}" ] && [ -z "$(git config --get core.sshCommand 2>/dev/null || true)" ]; then
  export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=20"
fi

# What git said when its last fetch, commit or push failed. Its words are never shown as they are (they can hold the remote's
# address, and an address can hold a password): they are read for the kind of the failure, which the last lines name so that
# Roger can act on it without a round trip.
GIT_ERROR="${WORK}/git-error"
git_said() {
  grep -q -E "$1" "${GIT_ERROR}" 2>/dev/null
}
# A wrong login is asked first: git says "unable to access" of that one too.
git_failure_kind() {
  if git_said 'Authentication failed|could not read (Username|Password)|terminal prompts disabled|Permission denied \(publickey|Permission to .* denied|Invalid username or (password|token)|Bad credentials|returned error: 40[13]'; then
    echo login
  elif git_said "[Cc]ouldn't find remote ref"; then
    echo no-branch
  elif git_said 'protected branch|GH0[0-9][0-9]|hook declined|push declined'; then
    echo refused
  elif git_said 'non-fast-forward|fetch first|cannot lock ref|stale info|\[rejected\]'; then
    echo moved
  elif git_said 'Could not resolve host|Failed to connect|Connection (timed out|refused|reset)|Network is unreachable|timed out|early EOF|RPC failed|returned error: [45][0-9][0-9]|SSL|TLS|ssh: connect to host|unexpected disconnect|hung up unexpectedly|transfer closed|Empty reply|Recv failure|unable to access'; then
    echo network
  elif git_said 'tell me who you are|empty ident|auto-detect email|no email was given'; then
    echo identity
  elif git_said 'does not appear to be a git repository|[Rr]epository .*not found'; then
    echo no-repository
  else
    echo unknown
  fi
}
# For a failure of no known kind: git's first two lines, cut, with every address taken out.
git_error_shown() {
  local shown
  shown=$(head -2 "${GIT_ERROR}" 2>/dev/null | cut -c1-200 \
    | sed -E -e 's#[A-Za-z][A-Za-z0-9+.-]*://[^[:space:]]*#<address>#g' -e 's#[^[:space:]]*@[^[:space:]]*#<address>#g' \
    | scrubbed | paste -s -d ' ' -)
  [ -z "${shown}" ] || printf '%s' "; its first words, with every address taken out: ${shown}"
}
# The kind in Roger's words and in English, with the fix of its cause where there is one. What Roger is asked to do is the
# same whatever the kind (not_reported: paste the report): "run it again" would mean a whole archive after some steps.
why_git_failed() {
  case "$(git_failure_kind)" in
    login) echo "这台 Mac 上 git 现在登录的 GitHub 账号推不了这个仓库。多半是 gh 切到了别的账号，修法：gh auth switch --user Roger1of1 (git: a login failure)" ;;
    no-branch) echo "远端没有这个分支 (git: no such branch on the remote)" ;;
    refused) echo "远端拒收了这次推送：分支保护、仓库规则或钩子 (git: the remote refused the push)" ;;
    moved) echo "这几秒里分支连着被别人推过，每次都没抢上 (git: the branch moved each time)" ;;
    network) echo "连不上 GitHub，像是网络的问题 (git: a network failure)" ;;
    identity) echo "git 的 user.name / user.email 没设 (git: no committer identity)" ;;
    no-repository) echo "origin 的地址不对，或这个账号看不到仓库 (git: no such repository)" ;;
    *) echo "git 没说出这个脚本认得的原因 (git: a failure of a kind this script does not know$(git_error_shown))" ;;
  esac
}

# The remote branch's head, fetched into the remote-tracking ref: the report's parent. Empty when the remote cannot be reached.
remote_head() {
  git "${GIT_NET[@]}" fetch -q origin "+refs/heads/${BRANCH}:refs/remotes/origin/${BRANCH}" >/dev/null 2>"${GIT_ERROR}" || return 1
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
  STAGE="asking the remote"
  REMOTE_SHA=$(remote_head || true)
  # A network that was asleep at the end of a long step: once more. A failure of any other kind would only repeat itself.
  if [ -z "${REMOTE_SHA}" ] && [ "$(git_failure_kind)" = network ]; then
    sleep 3
    REMOTE_SHA=$(remote_head || true)
  fi
  if [ -n "${REMOTE_SHA}" ]; then
    AHEAD=$(git rev-list --count "${REMOTE_SHA}..HEAD" 2>/dev/null || echo "?")
    BEHIND=$(git rev-list --count "HEAD..${REMOTE_SHA}" 2>/dev/null || echo "?")
    REMOTE_LINE="origin/${BRANCH} is at $(git rev-parse --short "${REMOTE_SHA}"): this checkout is ${AHEAD} ahead and ${BEHIND} behind"
  else
    # The report is written all the same and printed on the terminal (not_reported, after the IDs are taken out).
    REMOTE_LINE="origin/${BRANCH} could not be asked (the fetch failed): how this checkout stands to it is not known"
  fi
fi
STAGE="gathering the Mac's state"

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
  lines=$(grep -a -E '^widget-sim-check: (VERDICT|CHECK (PASSED|FAILED)|FAILED)' "$1/run.log" | tail -10 | cut -c1-1000)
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
    line=$(grep -a -E '\*\* ARCHIVE (SUCCEEDED|FAILED) \*\*' "$1/archive.log" | tail -1)
    echo "    archive.log: ${line:-neither ARCHIVE SUCCEEDED nor ARCHIVE FAILED (a build that is running, or one that was stopped)}"
    grep -a -E 'error:' "$1/archive.log" | sort -u | head -8 | cut -c1-300 | sed 's/^/      /'
  else
    echo "    no archive.log: the script stopped before xcodebuild archive"
  fi
  if [ -f "$1/release-harness.log" ]; then
    grep -a -E '^(FAIL |Release harness:)' "$1/release-harness.log" | head -12 | cut -c1-300 | sed 's/^/    /'
  fi
  if [ -f "$1/export.log" ]; then
    grep -a -E 'EXPORT (SUCCEEDED|FAILED)|Upload succeeded|error:' "$1/export.log" | tail -4 | cut -c1-300 | sed 's/^/    export.log: /'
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
STAGE="listing what is taken out of every line"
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
    REDACT_WORDS="${REDACT_WORDS} ${word}"
  done
  set +f
} >"${WORK}/redact.sed"

# ---- What there is to look at ---------------------------------------------------------------------------------------------
# The names of the files of <the step's log folder>/evidence/ that go with the report, one a line, in order, as far as the limits
# go. A name with anything in it but letters, digits, ".", "-" and "_" does not go, and neither does a file of another kind.
evidence_names() {
  local file name bytes count=0 total=0
  [ -n "${STEP_DIR}" ] && [ -d "${STEP_DIR}/evidence" ] || return 0
  case "$(basename "${STEP_DIR}")" in '' | .* | *[!A-Za-z0-9._-]*) return 0 ;; esac
  for file in "${STEP_DIR}/evidence"/*; do
    [ -f "${file}" ] && [ ! -L "${file}" ] || continue
    name=${file##*/}
    case "${name}" in *[!A-Za-z0-9._-]*) continue ;; *.png | *.jpg | *.txt | *.json) ;; *) continue ;; esac
    bytes=$(wc -c <"${file}" | tr -d ' ')
    [ "${count}" -lt "${EVIDENCE_FILES}" ] && [ $((total + bytes)) -le "${EVIDENCE_BYTES}" ] || continue
    count=$((count + 1))
    total=$((total + bytes))
    echo "${name}"
  done
}
# The tree $1 with those files in it; $1 itself when there are none, or when they cannot be added: the report goes all the same.
with_the_evidence() {
  local index="${WORK}/index" name file blob
  if [ -z "${EVIDENCE}" ]; then echo "$1"; return; fi
  rm -f "${index}"
  if GIT_INDEX_FILE="${index}" git read-tree "$1" 2>/dev/null; then
    while IFS= read -r name; do
      file="${STEP_DIR}/evidence/${name}"
      case "${name}" in
        *.txt | *.json)
          LC_ALL=C tr -d '\000-\010\013-\037\177' <"${file}" | LC_ALL=C sed -E -f "${WORK}/redact.sed" >"${WORK}/evidence" || continue
          file="${WORK}/evidence"
          ;;
      esac
      blob=$(git hash-object -w --no-filters "${file}" 2>/dev/null) || continue
      GIT_INDEX_FILE="${index}" git update-index --add \
        --cacheinfo "100644,${blob},docs/ui-screenshots/$(basename "${STEP_DIR}")/${name}" 2>/dev/null || continue
    done <<<"${EVIDENCE}"
    GIT_INDEX_FILE="${index}" git write-tree 2>/dev/null && return
  fi
  echo "$1"
}
EVIDENCE=$(evidence_names)

# ---- The message ----------------------------------------------------------------------------------------------------------
STAGE="gathering the Mac's state"
# The month in English whatever the Mac's language is (the report is read in English).
NOW_LOCAL=$(LC_ALL=C date '+%H:%M:%S %Z on %e %B %Y' | sed 's/  */ /g')
NOW_UTC=$(date -u '+%Y-%m-%d %H:%M UTC')
if [ "${STEP}" = status ]; then
  TITLE="docs(progress): Mac status report (${BRANCH:-no branch} at ${HEAD_SHA})"
else
  TITLE="docs(progress): Mac step report: ${STEP}, exit status ${STATUS} (${BRANCH:-no branch} at ${HEAD_SHA})"
fi
# The terminal's error stream under a number of its own while the report is written (ending). Only then: a helper that git
# or ssh leaves running must not hold it open, and the fetch and the push run without it.
exec 3>&2
WRITING=1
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
} >"${WORK}/raw" 2>"${WORK}/complaints"
WRITING=0
exec 3>&-
# What the Mac's tools said to their error stream above. There is usually nothing; a line here names a tool that does not
# work on this Mac as this script takes it to (written and tested on Linux), so the first report shows it by itself.
{
  if [ -s "${WORK}/complaints" ]; then
    echo
    echo "What the Mac's tools complained of while this was gathered (at most 8 lines; usually there is none):"
    head -8 "${WORK}/complaints" | cut -c1-300 | sed 's/^/  /'
  fi
  echo
  if [ -n "${EVIDENCE}" ]; then
    echo "To look at: docs/ui-screenshots/$(basename "${STEP_DIR}")/ in this commit ($(grep -c . <<<"${EVIDENCE}") file(s) the step left)."
    echo "Generated by tools/mac-report.sh: a commit on the remote branch's head; the Mac's checkout was not touched."
  else
    echo "Generated by tools/mac-report.sh: an empty commit on the remote branch's head; the Mac's checkout was not touched."
  fi
  echo "It shows what the Mac held when it was made. An upload is on record only where a line above shows one."
} >>"${WORK}/raw" 2>/dev/null
# A log's tail can hold bytes that are not text (a NUL, which git refuses in a message; a colour code; a carriage return): the
# control bytes go, tabs and line ends stay. Both commands read bytes (LC_ALL=C), so a byte that is not UTF-8 stops neither:
# the patterns are ASCII, and every other byte passes as it is.
# When either command fails, nothing of the report is shown or pushed: what is shown is the command's own complaint, which
# names the pattern's line and not its words.
STAGE="taking the IDs out"
if ! LC_ALL=C tr -d '\000-\010\013-\037\177' <"${WORK}/raw" 2>"${WORK}/redact-error" \
  | LC_ALL=C sed -E -f "${WORK}/redact.sed" >"${WORK}/message" 2>>"${WORK}/redact-error" \
  || [ ! -s "${WORK}/message" ]; then
  rm -f "${WORK}/message"
  not_reported "报告没写成，去掉各种 ID 的那一步出了错 (the report could not be written: $(head -2 "${WORK}/redact-error" 2>/dev/null \
    | cut -c1-200 | scrubbed | paste -s -d ' ' -))"
fi
# Kept beside the step's own logs too.
if [ -n "${STEP_DIR}" ] && [ -d "${STEP_DIR}" ]; then
  cp "${WORK}/message" "${STEP_DIR}/mac-report.txt" 2>/dev/null || true
fi
if [ "${PRINT_ONLY}" = 1 ]; then
  SAID=1
  cat "${WORK}/message"
  exit 0
fi
# The remote could not be asked: there is no head to put the report on. It is printed (not_reported), with the kind of failure.
[ -n "${REMOTE_SHA}" ] || not_reported "连不上 origin 的 ${BRANCH}：$(why_git_failed)"

# ---- The commit, on the remote's head, and its push -----------------------------------------------------------------------
# Three tries at most: the branch can move between the fetch and the push (the cloud pushes too), and a network can come back.
STAGE="pushing the report"
PUSHED=""
tries=0
while [ "${tries}" -lt 3 ]; do
  if [ "${tries}" -gt 0 ]; then
    # A failure that a second try cannot change ends the tries: Roger hears of it ten seconds sooner.
    case "$(git_failure_kind)" in
      login | identity | refused | no-branch | no-repository) break ;;
    esac
    sleep 3
    REMOTE_SHA=$(remote_head || true)
  fi
  tries=$((tries + 1))
  [ -n "${REMOTE_SHA}" ] || continue
  TREE=$(git rev-parse --verify -q "${REMOTE_SHA}^{tree}") || continue
  TREE=$(with_the_evidence "${TREE}")
  COMMIT=$(git commit-tree "${TREE}" -p "${REMOTE_SHA}" -F "${WORK}/message" 2>"${GIT_ERROR}") || continue
  if git "${GIT_NET[@]}" push -q origin "${COMMIT}:refs/heads/${BRANCH}" >/dev/null 2>"${GIT_ERROR}"; then
    PUSHED=${COMMIT}
    break
  fi
done
if [ -z "${PUSHED}" ]; then
  not_reported "没推上去，试了 ${tries} 次：$(why_git_failed)"
fi
SAID=1
echo "== 这一步的结果已自动报到分支上，不用贴终端。回云端会话说一声就行。"
echo "   (mac-report: ${STEP} reported to ${BRANCH} as $(git rev-parse --short "${PUSHED}"))"
exit 0
}
