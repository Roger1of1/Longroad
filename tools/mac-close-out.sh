#!/usr/bin/env bash
# owner 的 Mac 上的验证（GitHub 的 macOS runner 2026-10-02 起不可用，docs/progress.md B6）：
#   1. 拉工作分支；2. swift test --no-parallel（--slow 跑全量）；3. 可选：编 app 与 widget、模拟器跑 UI 测试与截图；
#   4. 可选：终版全量回放 --final 四段（第 37 / 37h / 37a / 37ah 节）；5. 结果（docs/replay-results.md、docs/ui-screenshots/）提交、
#   推回工作分支，摘要、失败行、编译错误与警告写在提交信息里。云端会话据此修失败、与 Linux 预览逐数比、合入 main。
#   swift test 链接失败时先留下链接器的原话，再清掉构建产物重编一次（增量构建可能留下引用旧符号的产物），两次的结果都写进提交信息。
#
# 用法（在仓库根目录）：tools/mac-close-out.sh [--with-app] [--ui-tests] [--skip-tests] [--skip-replay] [--slow]
#   --with-app     另编 app 与 widget（要 brew 装 xcodegen）；警告条数也写进提交信息（要求零警告）
#                  Then tools/check-release-harness.sh --no-build checks the Release, Internal and Beta products those builds left
#                  (no DEBUG harness in any shipping variant; every bundle's privacy manifest declares the required-reason APIs its
#                  executable references); its summary and findings go into the commit message
#   --slow         swift test 跑全量（DV_SLOW_TESTS=1，带 .slowGate 的完整版也跑；合入 main 前要这一遍，README「测试」）
#   --ui-tests     另在模拟器上跑 XCUITest（LongroadUITests；含 --with-app）；优先 iPhone 17 Pro，没有就用第一台可用的 iPhone 模拟器
#                  含截图巡览（en、zh-Hans × 浅色 × 默认字号，另加定了深色的站与几张英文深色，约 144 张；全矩阵另设 TEST_RUNNER_DV_SCREENSHOT_TOUR_FULL=1）与无障碍审计，
#                  截图导到 /tmp/longroad-close-out/screenshots，缩小后带回 docs/ui-screenshots/
#                  (with the audit's text evidence: `audit_*_tree`, `audit_*_clipcheck` and `audit_lab`); the audit lab's
#                  `[audit-lab]` lines and the audit's `[clip-check]` lines go into the commit message in sections of their own
#   LONGROAD_BRANCH: the branch to validate (default: the branch checked out on this Mac). `main` is refused: a round
#                  pushes a result commit to the branch it validates, and nothing goes to `main` without Roger's approval.
#   LONGROAD_UI_ONLY: space-separated UI test classes or `Class/testMethod`s to run instead of the whole LongroadUITests suite (a
#                  re-check of the tests a small fix can reach, after a full round); the screenshots it brings back are added to
#                  docs/ui-screenshots/ instead of replacing the last full round's set, and the summary names the subset.
# 要求：macOS + Xcode 26 或更新（Swift 6.2+）。快速套件约 5 分钟、全量约 15 分钟，回放四段在 10 核 Mac 上约 30–40 分钟。
# 只写 docs/replay-results.md、docs/ui-screenshots/ 与 .build/；日志放在 /tmp/longroad-close-out/。报告与截图只有合成数据，不含任何个人健康数据。
# 整个脚本包在 { … } 里：bash 先读完再执行——下面的 git pull 若改了本文件，不会读到半新半旧的内容。
# When the checkout or pull did change this file, the script runs the new copy once (LONGROAD_CLOSE_OUT_REEXEC guards the
# loop), so a round always runs the branch's own script and not the copy it read before the pull.
# 变量一律写成 ${VAR}：macOS 自带的 bash 3.2 会把紧跟在 $VAR 后的全角标点（，（；）当成变量名的一部分。
{
set -euo pipefail

BRANCH=${LONGROAD_BRANCH:-$(git symbolic-ref --quiet --short HEAD || true)}
if [ -z "${BRANCH}" ] || [ "${BRANCH}" = main ]; then
  echo "Name the work branch to validate, for example: LONGROAD_BRANCH=claude/<branch> tools/mac-close-out.sh …" >&2
  echo "(this Mac is on '${BRANCH:-a detached HEAD}'; a round pushes its result commit to the branch, never to main)" >&2
  exit 2
fi
SCRIPT_PATH="tools/mac-close-out.sh"
WITH_APP=0
RUN_UI_TESTS=0
RUN_TESTS=1
RUN_REPLAY=1
SLOW_TESTS=0
for arg in "$@"; do
  case "${arg}" in
    --with-app) WITH_APP=1 ;;
    --ui-tests) WITH_APP=1; RUN_UI_TESTS=1 ;;
    --skip-tests) RUN_TESTS=0 ;;
    --skip-replay) RUN_REPLAY=0 ;;
    --slow) SLOW_TESTS=1 ;;
    *) echo "不认识的参数：${arg}" >&2; exit 2 ;;
  esac
done

if [ "$(uname -s)" != "Darwin" ]; then
  echo "这个脚本要在 Mac 上跑（现在是 $(uname -s)）。" >&2
  exit 1
fi
cd "$(git rev-parse --show-toplevel)"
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
if [ -n "$(git status --porcelain)" ]; then
  echo "工作区有未提交的改动，先提交或 stash 再跑：" >&2
  git status --short >&2
  exit 1
fi

LOG_DIR=/tmp/longroad-close-out
mkdir -p "${LOG_DIR}"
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
HEAD_SHA=$(git rev-parse --short HEAD)
XCODE_VERSION=$(xcodebuild -version 2>/dev/null | head -1 || true)
MAC_INFO="macOS $(sw_vers -productVersion) / ${XCODE_VERSION:-Xcode ?} / $(sysctl -n hw.ncpu) 核"
echo "== ${HEAD_SHA}，${MAC_INFO}"

TEST_SUMMARY="没跑测试"
TEST_FAILURES=""
LINK_DETAILS=""
LINK_RETRY=""
LINK_PATTERN='link command failed|Undefined symbols|duplicate symbol'
if [ "${RUN_TESTS}" = 1 ]; then
  TEST_SCOPE="快速套件"
  if [ "${SLOW_TESTS}" = 1 ]; then
    export DV_SLOW_TESTS=1
    TEST_SCOPE="全量（DV_SLOW_TESTS=1）"
  fi
  echo "== swift test --no-parallel，${TEST_SCOPE}（日志 ${LOG_DIR}/test.log）"
  set +e
  swift test --no-parallel 2>&1 | tee "${LOG_DIR}/test.log"
  TEST_STATUS=${PIPESTATUS[0]}
  set -e
  # 链接失败（第八轮只带回了「link command failed」，缺哪个符号的那几行不含 error: 没带回来）：先留下链接器的原话，再清掉构建产物
  # 重编一次——公共签名中间插了带缺省值的参数时，增量构建可能留下引用旧符号的产物，清干净就好；清干净还不过就是真的缺符号，原话在提交信息里。
  if [ "${TEST_STATUS}" != 0 ] && grep -qE "${LINK_PATTERN}" "${LOG_DIR}/test.log"; then
    LINK_DETAILS=$( (grep -nE -A8 'Undefined symbols|duplicate symbol|ld: |linker command failed' "${LOG_DIR}/test.log" || true) | awk 'NR <= 80')
    echo "== 链接失败：清掉构建产物重编一次（日志 ${LOG_DIR}/test-clean.log）"
    mv "${LOG_DIR}/test.log" "${LOG_DIR}/test-incremental.log"
    swift package clean
    set +e
    swift test --no-parallel 2>&1 | tee "${LOG_DIR}/test.log"
    TEST_STATUS=${PIPESTATUS[0]}
    set -e
    if [ "${TEST_STATUS}" != 0 ] && grep -qE "${LINK_PATTERN}" "${LOG_DIR}/test.log"; then
      LINK_RETRY="清掉构建产物重编之后仍链接失败（下面是重编那一次链接器的原话）"
      LINK_DETAILS=$( (grep -nE -A8 'Undefined symbols|duplicate symbol|ld: |linker command failed' "${LOG_DIR}/test.log" || true) | awk 'NR <= 80')
    else
      LINK_RETRY="增量构建链接失败，清掉构建产物重编之后链接通过（下面是增量那一次链接器的原话）"
    fi
  fi
  TEST_SUMMARY=$(grep -E 'Test run with' "${LOG_DIR}/test.log" | tail -1 || true)
  [ -n "${TEST_SUMMARY}" ] || TEST_SUMMARY="no 'Test run' summary line (the build may have failed)"
  TEST_SUMMARY="${TEST_SCOPE}：${TEST_SUMMARY} (swift test exit status ${TEST_STATUS})"
  if [ "${TEST_STATUS}" != 0 ]; then
    # Swift Testing marks a failure with ✘, or in a terminal that has SF Symbols with a private-use glyph (U+100884) that a ✘
    # pattern misses; the words after it are the same either way. The failing tests come first, so the SwiftData `error:`
    # lines some rounds print by the hundred cannot crowd them out of the 60 lines.
    TEST_FAILURES=$( { grep -nE '✘|Test .*(failed after|recorded an issue)' "${LOG_DIR}/test.log" || true
      grep -nE 'error:' "${LOG_DIR}/test.log" | grep -vE '✘|Test .*(failed after|recorded an issue)' || true; } | awk 'kept++ < 60')
  fi
fi

APP_SUMMARY=""
if [ "${WITH_APP}" = 1 ]; then
  echo "== 编 app 与 widget（日志 ${LOG_DIR}/build.log）"
  command -v xcodegen >/dev/null || brew install xcodegen
  tools/generate-project.sh
  set +e
  xcodebuild build -project Longroad.xcodeproj -scheme Longroad \
    -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO >"${LOG_DIR}/build.log" 2>&1
  set -e
  APP_SUMMARY=$(grep -E 'BUILD (SUCCEEDED|FAILED)' "${LOG_DIR}/build.log" | tail -1 || true)
  [ -n "${APP_SUMMARY}" ] || APP_SUMMARY="没找到 BUILD 结果行"
  APP_WARNINGS=$( (grep -E 'warning:' "${LOG_DIR}/build.log" || true) | sort -u | wc -l | tr -d ' ')
  APP_SUMMARY="${APP_SUMMARY}（警告 ${APP_WARNINGS} 条）"
  APP_ERRORS=$(grep -E 'error:' "${LOG_DIR}/build.log" | sort -u | head -60 || true)
  APP_WARNING_LINES=$(grep -E 'warning:' "${LOG_DIR}/build.log" | sort -u | head -20 || true)
  [ -z "${APP_ERRORS}" ] || echo "${APP_ERRORS}"
  # The three shipping variants (docs/plans/2026-10-22-public-release-apple-watch-only.md, sections 5 and 9): Release is the public
  # App Store build (no WHOOP, with the purchase), Internal is Release + LONGROAD_WHOOP + LONGROAD_FREE, Beta is Release +
  # LONGROAD_FREE (no purchase, for TestFlight). All must build with zero warnings.
  BUILT_CONFIGS=""
  for CONFIG in Release Internal Beta; do
    echo "== 编 app 与 widget（${CONFIG}，日志 ${LOG_DIR}/build-${CONFIG}.log）"
    set +e
    xcodebuild build -project Longroad.xcodeproj -scheme Longroad -configuration "${CONFIG}" \
      -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO >"${LOG_DIR}/build-${CONFIG}.log" 2>&1
    set -e
    CONFIG_RESULT=$(grep -E 'BUILD (SUCCEEDED|FAILED)' "${LOG_DIR}/build-${CONFIG}.log" | tail -1 || true)
    [ -n "${CONFIG_RESULT}" ] || CONFIG_RESULT="没找到 BUILD 结果行"
    case "${CONFIG_RESULT}" in
      *"BUILD SUCCEEDED"*) BUILT_CONFIGS="${BUILT_CONFIGS} ${CONFIG}" ;;
    esac
    CONFIG_WARNINGS=$( (grep -E 'warning:' "${LOG_DIR}/build-${CONFIG}.log" || true) | sort -u | wc -l | tr -d ' ')
    APP_SUMMARY="${APP_SUMMARY}; ${CONFIG}: ${CONFIG_RESULT}（警告 ${CONFIG_WARNINGS} 条）"
    CONFIG_ERRORS=$(grep -E 'error:' "${LOG_DIR}/build-${CONFIG}.log" | sort -u | head -30 || true)
    if [ -n "${CONFIG_ERRORS}" ]; then
      echo "${CONFIG_ERRORS}"
      APP_ERRORS="${APP_ERRORS}${APP_ERRORS:+
}${CONFIG_ERRORS}"
    fi
    CONFIG_WARNING_LINES=$(grep -E 'warning:' "${LOG_DIR}/build-${CONFIG}.log" | sort -u | head -10 || true)
    if [ -n "${CONFIG_WARNING_LINES}" ]; then
      APP_WARNING_LINES="${APP_WARNING_LINES}${APP_WARNING_LINES:+
}${CONFIG_WARNING_LINES}"
    fi
  done
  # The release harness check on the products just built (docs/release/app-store-submission.md, section 8): no DEBUG harness in
  # any shipping variant, and a privacy manifest in each bundle that declares the required-reason APIs its executable references.
  # A variant whose build failed is not checked (its product would be an older one); the summary names it.
  HARNESS_SUMMARY="not run: no shipping variant built"
  if [ -n "${BUILT_CONFIGS}" ]; then
    echo "== Release harness check (${BUILT_CONFIGS# }; log ${LOG_DIR}/release-harness.log)"
    set +e
    # shellcheck disable=SC2086 # BUILT_CONFIGS is a list of configuration names.
    tools/check-release-harness.sh --no-build ${BUILT_CONFIGS} >"${LOG_DIR}/release-harness.log" 2>&1
    HARNESS_STATUS=$?
    set -e
    HARNESS_SUMMARY=$(grep -E '^Release harness:' "${LOG_DIR}/release-harness.log" | tail -1 || true)
    [ -n "${HARNESS_SUMMARY}" ] || HARNESS_SUMMARY="Release harness: no summary line"
    HARNESS_SUMMARY="${HARNESS_SUMMARY} (exit status ${HARNESS_STATUS})"
    # The findings, and what each bundle references and declares, at most 40 lines.
    HARNESS_LINES=$( (grep -E '^(FAIL |   [A-Za-z]+: )' "${LOG_DIR}/release-harness.log" || true) | awk 'NR <= 40')
  fi
  for CONFIG in Release Internal Beta; do
    case " ${BUILT_CONFIGS} " in
      *" ${CONFIG} "*) ;;
      *) HARNESS_SUMMARY="${HARNESS_SUMMARY}; ${CONFIG} not checked (its build failed)" ;;
    esac
  done
fi

UI_SUMMARY=""
UI_FAILURES=""
AUDIT_LAB=""
CLIP_CHECKS=""
if [ "${RUN_UI_TESTS}" = 1 ]; then
  SIM_NAME="iPhone 17 Pro"
  SIMULATORS=$(xcrun simctl list devices available)
  if ! grep -qF "${SIM_NAME} (" <<<"${SIMULATORS}"; then
    SIM_NAME=$(sed -nE 's/^ +(iPhone[^(]*[^ (]) +\(.*/\1/p' <<<"${SIMULATORS}" | awk 'NR == 1')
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
  # shellcheck disable=SC2086 # UI_ONLY_ARGS is a list of separate arguments.
  xcodebuild test -project Longroad.xcodeproj -scheme Longroad -destination "platform=iOS Simulator,name=${SIM_NAME}" \
    ${UI_ONLY_ARGS} -resultBundlePath "${RESULT_BUNDLE}" >"${LOG_DIR}/ui-tests.log" 2>&1
  set -e
  UI_SUMMARY=$(grep -E 'TEST (SUCCEEDED|FAILED)|Executed [0-9]+ test' "${LOG_DIR}/ui-tests.log" | tail -2 | tr '\n' ' ' || true)
  [ -n "${UI_SUMMARY}" ] || UI_SUMMARY="没找到 TEST 结果行（可能没编过）"
  [ -z "${LONGROAD_UI_ONLY:-}" ] || UI_SUMMARY="only ${LONGROAD_UI_ONLY}: ${UI_SUMMARY}"
  # 无障碍审计的问题也是失败行（阶段 6 Task 13；每条带元素），条数可能多：留 200 行。
  UI_FAILURES=$( (grep -E 'error:|failed \(' "${LOG_DIR}/ui-tests.log" || true) | sort -u | awk 'NR <= 200')
  # Audit lab report (UITests/AuditLabTests prints lines starting with "[audit-lab]"): anything before the tag is cut off, repeats
  # are dropped in order, at most 120 lines (awk reads everything, so nothing upstream is cut short under pipefail).
  AUDIT_LAB=$( (grep -F '[audit-lab]' "${LOG_DIR}/ui-tests.log" || true) | sed 's/^.*\[audit-lab\]/[audit-lab]/' \
    | awk '!seen[$0]++ && kept++ < 120' || true)
  # Large-size measurements of the texts the audit reported as clipped (UITests/AccessibilityAuditTests prints lines starting
  # with "[clip-check]"): same handling, at most 120 lines.
  CLIP_CHECKS=$( (grep -F '[clip-check]' "${LOG_DIR}/ui-tests.log" || true) | sed 's/^.*\[clip-check\]/[clip-check]/' \
    | awk '!seen[$0]++ && kept++ < 120' || true)
  # 截图巡览与审计证据的附件导出成文件、按附件名改名（`<屏>_<语言>_<深浅>_<字号>`、`audit_<测试>_<遍>`）。导不出来不影响其余步骤。
  if [ -d "${RESULT_BUNDLE}" ]; then
    mkdir -p "${SCREENSHOT_DIR}"
    xcrun xcresulttool export attachments --path "${RESULT_BUNDLE}" --output-path "${SCREENSHOT_DIR}" >/dev/null 2>&1 || true
    python3 tools/name-screenshots.py "${SCREENSHOT_DIR}" || true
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
    UI_SUMMARY="${UI_SUMMARY}；截图 ${SCREENSHOT_COUNT} 张在 ${SCREENSHOT_DIR}"
    # 截图随结果提交带回云端（2026-10-08：owner 不再手动发截图）：缩到长边 1000 像素放进 docs/ui-screenshots/，每轮先清掉上一轮的。
    # 只有 UI 测试的合成数据。缺省巡览（约 144 张）连同审计证据全带；全矩阵巡览（TEST_RUNNER_DV_SCREENSHOT_TOUR_FULL=1）且多于 60 张时
    # 只带审计证据（audit_*）与失败附件（failure_*）；用 DV_SCREENSHOT_TOUR_ONLY 缩到几站的全矩阵不多于 60 张，照样全带。
    # A subset run (LONGROAD_UI_ONLY) adds its shots to the last full round's set instead of replacing it, and a round that
    # brought back no shot at all (the UI build failed, or the export did) keeps the last set rather than committing its removal.
    [ -n "${LONGROAD_UI_ONLY:-}" ] || [ "${SCREENSHOT_COUNT}" = 0 ] || rm -rf docs/ui-screenshots
    mkdir -p docs/ui-screenshots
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
    CARRIED=$(find docs/ui-screenshots -name '*.png' | wc -l | tr -d ' ')
    UI_SUMMARY="${UI_SUMMARY}；带回 ${CARRIED} 张（docs/ui-screenshots/）"
  fi
fi

if [ "${RUN_REPLAY}" = 1 ]; then
  echo "== 终版全量回放（--final 四段，日志 ${LOG_DIR}/replay.log）"
  : >"${LOG_DIR}/replay.log"
  REPLAY_FAILED=""
  for preset in full holdout apple apple-holdout; do
    echo "-- --final --preset ${preset}"
    # A failed preset is reported in the result commit instead of stopping the script, which would lose the test results above.
    set +e
    swift run -c release EngineReplayCLI --final --preset "${preset}" --output docs/replay-results.md 2>&1 | tee -a "${LOG_DIR}/replay.log"
    REPLAY_STATUS=${PIPESTATUS[0]}
    set -e
    [ "${REPLAY_STATUS}" = 0 ] || REPLAY_FAILED="${REPLAY_FAILED}${REPLAY_FAILED:+, }${preset} (exit status ${REPLAY_STATUS})"
  done
  git --no-pager diff --stat -- docs/replay-results.md
fi

echo "== 摘要"
echo "测试：${TEST_SUMMARY}"
[ -z "${APP_SUMMARY}" ] || echo "app：${APP_SUMMARY}"
[ -z "${HARNESS_SUMMARY:-}" ] || echo "${HARNESS_SUMMARY}"
[ -z "${UI_SUMMARY}" ] || echo "UI 测试：${UI_SUMMARY}"
[ -z "${TEST_FAILURES}" ] || { echo "失败的行（前 60）："; echo "${TEST_FAILURES}"; }
[ -z "${LINK_RETRY}" ] || { echo "${LINK_RETRY}："; echo "${LINK_DETAILS}"; }

MESSAGE_FILE="${LOG_DIR}/commit-message.txt"
{
  if [ "${RUN_REPLAY}" = 1 ]; then
    echo "docs(replay): final replay of section 37 on Roger's Mac (${BRANCH} at ${HEAD_SHA}; --final full / holdout / apple / apple-holdout)"
  else
    echo "docs(progress): Mac validation results (${BRANCH} at ${HEAD_SHA})"
  fi
  echo
  echo "Mac：${MAC_INFO}"
  echo "swift test：${TEST_SUMMARY}"
  [ -z "${APP_SUMMARY}" ] || echo "app 与 widget：${APP_SUMMARY}"
  [ -z "${HARNESS_SUMMARY:-}" ] || echo "${HARNESS_SUMMARY}"
  [ -z "${UI_SUMMARY}" ] || echo "UI 测试：${UI_SUMMARY}"
  [ -z "${REPLAY_FAILED:-}" ] || echo "Replay presets that failed: ${REPLAY_FAILED} (log ${LOG_DIR}/replay.log)"
  if [ -n "${TEST_FAILURES}" ]; then
    echo
    echo "失败的行（前 60）："
    echo "${TEST_FAILURES}"
  fi
  if [ -n "${LINK_RETRY}" ]; then
    echo
    echo "${LINK_RETRY}："
    echo "${LINK_DETAILS}"
  fi
  if [ -n "${APP_ERRORS:-}" ]; then
    echo
    echo "app 编译错误（去重，前 60）："
    echo "${APP_ERRORS}"
  fi
  if [ -n "${APP_WARNING_LINES:-}" ]; then
    echo
    echo "app 警告（去重，前 20）："
    echo "${APP_WARNING_LINES}"
  fi
  if [ -n "${HARNESS_LINES:-}" ]; then
    echo
    echo "Release harness (tools/check-release-harness.sh; findings start with FAIL; at most 40 lines):"
    echo "${HARNESS_LINES}"
  fi
  if [ -n "${UI_FAILURES}" ]; then
    echo
    echo "UI 测试失败的行（前 200）："
    echo "${UI_FAILURES}"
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

if [ "${RUN_REPLAY}" = 1 ] && [ -n "$(git status --porcelain -- docs/replay-results.md)" ]; then
  git add docs/replay-results.md
fi
# 这一轮的 UI 截图（有就带上；上一轮的会被换掉）。
if [ -d docs/ui-screenshots ] || git ls-files --error-unmatch docs/ui-screenshots >/dev/null 2>&1; then
  git add -A docs/ui-screenshots
fi
git commit -q --allow-empty -F "${MESSAGE_FILE}"
echo "== 推回 ${BRANCH}"
# 跑的这段时间云端可能又推了提交（文档、修复）：被拒就 rebase 到远端再推一次（结果提交只动 docs/replay-results.md、docs/ui-screenshots/ 或是空提交，不会撞）。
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
echo "完成。回到云端会话说一声「Mac 跑完了」即可。"
exit 0
}
