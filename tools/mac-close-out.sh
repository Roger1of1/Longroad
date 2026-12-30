#!/usr/bin/env bash
# Validation on Roger's Mac (GitHub's hosted macOS runners have been unavailable since 2 October 2026, docs/progress.md B6):
#   1. pull the work branch;
#   2. compile first (since 8 November 2026): the package with its tests (`swift build --build-tests`) and the app scheme for the
#      iOS Simulator (Debug). `swift test` builds for macOS, so it cannot see an API the iOS SDK rejects (the Mac round on
#      e9de0a20 lost 40 minutes to one such line); a failure stops the round here, with the errors in the result commit;
#   3. swift test --no-parallel (--slow: the full suite); a run that crashes or never prints its summary is triaged
#      (tools/swift-test-triage.sh): the test in flight, the crash report, and every test target re-run in its own process;
#      then the Python tools' own tests (tools/linux-check/python-tests.sh, since 20 November 2026);
#   4. optional: the shipping builds and the release harness check (--with-app, or --ui-tests / --full-audit, which imply it:
#      a round without one of them builds Debug alone, and its result says so), the UI tests and the screenshot tour on a
#      simulator;
#   5. optional: the final replay --final in four parts (sections 37 / 37h / 37a / 37ah);
#   6. commit the results (docs/replay-results.md, docs/ui-screenshots/) and push them to the work branch, with the summary,
#      the failing lines, compile errors and warnings in the commit message. A cloud session reads it to fix failures, compare
#      with the Linux previews and merge into main (with Roger's approval).
# A round that stops before that push (the build lock, the T7's volume, the Swift version, a checkout that is not clean, the
# pull, the disk's room, a command that fails, ^C) leaves a report on the branch instead, since 19 December 2026: how far it got
# and the Mac's state, as an empty commit (tools/mac-report.sh). Until then such a stop left nothing, and the cloud session
# waited for a result that never came. LONGROAD_NO_REPORT=1 turns the report off.
#
# Usage (at the repository root): tools/mac-close-out.sh [--compile-only] [--with-app] [--ui-tests] [--full-audit] [--skip-tests] [--skip-replay] [--slow]
#   [--long-runs]
#   --compile-only compile and stop, about 10 minutes, for a quick check before a full round or before merging a lane: the
#                  package with its tests, the app and widget for the iOS Simulator in Debug and Release (zero warnings), the
#                  release harness check on Release; no test runs, no replay. Its result commit is titled "Mac compile check"
#   --with-app     also build the app and widget (needs xcodegen from Homebrew) in Release, Internal and Beta; the warning counts go
#                  into the commit message (the bar is zero). Then tools/check-release-harness.sh --no-build checks the Release,
#                  Internal and Beta products those builds left (no DEBUG harness in any shipping variant; every bundle's privacy
#                  manifest declares the required-reason APIs its executable references; every one carries what the scene Home and the
#                  moving widget draw from); its summary and findings go into the commit message
#   --slow         swift test runs the full suite (DV_SLOW_TESTS=1, the full versions behind .slowGate too; needed before a merge
#                  into main, README "Tests")
#   --ui-tests     also run the XCUITests on a simulator (LongroadUITests; implies --with-app), on an iPhone 17 Pro or else the first
#                  available iPhone simulator; skipped when the Debug app build failed. With the screenshot tour (en, zh-Hans x light x
#                  default size, plus the stations pinned to dark and a few English dark shots, about 144; the full matrix with
#                  TEST_RUNNER_DV_SCREENSHOT_TOUR_FULL=1) and the accessibility audit. The shots are exported to the round's log
#                  folder (screenshots/) and brought back, scaled down, to docs/ui-screenshots/ (with the audit's text evidence:
#                  `audit_*_tree`, `audit_*_clipcheck` and `audit_lab`); the audit lab's `[audit-lab]` lines and the audit's
#                  `[clip-check]` lines go into the commit message in sections of their own. Then UITests/NotebookFitTests
#                  once more on an iPhone 17 Pro Max at its own width, with its pictures (`fit_*`; 30 November 2026). Each
#                  simulator's status bar is pinned at 9:41 for its pass, and a new picture that shows the same as the committed
#                  one (within rendering noise) gets the committed bytes back (tools/screenshot-diff, 6 December 2026), so a
#                  round adds to the history only the pictures that changed; those are listed in the commit message. A test
#                  that is red for nothing but the simulator not having started the app in time runs once more, alone, after its
#                  pass (tools/ui-again, 30 December 2026); what comes out then counts, and the summary names it
#   --full-audit   Roger's full check ("全员检查"; implies --ui-tests): the UI tests also run the 18 accessibility audits added
#                  on 8 November 2026 (UITests/AccessibilityAuditTests.swift, "The screens the tour reached without an audit",
#                  about 10 more minutes), by exporting TEST_RUNNER_DV_FULL_AUDIT=1. Without it they are skipped, each with its
#                  reason; Roger, 9 November 2026: "检查不用多检查，就是等我说全员检查的时候再去". The same flag runs
#                  UITests/NotebookFitTests.swift in Chinese on every Notebook page too (30 November 2026; English everywhere
#                  and Chinese on the hub and "You, today" in every UI round)
#   --skip-tests   no swift test (and no package compile step); --skip-replay: no final replay
#   --long-runs    also the two runs that a change of the experiment or of the sleep regularity needs once from this Mac, about 25
#                  minutes (28 December 2026): the experiment's simulations at full size (AttritionNullSimulationTests with
#                  DV_EXPERIMENT_MC_FULL=1, 1,000 sequences), their tables in the result commit, and the sleep-regularity
#                  replays (--sri-only, full and holdout) held against docs/replay-results.md, which stays as it is
#   LONGROAD_BRANCH: the branch to validate (default: the branch checked out on this Mac). `main` is refused: a round
#                  pushes a result commit to the branch it validates, and nothing goes to `main` without Roger's approval.
#   LONGROAD_UI_ONLY: space-separated UI test classes or `Class/testMethod`s to run instead of the whole LongroadUITests suite (a
#                  re-check of the tests a small fix can reach, after a full round); the screenshots it brings back are added to
#                  docs/ui-screenshots/ instead of replacing the last full round's set, and the summary names the subset. Such a
#                  re-check builds Debug alone (28 December 2026): the whole round after it builds the shipping variants.
#   LONGROAD_LOG_ROOT: where the rounds' log folders go (default "/Volumes/Longroad Build/close-out-logs" when Roger's T7
#                  build-cache volume is mounted or can be mounted, else ~/longroad-close-out-logs). Each round writes
#                  <root>/<date>-<time>-<commit>/ and the newest 5 rounds are kept (older rounds' .xcresult bundles are removed
#                  first); /tmp/longroad-close-out links to the newest when nothing else is there. The logs live outside /tmp
#                  because /tmp was emptied before the crash of 7 November 2026 could be read.
#   LONGROAD_MIN_FREE_MB: the room the round needs on the Mac's own disk (default 6144); with less, tools/mac-disk-room.sh
#                  clears the regenerable caches and, if that is not enough, the round stops before it builds anything.
#   LONGROAD_BUILD_LOCK: the lock that keeps one Longroad build at a time on this Mac (tools/mac-build-lock.sh, default
#                  /tmp/longroad-mac-build.lock; 27 November 2026). The round takes it before it pulls, and stops at once, naming
#                  the other, while another round, widget check or archive is running.
#   LONGROAD_DERIVED_DATA: the round's own DerivedData folder for every xcodebuild build and test (default
#                  "/Volumes/Longroad Build/DerivedData-LongroadCloseOut" when that volume is mounted or can be mounted, else
#                  ~/Library/Developer/Xcode/DerivedData-LongroadCloseOut; kept between rounds, so builds stay incremental, and
#                  safe to delete at any time). Not Xcode's default folder: with Xcode.app open on the project, its own builds and
#                  indexing share that folder's build database, and the rounds on adb2cab3 and aad3dcd8 (9 November 2026) stopped on
#                  "build.db … database is locked" and on stale SDK stat caches.
#   LONGROAD_BUILD_VOLUME: the T7's build cache volume (default "/Volumes/Longroad Build"; its image is LONGROAD_BUILD_IMAGE,
#                  tools/mac-build-volume.sh). Right after the build lock, before the pull, the round has it mounted and
#                  readable: it mounts the image when the T7 is connected, and repairs a dead mount, left when the T7 drops off
#                  and comes back (28 November 2026: the round died on mkdir with "Input/output error"). When the volume cannot
#                  be had, a round whose LONGROAD_DERIVED_DATA, LONGROAD_LOG_ROOT or LONGROAD_SWIFT_SCRATCH points into it
#                  stops there, having pulled and built nothing; otherwise it builds on the Mac's own disk.
# Requires macOS and Xcode 26 or later (Swift 6.2+). The fast suite takes about 5 minutes, the full suite about 15, the compile
# step about 5 to 8, and the four replay parts about 30-40 minutes on a 10-core Mac.
# Writes only docs/replay-results.md, docs/ui-screenshots/, the package's build folder (on the T7 when its volume is mounted,
# LONGROAD_SWIFT_SCRATCH, else .build/) and the log folder. The reports and screenshots hold synthetic
# data only, never personal health data.
# The whole script is wrapped in { ... }: bash reads it to the end before running it, so a `git pull` below that changes this file
# cannot make it read half old and half new lines. When the checkout or pull did change this file, the script runs the new copy
# once (LONGROAD_CLOSE_OUT_REEXEC guards the loop), so a round always runs the branch's own script and not the copy it read before
# the pull.
# Variables are written ${VAR}: the bash 3.2 that macOS ships would read a full-width character right after $VAR as part of the
# name. Written for that bash (no associative arrays, no empty-array expansion under `set -u`).
{
set -euo pipefail

# A round that stops before its result is pushed says so on the branch (tools/mac-report.sh, 19 December 2026; the header
# above), from its first line on: an argument it does not know is such a stop too. STAGE is where the round is, in words; the
# report never changes the round's exit status. `exec` (the copy run after a pull) does not run this trap.
STAGE="at its start"
RESULT_PUSHED=0
report_a_stop() {
  local status=$?
  trap - EXIT
  if [ "${RESULT_PUSHED}" != 1 ] && [ -f tools/mac-report.sh ] && [ "$(uname -s)" = Darwin ]; then
    case "${status}" in
      129) STAGE="${STAGE} (the terminal was closed)" ;;
      130) STAGE="${STAGE} (stopped with ^C)" ;;
      143) STAGE="${STAGE} (terminated)" ;;
    esac
    bash tools/mac-report.sh mac-close-out "${status}" "the round stopped before its result was pushed, ${STAGE}" "${LOG_DIR:-}" || true
  fi
  exit "${status}"
}
trap report_a_stop EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

BRANCH=${LONGROAD_BRANCH:-$(git symbolic-ref --quiet --short HEAD || true)}
STAGE="at its start: this Mac is on '${BRANCH:-a detached head}', and a round needs a work branch"
if [ -z "${BRANCH}" ] || [ "${BRANCH}" = main ]; then
  echo "Name the work branch to validate, for example: LONGROAD_BRANCH=claude/<branch> tools/mac-close-out.sh …" >&2
  echo "(this Mac is on '${BRANCH:-a detached HEAD}'; a round pushes its result commit to the branch, never to main)" >&2
  exit 2
fi
STAGE="at its start: reading its arguments"
SCRIPT_PATH="tools/mac-close-out.sh"
WITH_APP=0
RUN_UI_TESTS=0
RUN_TESTS=1
RUN_REPLAY=1
SLOW_TESTS=0
COMPILE_ONLY=0
LONG_RUNS=0
TESTS_SKIPPED=0
# Roger's full check (--full-audit, or TEST_RUNNER_DV_FULL_AUDIT=1 set by hand).
FULL_AUDIT=0
[ "${TEST_RUNNER_DV_FULL_AUDIT:-}" != 1 ] || FULL_AUDIT=1
for arg in "$@"; do
  case "${arg}" in
    --compile-only) COMPILE_ONLY=1 ;;
    --with-app) WITH_APP=1 ;;
    --ui-tests) WITH_APP=1; RUN_UI_TESTS=1 ;;
    --full-audit) WITH_APP=1; RUN_UI_TESTS=1; FULL_AUDIT=1 ;;
    --skip-tests) RUN_TESTS=0; TESTS_SKIPPED=1 ;;
    --skip-replay) RUN_REPLAY=0 ;;
    --slow) SLOW_TESTS=1 ;;
    --long-runs) LONG_RUNS=1 ;;
    *)
      echo "不认识的参数（unknown argument）：${arg}" >&2
      STAGE="at its start: an argument it does not know (${arg})"
      exit 2
      ;;
  esac
done
if [ "${COMPILE_ONLY}" = 1 ]; then
  # Compiles only; the other switches have nothing to run.
  WITH_APP=0
  RUN_UI_TESTS=0
  FULL_AUDIT=0
  RUN_TESTS=0
  RUN_REPLAY=0
  SLOW_TESTS=0
  LONG_RUNS=0
fi

if [ "$(uname -s)" != "Darwin" ]; then
  echo "这个脚本要在 Mac 上跑（现在是 $(uname -s)）。" >&2
  exit 1
fi
STAGE="at its start: the repository's root was not found"
cd "$(git rev-parse --show-toplevel)"
STAGE="before the build lock"
# The Mac fully awake until the round ends (tools/mac-stay-awake.sh, 30 November 2026): a round started while the Mac slept ran
# in a dark wake and kept falling asleep. The copy run after a pull (`exec`, the same PID) is already held.
if [ -z "${LONGROAD_CLOSE_OUT_REEXEC:-}" ]; then
  bash tools/mac-stay-awake.sh mac-close-out "$$" || true
fi
# One Longroad build at a time on this Mac (tools/mac-build-lock.sh, 27 November 2026): taken before the pull, so a second round
# neither moves the checkout nor shares the build cache under a first one. The copy run after a pull (`exec`, the same PID)
# finds the lock already its own.
STAGE="at the build lock: another round, widget check or archive is running on this Mac"
bash tools/mac-build-lock.sh mac-close-out "$$" || exit 1
STAGE="at the T7's build volume, which cannot be used"
# The build cache on Roger's T7 (docs/working-with-roger.md, 18 November 2026), once the lock is held and before the pull:
# tools/mac-build-volume.sh mounts its image when the T7 is connected, and repairs a dead mount (28 November 2026). A variable
# that points into a volume that cannot be had stops the round here, not later on a mkdir.
BUILD_VOLUME=${LONGROAD_BUILD_VOLUME:-"/Volumes/Longroad Build"}
VOLUME_READY=0
if bash tools/mac-build-volume.sh mac-close-out; then
  VOLUME_READY=1
else
  NEEDS_VOLUME=""
  for wanted in "LONGROAD_DERIVED_DATA=${LONGROAD_DERIVED_DATA:-}" "LONGROAD_LOG_ROOT=${LONGROAD_LOG_ROOT:-}" \
    "LONGROAD_SWIFT_SCRATCH=${LONGROAD_SWIFT_SCRATCH:-}"; do
    case "${wanted#*=}" in
      "${BUILD_VOLUME}" | "${BUILD_VOLUME}"/*) NEEDS_VOLUME="${NEEDS_VOLUME} ${wanted%%=*}" ;;
    esac
  done
  if [ -n "${NEEDS_VOLUME}" ]; then
    echo "这一轮没有开始：${NEEDS_VOLUME# } 指向 T7 上的编译缓存，可它现在用不了（原因在上面）。" >&2
    echo "  (the round did not start; nothing was pulled or built. Pointing into ${BUILD_VOLUME}, which cannot be used" >&2
    echo "  now:${NEEDS_VOLUME}. The lines above say why.)" >&2
    exit 1
  fi
fi
STAGE="at the Swift version check"
SCRIPT_HASH=$(git hash-object "${SCRIPT_PATH}")
# Command output is captured before it is matched: under pipefail, `grep -q` stops reading at the first match and the writer's
# SIGPIPE fails the whole pipeline, so `producer | grep -q` can read as "no match".
SWIFT_VERSION=$(swift --version 2>&1 || true)
if ! grep -qE 'Swift version 6\.([2-9]|[1-9][0-9])' <<<"${SWIFT_VERSION}"; then
  echo "要 Swift 6.2 以上（Xcode 26）；现在是：" >&2
  swift --version >&2 || true
  echo "装好 Xcode 26 后：sudo xcode-select -s /Applications/Xcode.app" >&2
  exit 1
fi
STAGE="at the clean-checkout check: the checkout has uncommitted changes"
if [ -n "$(git status --porcelain)" ]; then
  echo "工作区有未提交的改动，先提交或 stash 再跑：" >&2
  git status --short >&2
  exit 1
fi

STAGE="at the pull of the work branch"
echo "== 拉工作分支 ${BRANCH}"
git fetch origin "${BRANCH}"
git checkout "${BRANCH}"
# A result commit from an earlier round whose push was refused stays on this Mac, and a fast-forward pull then stops on it
# ("divergent branches", 26 October 2026). Replay it on top of the remote and send it up before this round starts.
git pull --rebase origin "${BRANCH}"
if [ -n "$(git rev-list "origin/${BRANCH}..HEAD")" ]; then
  echo "== 推上一轮没推上去的结果"
  git push origin "${BRANCH}"
fi
if [ "$(git hash-object "${SCRIPT_PATH}")" != "${SCRIPT_HASH}" ] && [ -z "${LONGROAD_CLOSE_OUT_REEXEC:-}" ]; then
  echo "== ${SCRIPT_PATH} changed with this pull; running the branch's copy"
  LONGROAD_CLOSE_OUT_REEXEC=1 LONGROAD_BRANCH="${BRANCH}" exec bash "${SCRIPT_PATH}" "$@"
fi
STAGE="after the pull, before anything was built"
HEAD_SHA=$(git rev-parse --short HEAD)
XCODE_VERSION=$(xcodebuild -version 2>/dev/null | head -1 || true)
MAC_INFO="macOS $(sw_vers -productVersion) / ${XCODE_VERSION:-Xcode ?} / $(sysctl -n hw.ncpu) cores"
echo "== ${HEAD_SHA}，${MAC_INFO}"

# The build cache on Roger's T7 (docs/working-with-roger.md, 18 November 2026): the Mac's own disk is nearly full, so when
# LONGROAD_DERIVED_DATA or LONGROAD_LOG_ROOT is not set and the volume "Longroad Build" could be had (mounted and readable,
# above, before the pull), the round uses that volume. Variables set by hand always win.
if [ "${VOLUME_READY}" = 1 ]; then
  DEFAULT_LOG_ROOT="${BUILD_VOLUME}/close-out-logs"
  DEFAULT_DERIVED_DATA="${BUILD_VOLUME}/DerivedData-LongroadCloseOut"
else
  DEFAULT_LOG_ROOT="${HOME}/longroad-close-out-logs"
  DEFAULT_DERIVED_DATA="${HOME}/Library/Developer/Xcode/DerivedData-LongroadCloseOut"
  if [ -z "${LONGROAD_DERIVED_DATA:-}" ]; then
    echo "注意：没有找到 T7 的编译缓存（${BUILD_VOLUME}），这一轮的缓存会写在 Mac 自己的盘上。" >&2
  fi
fi
# The round's logs: a folder of its own under LONGROAD_LOG_ROOT, the newest 5 rounds kept.
LOG_ROOT=${LONGROAD_LOG_ROOT:-${DEFAULT_LOG_ROOT}}
DERIVED_DATA_DIR=${LONGROAD_DERIVED_DATA:-${DEFAULT_DERIVED_DATA}}
echo "== 编译缓存（DerivedData）：${DERIVED_DATA_DIR}"
# The package's own build folder (swift build, test and run) goes on the T7 too (25 November 2026): ~/Longroad/.build was the
# largest cache a round still left on the Mac's own disk (2.6 GB). LONGROAD_SWIFT_SCRATCH wins; without the volume, .build as before.
if [ -n "${LONGROAD_SWIFT_SCRATCH:-}" ]; then
  SWIFT_SCRATCH=${LONGROAD_SWIFT_SCRATCH}
elif [ "${VOLUME_READY}" = 1 ]; then
  SWIFT_SCRATCH="${BUILD_VOLUME}/SwiftPM-Longroad"
else
  SWIFT_SCRATCH=""
fi
SCRATCH_ARGS=()
if [ -n "${SWIFT_SCRATCH}" ]; then
  SCRATCH_ARGS=(--scratch-path "${SWIFT_SCRATCH}")
fi
echo "== swift 的编译文件（scratch path）：${SWIFT_SCRATCH:-.build}"
LOG_DIR="${LOG_ROOT}/$(date +%Y%m%d-%H%M%S)-${HEAD_SHA}"
mkdir -p "${LOG_DIR}"
# Folder names start with the date and time, so a name sort is the rounds' order (bash 3.2: no mapfile).
OLD_ROUNDS=$(find "${LOG_ROOT}" -mindepth 1 -maxdepth 1 -type d -name '20*' | sort -r)
KEPT=0
while IFS= read -r round; do
  [ -n "${round}" ] || continue
  KEPT=$((KEPT + 1))
  if [ "${KEPT}" -gt 5 ]; then
    rm -rf "${round}"
  elif [ "${KEPT}" -gt 1 ]; then
    rm -rf "${round}"/ui-tests*.xcresult
  fi
done <<<"${OLD_ROUNDS}"
# The old fixed path, for habit: a link to this round's folder, unless a real folder is there (an older round's; left alone).
if [ -L /tmp/longroad-close-out ] || [ ! -e /tmp/longroad-close-out ]; then
  ln -sfn "${LOG_DIR}" /tmp/longroad-close-out || true
fi
echo "== 日志（logs）：${LOG_DIR}"
# Room on the Mac's own disk (tools/mac-disk-room.sh, 25 November 2026): the package's .build folder, the simulators and the UI
# tests' app data are still written there. The round stops before its compile step rather than fill the disk; on 24 November
# 2026 a full disk stopped the Mac session itself. LONGROAD_MIN_FREE_MB sets the floor (6 GB).
STAGE="at the room check: too little room on the Mac's own disk"
if ! bash tools/mac-disk-room.sh mac-close-out "${LONGROAD_MIN_FREE_MB:-6144}"; then
  echo "这一轮没有开始：Mac 自己的盘空间不够（the round did not start: too little room on the Mac's own disk）。" >&2
  exit 1
fi
TRIAGE=(bash tools/swift-test-triage.sh)

# Lines that are not failures: SwiftData prints this CoreData complaint by the hundred when the tests make in-memory containers.
NOISE_PATTERN='CoreData: error: Attempting to retrieve an NSManagedObjectModel version checksum while the model is still editable'
LINK_PATTERN='link command failed|Undefined symbols|duplicate symbol'
LINKER_LINES='Undefined symbols|duplicate symbol|ld: |linker command failed'

# ---- 1. Compile first ---------------------------------------------------------------------------------------------------
STAGE="in the compile step"
# The package with every test target, for the macOS host (what swift test builds, so the test run below does not build again),
# and the app scheme for the iOS Simulator in Debug (the build the UI tests use; `--with-app` reuses it as its Debug build). Each
# runs only when the round needs it: the package unless --skip-tests, the app unless the round runs neither tests nor app builds
# (an official replay round with --skip-tests).
COMPILE_FAILED=0
COMPILE_SUMMARY=""
PACKAGE_ERRORS=""
LINK_DETAILS=""
LINK_RETRY=""
if [ "${RUN_TESTS}" = 1 ] || [ "${COMPILE_ONLY}" = 1 ]; then
  echo "== 先编译：swift build --build-tests（日志 ${LOG_DIR}/compile-package.log）"
  # SwiftPM never takes a file out of a built resource bundle: one deleted from the repository goes on being found by the tests
  # (28 December 2026: the sun's old night picture, two red tests). So the bundles are copied afresh, a second's work: all of
  # them, whatever the package is called (LongroadKit_<target>.bundle; the first version of this line looked for another name).
  rm -rf "${SWIFT_SCRATCH:-.build}"/*/debug/*.bundle
  set +e
  swift build ${SCRATCH_ARGS[@]+"${SCRATCH_ARGS[@]}"} --build-tests 2>&1 | tee "${LOG_DIR}/compile-package.log"
  PACKAGE_STATUS=${PIPESTATUS[0]}
  set -e
  # A link failure (the eighth round brought back only "link command failed"; the lines naming the missing symbol hold no
  # `error:`): keep the linker's own words, then clear the build products and build once more. When a defaulted parameter is
  # inserted into a public signature, an incremental build can leave products that reference the old symbol; a clean build
  # fixes that. If the clean build fails to link too, a symbol is really missing, and the linker's words are in the commit.
  if [ "${PACKAGE_STATUS}" != 0 ] && grep -qE "${LINK_PATTERN}" "${LOG_DIR}/compile-package.log"; then
    LINK_DETAILS=$( (grep -nE -A8 "${LINKER_LINES}" "${LOG_DIR}/compile-package.log" || true) | awk 'NR <= 80')
    echo "== 链接失败：清掉构建产物重编一次（日志 ${LOG_DIR}/compile-package-clean.log）"
    mv "${LOG_DIR}/compile-package.log" "${LOG_DIR}/compile-package-incremental.log"
    swift package ${SCRATCH_ARGS[@]+"${SCRATCH_ARGS[@]}"} clean
    set +e
    swift build ${SCRATCH_ARGS[@]+"${SCRATCH_ARGS[@]}"} --build-tests 2>&1 | tee "${LOG_DIR}/compile-package.log"
    PACKAGE_STATUS=${PIPESTATUS[0]}
    set -e
    if [ "${PACKAGE_STATUS}" != 0 ] && grep -qE "${LINK_PATTERN}" "${LOG_DIR}/compile-package.log"; then
      LINK_RETRY="Still failed to link after swift package clean (the clean build's linker output below)"
      LINK_DETAILS=$( (grep -nE -A8 "${LINKER_LINES}" "${LOG_DIR}/compile-package.log" || true) | awk 'NR <= 80')
    else
      LINK_RETRY="The incremental build failed to link and linked after swift package clean (the incremental build's linker output below)"
    fi
  fi
  if [ "${PACKAGE_STATUS}" = 0 ]; then
    COMPILE_SUMMARY="package with tests (swift build --build-tests): built"
  else
    COMPILE_FAILED=1
    PACKAGE_ERRORS=$( (grep -E 'error:' "${LOG_DIR}/compile-package.log" || true) | grep -vE "${NOISE_PATTERN}" | sort -u | awk 'NR <= 60')
    [ -n "${PACKAGE_ERRORS}" ] || PACKAGE_ERRORS=$(tail -20 "${LOG_DIR}/compile-package.log")
    PACKAGE_ERROR_COUNT=$( (grep -E '\.swift:[0-9]+:[0-9]+: error:' "${LOG_DIR}/compile-package.log" || true) | sort -u | wc -l | tr -d ' ')
    COMPILE_SUMMARY="package with tests (swift build --build-tests): FAILED (exit status ${PACKAGE_STATUS}, ${PACKAGE_ERROR_COUNT} distinct compile errors)"
  fi
fi

# One xcodebuild build of the Longroad scheme for the generic iOS Simulator, unsigned, of the configuration $1 into the log $2: sets
# BUILD_RESULT.
build_once() {
  set +e
  xcodebuild build -project Longroad.xcodeproj -scheme Longroad -configuration "$1" \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "${DERIVED_DATA_DIR}" CODE_SIGNING_ALLOWED=NO >"$2" 2>&1
  set -e
  BUILD_RESULT=$(grep -E 'BUILD (SUCCEEDED|FAILED)' "$2" | tail -1 || true)
  [ -n "${BUILD_RESULT}" ] || BUILD_RESULT="no BUILD result line"
}

# Why the build of the log $1 failed, where no line of it says `error:`: a compiler that crashed or was killed, a script, a step of the
# packaging. The commands that failed, how a crash describes itself, and the log's last lines; not the crashed command, which is pages long.
own_words() {
  LC_ALL=C awk '
    /Program arguments:/ { next }
    /failed with a nonzero exit code|failed due to signal|Assertion failed|[Ff]atal error|No space left|[Kk]illed/ { print; next }
    /Stack dump|Segmentation fault|Abort trap|Illegal instruction|Bus error/ { print; next }
    /^[0-9]+\.[ \t]/ { print; next }
    /^The following build commands failed:/ { listed = 1 }
    listed { print }' "$1" | LC_ALL=C awk '!seen[$0]++ && ++n <= 40 { print substr($0, 1, 400) }'
  echo "The end of its log:"
  tail -12 "$1" | LC_ALL=C awk '{ print substr($0, 1, 400) }'
}

# build_once, and what its log says: BUILD_WARNINGS, BUILD_ERRORS (deduplicated, at most $3 lines) and BUILD_WARNING_LINES (at most $4).
# A build that fails without one line that says `error:` is made once more, in case the Mac and not the code was the reason, and the first
# one's own words go into the result either way (29 December 2026: the Internal build on b2ca4ad2 failed, and its result named no reason).
BUILT_AGAIN=""
build_app() {
  local config=$1 log=$2 errors_max=$3 warnings_max=$4
  build_once "${config}" "${log}"
  case "${BUILD_RESULT}" in
    *"BUILD SUCCEEDED"*) ;;
    *)
      if ! grep -q 'error:' "${log}"; then
        echo "== ${config} 没编过，日志里却没有一行报错：再编一次（第一次的日志 ${log%.log}-first.log）"
        mv "${log}" "${log%.log}-first.log"
        BUILT_AGAIN="${BUILT_AGAIN}${BUILT_AGAIN:+
}${config}:
$(own_words "${log%.log}-first.log")"
        build_once "${config}" "${log}"
      fi
      ;;
  esac
  BUILD_WARNINGS=$( (grep -E 'warning:' "${log}" || true) | sort -u | wc -l | tr -d ' ')
  BUILD_ERRORS=$( (grep -E 'error:' "${log}" || true) | sort -u | awk -v max="${errors_max}" 'NR <= max')
  BUILD_WARNING_LINES=$( (grep -E 'warning:' "${log}" || true) | sort -u | awk -v max="${warnings_max}" 'NR <= max')
}

APP_SUMMARY=""
APP_ERRORS=""
APP_WARNING_LINES=""
DEBUG_APP_BUILT=0
if [ "${COMPILE_FAILED}" = 0 ] && { [ "${RUN_TESTS}" = 1 ] || [ "${WITH_APP}" = 1 ] || [ "${COMPILE_ONLY}" = 1 ]; }; then
  echo "== 先编译：app 与 widget（Debug，iOS Simulator；日志 ${LOG_DIR}/build.log）"
  command -v xcodegen >/dev/null || brew install xcodegen
  tools/generate-project.sh
  build_app Debug "${LOG_DIR}/build.log" 60 20
  APP_SUMMARY="Debug: ${BUILD_RESULT} (${BUILD_WARNINGS} warnings)"
  APP_ERRORS=${BUILD_ERRORS}
  APP_WARNING_LINES=${BUILD_WARNING_LINES}
  [ -z "${APP_ERRORS}" ] || echo "${APP_ERRORS}"
  case "${BUILD_RESULT}" in
    *"BUILD SUCCEEDED"*) DEBUG_APP_BUILT=1 ;;
    *) COMPILE_FAILED=1 ;;
  esac
  if [ "${DEBUG_APP_BUILT}" = 1 ]; then
    COMPILE_SUMMARY="${COMPILE_SUMMARY}${COMPILE_SUMMARY:+; }app and widget for the iOS Simulator (Debug): built"
  else
    COMPILE_SUMMARY="${COMPILE_SUMMARY}${COMPILE_SUMMARY:+; }app and widget for the iOS Simulator (Debug): FAILED"
  fi
fi
STOPPED=""
if [ "${COMPILE_FAILED}" = 1 ]; then
  STOPPED="Stopped after the compile step: nothing was tested, built for release, run on a simulator or replayed."
  echo "== ${STOPPED}"
  RUN_TESTS=0
  WITH_APP=0
  RUN_UI_TESTS=0
  RUN_REPLAY=0
  LONG_RUNS=0
fi

# ---- 2. swift test ------------------------------------------------------------------------------------------------------
STAGE="in swift test or the Python tools' tests"
TEST_SUMMARY=""
[ "${TESTS_SKIPPED}" = 0 ] || TEST_SUMMARY="not run (--skip-tests)"
TEST_FAILURES=""
CRASH_LINES=""
RERUN_LINES=""
if [ "${RUN_TESTS}" = 1 ]; then
  TEST_SCOPE="fast suite"
  if [ "${SLOW_TESTS}" = 1 ]; then
    export DV_SLOW_TESTS=1
    TEST_SCOPE="full suite (DV_SLOW_TESTS=1)"
  fi
  echo "== swift test --no-parallel，${TEST_SCOPE}（日志 ${LOG_DIR}/test.log）"
  # Crash reports newer than this mark are this run's.
  touch "${LOG_DIR}/test-started.mark"
  set +e
  swift test ${SCRATCH_ARGS[@]+"${SCRATCH_ARGS[@]}"} --no-parallel 2>&1 | tee "${LOG_DIR}/test.log"
  TEST_STATUS=${PIPESTATUS[0]}
  set -e
  RUN_LINE=$(grep -E 'Test run with' "${LOG_DIR}/test.log" | tail -1 || true)
  SIGNAL=$("${TRIAGE[@]}" signal "${LOG_DIR}/test.log" || true)
  if [ "${TEST_STATUS}" != 0 ] && { [ -z "${RUN_LINE}" ] || [ -n "${SIGNAL}" ]; }; then
    # The test process died (a crash, a trap, an abort): the build had succeeded in step 1. Name what was running, keep the
    # crash report, and re-run each test target in its own process so the other targets still report.
    UNFINISHED=$("${TRIAGE[@]}" unfinished "${LOG_DIR}/test.log" || true)
    IN_FLIGHT=$(awk 'NR > 1 { printf " > " } { printf "%s", $0 }' <<<"${UNFINISHED}")
    TEST_SUMMARY="${TEST_SCOPE}: the test process ended without its summary (exit status ${TEST_STATUS}${SIGNAL:+, signal ${SIGNAL}})${IN_FLIGHT:+ in ${IN_FLIGHT}}"
    echo "== ${TEST_SUMMARY}"
    CRASH_LINES=$("${TRIAGE[@]}" crash-report "${LOG_DIR}/test-started.mark" "${LOG_DIR}" 2>&1 || true)
    [ -n "${CRASH_LINES}" ] || CRASH_LINES="no test-process crash report in ~/Library/Logs/DiagnosticReports newer than the run"
    echo "${CRASH_LINES}"
    echo "== 逐个 target 重跑（re-running each test target in its own process; logs ${LOG_DIR}/test-<Target>.log）"
    set +e
    RERUN_LINES=$("${TRIAGE[@]}" rerun "${LOG_DIR}" ${SCRATCH_ARGS[@]+"${SCRATCH_ARGS[@]}"} 2>&1)
    set -e
    echo "${RERUN_LINES}"
    TEST_SUMMARY="${TEST_SUMMARY}. $(tail -1 <<<"${RERUN_LINES}")"
  else
    [ -n "${RUN_LINE}" ] || RUN_LINE="no 'Test run' summary line"
    TEST_SUMMARY="${TEST_SCOPE}: ${RUN_LINE} (swift test exit status ${TEST_STATUS})"
  fi
  if [ "${TEST_STATUS}" != 0 ]; then
    # Swift Testing marks a failure with ✘, or in a terminal that has SF Symbols with a private-use glyph (U+100884) that a ✘
    # pattern misses; the words after it are the same either way. The failing tests come first, so the SwiftData `error:`
    # lines some rounds print by the hundred cannot crowd them out of the 60 lines; the known CoreData noise is left out.
    TEST_FAILURES=$( { grep -nE '✘|Test .*(failed after|recorded an issue)' "${LOG_DIR}/test.log" || true
      grep -nE 'error:' "${LOG_DIR}/test.log" | grep -vE '✘|Test .*(failed after|recorded an issue)' || true; } \
      | (grep -vE "${NOISE_PATTERN}" || true) | awk 'kept++ < 60')
  fi
fi
# The Python tools' own tests (20 November 2026, review B-8; tools/linux-check/python-tests.sh), with the swift tests: the
# simulator check's run on the Mac's own python3 (standard library only); the widget bake's need numpy, Pillow and fontTools and
# are skipped without them. Their lines go into the commit message; like every test result, they do not change the exit status.
PYTHON_SUMMARY=""
PYTHON_FAILURES=""
if [ "${RUN_TESTS}" = 1 ]; then
  echo "== Python tools' tests (log ${LOG_DIR}/python-tests.log)"
  set +e
  bash tools/linux-check/python-tests.sh >"${LOG_DIR}/python-tests.log" 2>&1
  PYTHON_STATUS=$?
  set -e
  PYTHON_SUMMARY=$( (grep -E '^python-tests: ' "${LOG_DIR}/python-tests.log" || true) | sed 's/^python-tests: //' | awk 'NR > 1 { printf "; " } { printf "%s", $0 }')
  PYTHON_SUMMARY="${PYTHON_SUMMARY:-no summary line} (exit status ${PYTHON_STATUS})"
  echo "${PYTHON_SUMMARY}"
  # What each suite that failed printed (its red tests and its last lines), not only the last one's; else the log's end.
  if [ "${PYTHON_STATUS}" != 0 ]; then
    PYTHON_FAILURES=$(LC_ALL=C awk '/^python-tests: / { if (/: FAILED /) { for (i = 1; i <= n; i++) print line[i]; print } n = 0; next }
      { line[++n] = $0 }' "${LOG_DIR}/python-tests.log" | awk 'NR <= 240')
    [ -n "${PYTHON_FAILURES}" ] || PYTHON_FAILURES=$(tail -40 "${LOG_DIR}/python-tests.log")
  fi
fi

# ---- 3. Shipping builds and the release harness check -------------------------------------------------------------------
STAGE="in the shipping builds or the release harness check"
# The three shipping variants (docs/plans/2026-10-22-public-release-apple-watch-only.md, sections 5 and 9): Release is the public
# App Store build (no WHOOP, with the purchase), Beta is Release + LONGROAD_FREE (the same without the purchase, for TestFlight; D-UI-34),
# Internal is Beta + LONGROAD_WHOOP + LONGROAD_MOTION_TEST. All must build with zero warnings. --compile-only builds Release alone.
RELEASE_CONFIGS=""
[ "${WITH_APP}" = 0 ] || [ -n "${LONGROAD_UI_ONLY:-}" ] || RELEASE_CONFIGS="Release Internal Beta"
[ "${COMPILE_ONLY}" = 0 ] || [ "${COMPILE_FAILED}" = 1 ] || RELEASE_CONFIGS="Release"
BUILT_CONFIGS=""
for CONFIG in ${RELEASE_CONFIGS}; do
  echo "== 编 app 与 widget（${CONFIG}，日志 ${LOG_DIR}/build-${CONFIG}.log）"
  build_app "${CONFIG}" "${LOG_DIR}/build-${CONFIG}.log" 30 10
  case "${BUILD_RESULT}" in
    *"BUILD SUCCEEDED"*) BUILT_CONFIGS="${BUILT_CONFIGS} ${CONFIG}" ;;
  esac
  APP_SUMMARY="${APP_SUMMARY}; ${CONFIG}: ${BUILD_RESULT} (${BUILD_WARNINGS} warnings)"
  if [ -n "${BUILD_ERRORS}" ]; then
    echo "${BUILD_ERRORS}"
    APP_ERRORS="${APP_ERRORS}${APP_ERRORS:+
}${BUILD_ERRORS}"
  fi
  if [ -n "${BUILD_WARNING_LINES}" ]; then
    APP_WARNING_LINES="${APP_WARNING_LINES}${APP_WARNING_LINES:+
}${BUILD_WARNING_LINES}"
  fi
done
# The release harness check on the products just built (docs/release/app-store-submission.md, section 8): no DEBUG harness in
# any shipping variant, a privacy manifest in each bundle that declares the required-reason APIs its executable references, and in each
# the pictures and fonts of the scene Home and the moving widget.
# A variant whose build failed is not checked (its product would be an older one); the summary names it.
HARNESS_SUMMARY=""
HARNESS_LINES=""
if [ -n "${RELEASE_CONFIGS}" ]; then
  HARNESS_SUMMARY="Release harness: not run, no shipping variant built"
  if [ -n "${BUILT_CONFIGS}" ]; then
    echo "== Release harness check (${BUILT_CONFIGS# }; log ${LOG_DIR}/release-harness.log)"
    set +e
    # shellcheck disable=SC2086 # BUILT_CONFIGS is a list of configuration names.
    DERIVED_DATA="${DERIVED_DATA_DIR}" tools/check-release-harness.sh --no-build ${BUILT_CONFIGS} \
      >"${LOG_DIR}/release-harness.log" 2>&1
    HARNESS_STATUS=$?
    set -e
    HARNESS_SUMMARY=$(grep -E '^Release harness:' "${LOG_DIR}/release-harness.log" | tail -1 || true)
    [ -n "${HARNESS_SUMMARY}" ] || HARNESS_SUMMARY="Release harness: no summary line"
    HARNESS_SUMMARY="${HARNESS_SUMMARY} (exit status ${HARNESS_STATUS})"
    # The findings, and what each bundle references and declares, at most 40 lines.
    HARNESS_LINES=$( (grep -E '^(FAIL |   [A-Za-z]+: )' "${LOG_DIR}/release-harness.log" || true) | awk 'NR <= 40')
  fi
  for CONFIG in ${RELEASE_CONFIGS}; do
    case " ${BUILT_CONFIGS} " in
      *" ${CONFIG} "*) ;;
      *) HARNESS_SUMMARY="${HARNESS_SUMMARY}; ${CONFIG} not checked (its build failed)" ;;
    esac
  done
elif [ -z "${STOPPED}" ]; then
  # A round without --with-app builds Debug alone, and its result says so (18 December 2026: a round meant to check the Beta's
  # widget gallery before an archive was started with --skip-replay alone, and nothing in its result said that Release,
  # Internal and Beta had not been built: only the one "Debug: BUILD SUCCEEDED" showed it).
  HARNESS_SUMMARY="Shipping builds: Release, Internal and Beta NOT built and the release harness check NOT run (this round had no --with-app, --ui-tests or --full-audit, or ran a few UI tests alone)"
fi

# ---- 4. UI tests and the screenshot tour --------------------------------------------------------------------------------
STAGE="in the UI tests or the screenshot tour"
UI_SUMMARY=""
UI_FAILURES=""
UI_RED_TESTS=""
SHOTS_CHANGED=""
AUDIT_LAB=""
CLIP_CHECKS=""
if [ "${RUN_UI_TESTS}" = 1 ] && [ "${DEBUG_APP_BUILT}" = 0 ]; then
  # Their build would fail on the same errors, after a rebuild (the round on e9de0a20).
  UI_SUMMARY="not run: the Debug app build failed"
elif [ "${RUN_UI_TESTS}" = 1 ]; then
  SIM_NAME="iPhone 17 Pro"
  SIMULATORS=$(xcrun simctl list devices available)
  if ! grep -qF "${SIM_NAME} (" <<<"${SIMULATORS}"; then
    SIM_NAME=$(sed -nE 's/^ +(iPhone[^(]*[^ (]) +\(.*/\1/p' <<<"${SIMULATORS}" | awk 'NR == 1')
  fi
  # The status bar pinned at 9:41 (6 December 2026, the repository's size): every round's screenshots replace the last set,
  # and git keeps each version; 181 of the 264 on 7f1a7d9b differed from the round before only in the status bar's clock.
  # Each pass runs on its simulator by UDID (the newest iOS runtime's device of that name, as `name=` picked), booted and
  # pinned first, since an override needs a booted device and holds only for that one device; cleared after both passes.
  # A bar that cannot be pinned changes nothing else (the summary says so; tools/screenshot-diff below then keeps fewer).
  sim_udid() {
    (xcrun simctl list -j devices available 2>/dev/null || true) | python3 -I -c '
import json, re, sys
name = sys.argv[1]
def version(runtime):
    found = re.search(r"iOS-(\d+)-(\d+)(?:-(\d+))?$", runtime)
    return tuple(int(part or 0) for part in found.groups()) if found else None
try:
    devices = json.load(sys.stdin).get("devices", {})
except ValueError:
    devices = {}
matches = sorted((version(runtime), device["udid"]) for runtime, listed in devices.items() if version(runtime)
                 for device in listed if device.get("name") == name and device.get("udid"))
print(matches[-1][1] if matches else "")
' "$1" 2>/dev/null || true
  }
  pin_status_bar() {
    [ -n "$1" ] || return 1
    xcrun simctl bootstatus "$1" -b >/dev/null 2>&1 || return 1
    xcrun simctl status_bar "$1" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
      --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100 >/dev/null 2>&1
  }
  PINNED=""
  SIM_ID=$(sim_udid "${SIM_NAME}")
  SIM_DESTINATION="platform=iOS Simulator,name=${SIM_NAME}"
  [ -z "${SIM_ID}" ] || SIM_DESTINATION="platform=iOS Simulator,id=${SIM_ID}"
  if pin_status_bar "${SIM_ID}"; then
    PINNED="${SIM_ID}"
    PIN_SUMMARY="the status bar pinned at 9:41"
  else
    PIN_SUMMARY="the status bar NOT pinned (its clock makes every screenshot a new file)"
  fi
  echo "== UI 测试（模拟器 ${SIM_NAME}，日志 ${LOG_DIR}/ui-tests.log）"
  RESULT_BUNDLE="${LOG_DIR}/ui-tests.xcresult"
  SCREENSHOT_DIR="${LOG_DIR}/screenshots"
  rm -rf "${RESULT_BUNDLE}" "${SCREENSHOT_DIR}"
  set +e
  UI_ONLY_ARGS="-only-testing:LongroadUITests"
  if [ -n "${LONGROAD_UI_ONLY:-}" ]; then
    UI_ONLY_ARGS=""
    for ui_test in ${LONGROAD_UI_ONLY}; do
      UI_ONLY_ARGS="${UI_ONLY_ARGS} -only-testing:LongroadUITests/${ui_test}"
    done
  fi
  # Roger's full check: the 18 audits that are skipped otherwise (xcodebuild hands TEST_RUNNER_ variables to the test process
  # without the prefix: DV_FULL_AUDIT).
  if [ "${FULL_AUDIT}" = 1 ]; then
    export TEST_RUNNER_DV_FULL_AUDIT=1
  else
    unset TEST_RUNNER_DV_FULL_AUDIT
  fi
  # A test for which the simulator did not start the app within XCTest's minute has seen nothing of the app: after its pass it runs
  # once more, alone (tools/ui-again). $1 the pass's log without its .log, $2 its destination, the rest: variables of that pass
  # (NAME=value). Leaves $1-again.log and .xcresult, and $1-settled.log, the pass's log as it stands after that; nothing when no test
  # ended so.
  again_when_not_started() {
    local stem=$1 destination=$2 tests count one only=""
    shift 2
    tests=$(python3 -I tools/ui-again/ui_again.py names "${stem}.log")
    [ -n "${tests}" ] || return 0
    count=0
    for one in ${tests}; do
      only="${only} -only-testing:LongroadUITests/${one}"
      count=$((count + 1))
    done
    echo "== 有 ${count} 项界面测试是模拟器没来得及打开 app，单独再跑一次（日志 ${stem}-again.log）"
    rm -rf "${stem}-again.xcresult"
    # shellcheck disable=SC2086 # a list of separate arguments
    env ${1+"$@"} xcodebuild test -project Longroad.xcodeproj -scheme Longroad -destination "${destination}" \
      -derivedDataPath "${DERIVED_DATA_DIR}" ${only} -resultBundlePath "${stem}-again.xcresult" >"${stem}-again.log" 2>&1
    python3 -I tools/ui-again/ui_again.py settle "${stem}.log" "${stem}-again.log" >"${stem}-settled.log" || rm -f "${stem}-settled.log"
  }
  # shellcheck disable=SC2086 # UI_ONLY_ARGS is a list of separate arguments.
  xcodebuild test -project Longroad.xcodeproj -scheme Longroad -destination "${SIM_DESTINATION}" \
    -derivedDataPath "${DERIVED_DATA_DIR}" ${UI_ONLY_ARGS} -resultBundlePath "${RESULT_BUNDLE}" >"${LOG_DIR}/ui-tests.log" 2>&1
  again_when_not_started "${LOG_DIR}/ui-tests" "${SIM_DESTINATION}"
  UI_LOG="${LOG_DIR}/ui-tests.log"
  [ ! -s "${LOG_DIR}/ui-tests-settled.log" ] || UI_LOG="${LOG_DIR}/ui-tests-settled.log"
  # The widest iPhone (30 November 2026; Roger: the Pro Max, and the normal, smaller and larger text sizes, must fit too):
  # UITests/NotebookFitTests again on an iPhone 17 Pro Max, at its own 440-pt width only (DV_FIT_WIDTHS=native; the main pass
  # above checks 320 pt and 402 pt), with each page's top as a picture (DV_FIT_SHOTS=1, `fit_*`). Not in a LONGROAD_UI_ONLY
  # run that does not name NotebookFitTests; said in the summary when the Mac has no such simulator.
  WIDE_SIM="iPhone 17 Pro Max"
  WIDE_BUNDLE="${LOG_DIR}/ui-tests-wide.xcresult"
  WIDE_LOG="${LOG_DIR}/ui-tests-wide.log"
  WIDE_SUMMARY=""
  rm -rf "${WIDE_BUNDLE}"
  if [ -z "${LONGROAD_UI_ONLY:-}" ] || [[ " ${LONGROAD_UI_ONLY} " == *" NotebookFitTests"* ]]; then
    if grep -qF "${WIDE_SIM} (" <<<"${SIMULATORS}"; then
      echo "== UI 测试：最宽的 iPhone（${WIDE_SIM}，NotebookFitTests，日志 ${LOG_DIR}/ui-tests-wide.log）"
      WIDE_ID=$(sim_udid "${WIDE_SIM}")
      WIDE_DESTINATION="platform=iOS Simulator,name=${WIDE_SIM}"
      [ -z "${WIDE_ID}" ] || WIDE_DESTINATION="platform=iOS Simulator,id=${WIDE_ID}"
      if pin_status_bar "${WIDE_ID}"; then
        PINNED="${PINNED} ${WIDE_ID}"
      else
        PIN_SUMMARY="${PIN_SUMMARY}; on the ${WIDE_SIM} NOT pinned"
      fi
      TEST_RUNNER_DV_FIT_WIDTHS=native TEST_RUNNER_DV_FIT_SHOTS=1 xcodebuild test -project Longroad.xcodeproj -scheme Longroad \
        -destination "${WIDE_DESTINATION}" -derivedDataPath "${DERIVED_DATA_DIR}" \
        -only-testing:LongroadUITests/NotebookFitTests -resultBundlePath "${WIDE_BUNDLE}" >"${LOG_DIR}/ui-tests-wide.log" 2>&1
      again_when_not_started "${LOG_DIR}/ui-tests-wide" "${WIDE_DESTINATION}" \
        TEST_RUNNER_DV_FIT_WIDTHS=native TEST_RUNNER_DV_FIT_SHOTS=1
      [ ! -s "${LOG_DIR}/ui-tests-wide-settled.log" ] || WIDE_LOG="${LOG_DIR}/ui-tests-wide-settled.log"
      WIDE_SUMMARY=$(grep -E 'TEST (SUCCEEDED|FAILED)|Executed [0-9]+ test' "${WIDE_LOG}" | tail -2 | tr '\n' ' ' || true)
      WIDE_SUMMARY="; on the ${WIDE_SIM}, NotebookFitTests: ${WIDE_SUMMARY:-no TEST result line}"
    else
      WIDE_SUMMARY="; no ${WIDE_SIM} simulator on this Mac, so the widest phone was not checked"
    fi
  fi
  for pinned in ${PINNED}; do
    xcrun simctl status_bar "${pinned}" clear >/dev/null 2>&1 || true
  done
  set -e
  UI_SUMMARY=$(grep -E 'TEST (SUCCEEDED|FAILED)|Executed [0-9]+ test' "${UI_LOG}" | tail -2 | tr '\n' ' ' || true)
  [ -n "${UI_SUMMARY}" ] || UI_SUMMARY="no TEST result line (the UI test build may have failed)"
  [ -z "${LONGROAD_UI_ONLY:-}" ] || UI_SUMMARY="only ${LONGROAD_UI_ONLY}: ${UI_SUMMARY}"
  UI_SUMMARY="${UI_SUMMARY}${WIDE_SUMMARY}; ${PIN_SUMMARY}"
  if [ "${FULL_AUDIT}" = 1 ]; then
    UI_SUMMARY="${UI_SUMMARY} (Roger's full check: the 18 extra audits ran)"
  else
    UI_SUMMARY="${UI_SUMMARY} (the 18 full-check audits skipped; --full-audit runs them)"
  fi
  # The accessibility audit's issues are failing lines too (phase 6 Task 13; each names its element), possibly many: 200 lines.
  UI_FAILURES=$( (grep -E 'error:|failed \(' "${UI_LOG}" "${WIDE_LOG}" 2>/dev/null || true) \
    | sed -E 's#^[^:]*/ui-tests-wide(-settled)?\.log:#[Pro Max] #; s#^[^:]*/ui-tests(-settled)?\.log:##' | sort -u | awk 'NR <= 200')
  # The red ones by name on one line, as LONGROAD_UI_ONLY takes them: tools/mac-beta.sh runs these again before the whole suite.
  UI_RED_TESTS=$( (grep -hoE "Test Case '-\[LongroadUITests\.[A-Za-z0-9_]+ [A-Za-z0-9_]+\]' failed" "${UI_LOG}" \
    "${WIDE_LOG}" 2>/dev/null || true) | sed -E "s/^.*LongroadUITests\.([A-Za-z0-9_]+) ([A-Za-z0-9_]+)\].*$/\1\/\2/" | sort -u \
    | tr '\n' ' ' | sed 's/ $//')
  # Audit lab report (UITests/AuditLabTests prints lines starting with "[audit-lab]"): anything before the tag is cut off, repeats
  # are dropped in order, at most 120 lines (awk reads everything, so nothing upstream is cut short under pipefail).
  AUDIT_LAB=$( (grep -hF '[audit-lab]' "${LOG_DIR}/ui-tests.log" "${LOG_DIR}/ui-tests-again.log" 2>/dev/null || true) | sed 's/^.*\[audit-lab\]/[audit-lab]/' \
    | awk '!seen[$0]++ && kept++ < 120' || true)
  # Large-size measurements of the texts the audit reported as clipped (UITests/AccessibilityAuditTests prints lines starting
  # with "[clip-check]"): same handling, at most 120 lines.
  CLIP_CHECKS=$( (grep -hF '[clip-check]' "${LOG_DIR}/ui-tests.log" "${LOG_DIR}/ui-tests-again.log" 2>/dev/null || true) | sed 's/^.*\[clip-check\]/[clip-check]/' \
    | awk '!seen[$0]++ && kept++ < 120' || true)
  # The screenshot tour's and the audit's attachments, exported as files and renamed after the attachment
  # (`<screen>_<language>_<appearance>_<size>`, `audit_<test>_<pass>`). An export that fails does not stop the other steps.
  SCREENSHOT_COUNT=0
  if [ -d "${RESULT_BUNDLE}" ]; then
    mkdir -p "${SCREENSHOT_DIR}"
    xcrun xcresulttool export attachments --path "${RESULT_BUNDLE}" --output-path "${SCREENSHOT_DIR}" >/dev/null 2>&1 || true
    python3 tools/name-screenshots.py "${SCREENSHOT_DIR}" || true
    # The Pro Max pass's pictures and failure shots join them, and those of the tests that ran again alone, exported and named in
    # a folder of their own first: exported into the same folder after the first set (30 November 2026), all 60 came back under
    # their export names (`<UUID>.png`).
    for more in wide again wide-again; do
      [ -d "${LOG_DIR}/ui-tests-${more}.xcresult" ] || continue
      MORE_SHOTS="${LOG_DIR}/screenshots-${more}"
      rm -rf "${MORE_SHOTS}"
      mkdir -p "${MORE_SHOTS}"
      xcrun xcresulttool export attachments --path "${LOG_DIR}/ui-tests-${more}.xcresult" --output-path "${MORE_SHOTS}" >/dev/null 2>&1 || true
      python3 tools/name-screenshots.py "${MORE_SHOTS}" || true
      find "${MORE_SHOTS}" -maxdepth 1 -type f ! -name manifest.json -exec mv -n {} "${SCREENSHOT_DIR}/" \; 2>/dev/null || true
    done
    # When the log did not echo the test's stdout, the audit lab report comes from its attachment (`audit_lab`) instead.
    if [ -z "${CLIP_CHECKS}" ]; then
      CLIP_CHECKS=$( (find "${SCREENSHOT_DIR}" -maxdepth 1 -type f -name 'audit_*_clipcheck*' ! -name '*.png' -exec cat {} + 2>/dev/null || true) \
        | grep -F '[clip-check]' | awk '!seen[$0]++ && kept++ < 120' || true)
    fi
    if [ -z "${AUDIT_LAB}" ]; then
      AUDIT_LAB=$( (find "${SCREENSHOT_DIR}" -maxdepth 1 -type f -name 'audit_lab*' ! -name '*.png' -exec cat {} + 2>/dev/null || true) \
        | grep -F '[audit-lab]' | awk '!seen[$0]++ && kept++ < 120' || true)
    fi
    SCREENSHOT_COUNT=$(find "${SCREENSHOT_DIR}" -name '*.png' | wc -l | tr -d ' ')
  fi
  KEPT_SHOTS=$( (find docs/ui-screenshots -maxdepth 1 -name '*.png' 2>/dev/null || true) | wc -l | tr -d ' ')
  if [ "${SCREENSHOT_COUNT}" = 0 ]; then
    # Nothing to bring back (the UI build failed, or the export did): the last set stays as it is, and the summary says so.
    UI_SUMMARY="${UI_SUMMARY}; no screenshots this round; docs/ui-screenshots/ keeps the previous round's ${KEPT_SHOTS}"
  else
    UI_SUMMARY="${UI_SUMMARY}; ${SCREENSHOT_COUNT} screenshots in ${SCREENSHOT_DIR}"
    # The shots go back to the cloud with the result commit (8 October 2026: Roger no longer sends screenshots by hand), scaled
    # to 1000 pixels on the long side in docs/ui-screenshots/, the previous round's set removed first. Synthetic UI-test data
    # only. The default tour (about 144) goes along in full with the audit evidence; a full-matrix tour
    # (TEST_RUNNER_DV_SCREENSHOT_TOUR_FULL=1) of more than 60 brings back only the audit evidence (audit_*) and the failure
    # attachments (failure_*); a full matrix narrowed to a few stations by DV_SCREENSHOT_TOUR_ONLY (60 or fewer) goes in full.
    # A subset run (LONGROAD_UI_ONLY) adds its shots to the last full round's set instead of replacing it.
    # Only the previous round's set goes: the files directly in docs/ui-screenshots/. Its folders hold evidence committed by
    # hand (before-and-after media, review notes, widget checks) that docs cite; until 27 November 2026 the whole folder was
    # removed, and every full round since 20 November had deleted them (restored from history in the work branch).
    mkdir -p docs/ui-screenshots
    [ -n "${LONGROAD_UI_ONLY:-}" ] || find docs/ui-screenshots -mindepth 1 -maxdepth 1 -type f -delete
    if [ "${TEST_RUNNER_DV_SCREENSHOT_TOUR_FULL:-}" != 1 ] || [ "${SCREENSHOT_COUNT}" -le 60 ]; then
      SHOT_PATTERN='*.png'
    else
      SHOT_PATTERN='audit_*.png'
    fi
    find "${SCREENSHOT_DIR}" -maxdepth 1 \( -name "${SHOT_PATTERN}" -o -name 'failure_*.png' \) -print0 \
      | xargs -0 -I{} sips -Z 1000 {} --out docs/ui-screenshots/ >/dev/null 2>&1 || true
    # Text evidence goes along as it is: the accessibility tree the audit attaches for a pass with element-less issues
    # (`audit_<test>_<pass>_tree`) and the audit lab report (`audit_lab`).
    find "${SCREENSHOT_DIR}" -maxdepth 1 -type f \( -name 'audit_*_tree*' -o -name 'audit_*_clipcheck*' -o -name 'audit_lab*' \) ! -name '*.png' \
      -exec cp {} docs/ui-screenshots/ \; 2>/dev/null || true
    # The committed bytes back for each new picture that shows the same as the last round's (6 December 2026, the repository's
    # size: with the bar pinned, what else differed between two rounds was rendering noise of 1 to 3 levels on 24 of the 264),
    # so git stores nothing new for it (tools/screenshot-diff/screenshot_diff.py; standard library only). The pictures that did
    # change are listed in the result commit; never stops the round.
    python3 -I tools/screenshot-diff/screenshot_diff.py keep docs/ui-screenshots >"${LOG_DIR}/screenshot-diff.log" 2>&1 || true
    KEEP_SUMMARY=$( (grep -E '^screenshot-diff: ' "${LOG_DIR}/screenshot-diff.log" || true) | tail -1 | sed 's/^screenshot-diff: //')
    SHOTS_CHANGED=$( (grep -E '^(changed|unreadable) ' "${LOG_DIR}/screenshot-diff.log" || true) | awk 'NR <= 80')
    UI_SUMMARY="${UI_SUMMARY}; ${KEEP_SUMMARY:-no comparison with the last set (log ${LOG_DIR}/screenshot-diff.log)}"
    CARRIED=$(find docs/ui-screenshots -maxdepth 1 -name '*.png' | wc -l | tr -d ' ')
    if [ -n "${LONGROAD_UI_ONLY:-}" ]; then
      UI_SUMMARY="${UI_SUMMARY}; added to the previous set in docs/ui-screenshots/ (now ${CARRIED})"
    else
      UI_SUMMARY="${UI_SUMMARY}; brought back ${CARRIED} to docs/ui-screenshots/"
    fi
  fi
fi

# ---- 5. The final replay ------------------------------------------------------------------------------------------------
STAGE="in the final replay"
REPLAY_FAILED=""
if [ "${RUN_REPLAY}" = 1 ]; then
  echo "== 终版全量回放（--final 四段，日志 ${LOG_DIR}/replay.log）"
  : >"${LOG_DIR}/replay.log"
  for preset in full holdout apple apple-holdout; do
    echo "-- --final --preset ${preset}"
    # A failed preset is reported in the result commit instead of stopping the script, which would lose the test results above.
    set +e
    swift run ${SCRATCH_ARGS[@]+"${SCRATCH_ARGS[@]}"} -c release EngineReplayCLI --final --preset "${preset}" --output docs/replay-results.md 2>&1 | tee -a "${LOG_DIR}/replay.log"
    REPLAY_STATUS=${PIPESTATUS[0]}
    set -e
    [ "${REPLAY_STATUS}" = 0 ] || REPLAY_FAILED="${REPLAY_FAILED}${REPLAY_FAILED:+, }${preset} (exit status ${REPLAY_STATUS})"
  done
  git --no-pager diff --stat -- docs/replay-results.md
fi

# ---- 5b. The long runs --------------------------------------------------------------------------------------------------
LONG_SUMMARY=""
LONG_LINES=""
if [ "${LONG_RUNS}" = 1 ]; then
  STAGE="in the long runs"
  echo "== 长计算一：实验的停止与应答模拟，1,000 条（大约 20 分钟，日志 ${LOG_DIR}/simulations.log）"
  mkdir -p "${LOG_DIR}/simulations"
  set +e
  DV_SLOW_TESTS=1 DV_EXPERIMENT_MC_FULL=1 swift test ${SCRATCH_ARGS[@]+"${SCRATCH_ARGS[@]}"} --filter AttritionNullSimulationTests \
    --attachments-path "${LOG_DIR}/simulations" >"${LOG_DIR}/simulations.log" 2>&1
  LONG_STATUS=$?
  set -e
  LONG_SUMMARY=$(grep -E 'Test run with' "${LOG_DIR}/simulations.log" | tail -1 || true)
  LONG_SUMMARY="the experiment's simulations, 1,000 sequences: ${LONG_SUMMARY:-no 'Test run' summary line} (exit status ${LONG_STATUS})"
  if [ "${LONG_STATUS}" != 0 ]; then
    LONG_LINES=$( (grep -nE '✘|Test .*(failed after|recorded an issue)|error:' "${LOG_DIR}/simulations.log" || true) | awk 'NR <= 40')
  fi
  # The tables of the full size (`…-1000.txt`), a blank line after each.
  LONG_LINES="${LONG_LINES}${LONG_LINES:+
}$( (find "${LOG_DIR}/simulations" -type f -name '*-1000*.txt' | sort | while IFS= read -r table; do cat "${table}"; echo; echo; done) | awk 'NR <= 160')"
  echo "== 长计算二：作息规律的两段回放（日志 ${LOG_DIR}/replay-sri.log）"
  cp docs/replay-results.md "${LOG_DIR}/replay-sri.md"
  SRI_FAILED=""
  for preset in full holdout; do
    if ! swift run ${SCRATCH_ARGS[@]+"${SCRATCH_ARGS[@]}"} -c release EngineReplayCLI --preset "${preset}" --sri-only \
      --output "${LOG_DIR}/replay-sri.md" >>"${LOG_DIR}/replay-sri.log" 2>&1; then
      SRI_FAILED="${SRI_FAILED}${SRI_FAILED:+, }${preset}"
    fi
  done
  # The version and the command stand on one line of each section, which begins with "- `AgeEngine`": every other line has to be as recorded.
  # shellcheck disable=SC2016 # the backticks are the document's
  SRI_LINES=$( (diff docs/replay-results.md "${LOG_DIR}/replay-sri.md" || true) | (grep -E '^[<>]' || true) | (grep -vE '^[<>] - `AgeEngine` ' || true))
  if [ -n "${SRI_FAILED}" ]; then
    LONG_SUMMARY="${LONG_SUMMARY}; the sleep-regularity replays: NOT run to their end (${SRI_FAILED})"
  elif [ -z "${SRI_LINES}" ]; then
    LONG_SUMMARY="${LONG_SUMMARY}; the sleep-regularity replays: as recorded, apart from the version's line"
  else
    LONG_SUMMARY="${LONG_SUMMARY}; the sleep-regularity replays: $(wc -l <<<"${SRI_LINES}" | tr -d ' ') line(s) are NOT as recorded"
    LONG_LINES="${LONG_LINES}
$(awk 'NR <= 60' <<<"${SRI_LINES}")"
  fi
fi

# ---- 6. Summary, result commit, push ------------------------------------------------------------------------------------
STAGE="while writing its result commit"
echo "== Summary"
[ -z "${STOPPED}" ] || echo "${STOPPED}"
[ -z "${COMPILE_SUMMARY}" ] || echo "Compile step: ${COMPILE_SUMMARY}"
[ -z "${TEST_SUMMARY}" ] || echo "swift test: ${TEST_SUMMARY}"
[ -z "${PYTHON_SUMMARY}" ] || echo "Python tools' tests: ${PYTHON_SUMMARY}"
[ -z "${APP_SUMMARY}" ] || echo "App and widget: ${APP_SUMMARY}"
[ -z "${HARNESS_SUMMARY}" ] || echo "${HARNESS_SUMMARY}"
[ -z "${UI_SUMMARY}" ] || echo "UI tests: ${UI_SUMMARY}"
[ -z "${LONG_SUMMARY}" ] || echo "Long runs: ${LONG_SUMMARY}"
[ -z "${TEST_FAILURES}" ] || { echo "Failing lines (first 60):"; echo "${TEST_FAILURES}"; }
[ -z "${LINK_RETRY}" ] || { echo "${LINK_RETRY}:"; echo "${LINK_DETAILS}"; }
echo "Logs: ${LOG_DIR}"

MESSAGE_FILE="${LOG_DIR}/commit-message.txt"
{
  if [ "${COMPILE_ONLY}" = 1 ]; then
    echo "docs(progress): Mac compile check (${BRANCH} at ${HEAD_SHA})"
  elif [ "${RUN_REPLAY}" = 1 ]; then
    echo "docs(replay): final replay of section 37 on Roger's Mac (${BRANCH} at ${HEAD_SHA}; --final full / holdout / apple / apple-holdout)"
  else
    echo "docs(progress): Mac validation results (${BRANCH} at ${HEAD_SHA})"
  fi
  echo
  [ -z "${STOPPED}" ] || { echo "${STOPPED}"; echo; }
  echo "Mac: ${MAC_INFO}"
  [ -z "${COMPILE_SUMMARY}" ] || echo "Compile step: ${COMPILE_SUMMARY}"
  [ -z "${TEST_SUMMARY}" ] || echo "swift test: ${TEST_SUMMARY}"
  [ -z "${PYTHON_SUMMARY}" ] || echo "Python tools' tests: ${PYTHON_SUMMARY}"
  [ -z "${APP_SUMMARY}" ] || echo "App and widget: ${APP_SUMMARY}"
  [ -z "${HARNESS_SUMMARY}" ] || echo "${HARNESS_SUMMARY}"
  [ -z "${UI_SUMMARY}" ] || echo "UI tests: ${UI_SUMMARY}"
  [ -z "${UI_RED_TESTS}" ] || echo "Red UI tests: ${UI_RED_TESTS}"
  [ -z "${LONG_SUMMARY}" ] || echo "Long runs: ${LONG_SUMMARY}"
  [ -z "${REPLAY_FAILED}" ] || echo "Replay presets that failed: ${REPLAY_FAILED} (log ${LOG_DIR}/replay.log)"
  echo "Logs on the Mac: ${LOG_DIR}"
  if [ -n "${PACKAGE_ERRORS}" ]; then
    echo
    echo "Package compile errors (swift build --build-tests; deduplicated, first 60):"
    echo "${PACKAGE_ERRORS}"
  fi
  if [ -n "${CRASH_LINES}" ]; then
    echo
    echo "Crash (tools/swift-test-triage.sh; started and never finished: ${IN_FLIGHT:-none named}):"
    echo "${CRASH_LINES}" | awk 'NR <= 45'
  fi
  if [ -n "${RERUN_LINES}" ]; then
    echo
    echo "Each test target re-run in its own process (swift test --skip-build --no-parallel --filter '^<Target>\\.'):"
    echo "${RERUN_LINES}"
  fi
  if [ -n "${TEST_FAILURES}" ]; then
    echo
    echo "Failing lines (first 60; the known CoreData checksum noise left out):"
    echo "${TEST_FAILURES}"
  fi
  if [ -n "${LONG_LINES}" ]; then
    echo
    echo "Long runs (the simulations' tables of 1,000 sequences, and what is not as it should be):"
    echo "${LONG_LINES}"
  fi
  if [ -n "${PYTHON_FAILURES}" ]; then
    echo
    echo "Python tools' tests (tools/linux-check/python-tests.sh; what each suite that failed printed, at most 240 lines):"
    echo "${PYTHON_FAILURES}"
  fi
  if [ -n "${LINK_RETRY}" ]; then
    echo
    echo "${LINK_RETRY}:"
    echo "${LINK_DETAILS}"
  fi
  if [ -n "${APP_ERRORS}" ]; then
    echo
    echo "App compile errors (deduplicated, first 60):"
    echo "${APP_ERRORS}"
  fi
  if [ -n "${BUILT_AGAIN}" ]; then
    echo
    echo "Built twice, because the first try failed without a line that says error (the result above is the second's; the first one's own words):"
    echo "${BUILT_AGAIN}"
  fi
  if [ -n "${APP_WARNING_LINES}" ]; then
    echo
    echo "App warnings (deduplicated, first 20):"
    echo "${APP_WARNING_LINES}"
  fi
  if [ -n "${HARNESS_LINES}" ]; then
    echo
    echo "Release harness (tools/check-release-harness.sh; findings start with FAIL; at most 40 lines):"
    echo "${HARNESS_LINES}"
  fi
  if [ -n "${UI_FAILURES}" ]; then
    echo
    echo "UI test failing lines (first 200):"
    echo "${UI_FAILURES}"
  fi
  if [ -n "${SHOTS_CHANGED}" ]; then
    echo
    echo "Screenshots that changed since the last commit (tools/screenshot-diff: the first row that differs; at most 80 lines):"
    echo "${SHOTS_CHANGED}"
  fi
  if [ -n "${AUDIT_LAB}" ]; then
    echo
    echo "Audit lab (Text clipped, English; UITests/AuditLabTests, at most 120 lines):"
    echo "${AUDIT_LAB}"
  fi
  if [ -n "${CLIP_CHECKS}" ]; then
    echo
    echo "Clip checks (texts the audit reported as clipped, measured at XXXL and AX5; UITests/AccessibilityAuditTests, at most 120 lines):"
    echo "${CLIP_CHECKS}"
  fi
  echo
  echo "Generated by tools/mac-close-out.sh. A cloud session reads it to fix failures and compare with the Linux previews;"
  echo "merging into main still needs Roger's approval."
} >"${MESSAGE_FILE}"
# The message is public. A path in it says where a file is in the repository, not where the checkout and the home folder are on this
# Mac (28 December 2026: the compile errors carried both). LC_ALL=C: a tool's line may be cut in the middle of a character.
literal() { printf '%s' "$1" | LC_ALL=C sed 's/[][\.*^$#]/\\&/g'; }
if LC_ALL=C sed -e "s#$(literal "$(pwd -P)")/##g" -e "s#$(literal "${PWD}")/##g" -e "s#$(literal "${HOME}")#~#g" \
    "${MESSAGE_FILE}" >"${MESSAGE_FILE}.public"; then
  mv "${MESSAGE_FILE}.public" "${MESSAGE_FILE}"
fi

if [ "${RUN_REPLAY}" = 1 ] && [ -n "$(git status --porcelain -- docs/replay-results.md)" ]; then
  git add docs/replay-results.md
fi
# This round's UI screenshots, if any (they replace the previous round's).
if [ -d docs/ui-screenshots ] || git ls-files --error-unmatch docs/ui-screenshots >/dev/null 2>&1; then
  git add -A docs/ui-screenshots
fi
git commit -q --allow-empty -F "${MESSAGE_FILE}"
STAGE="at the push of its result commit, which stays on this Mac (the next round pushes it first)"
echo "== 推回 ${BRANCH}"
# The cloud may have pushed commits (docs, fixes) while the round ran: when the push is refused, rebase onto the remote and push
# once more (a result commit touches only docs/replay-results.md and docs/ui-screenshots/, or nothing, so it does not conflict).
if ! git push origin "${BRANCH}"; then
  echo "推送被拒：远端在这期间有新提交，rebase 后再推"
  if ! { git pull --rebase origin "${BRANCH}" && git push origin "${BRANCH}"; }; then
    # A rebase that stopped on a conflict would block the next round's clean-tree check and Roger's own pull.
    [ ! -d "$(git rev-parse --git-path rebase-merge)" ] && [ ! -d "$(git rev-parse --git-path rebase-apply)" ] || git rebase --abort || true
    echo "还是没推上去。结果提交留在这台 Mac 上；下一轮开跑时脚本会先把它推上去，也可以现在手动推：" >&2
    echo "  git pull --rebase origin ${BRANCH} && git push origin ${BRANCH}" >&2
    exit 1
  fi
fi
RESULT_PUSHED=1
# The exit status says whether everything compiled (step 1, and with --compile-only also the Release build); test results are
# in the commit.
if [ "${COMPILE_FAILED}" = 1 ] || { [ "${COMPILE_ONLY}" = 1 ] && [ "${BUILT_CONFIGS}" != " Release" ]; }; then
  echo "编译没过（did not compile）；结果已推回 ${BRANCH}。回到云端会话说一声「Mac 跑完了」即可。" >&2
  exit 1
fi
echo "完成。回到云端会话说一声「Mac 跑完了」即可。"
exit 0
}
