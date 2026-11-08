#!/usr/bin/env bash
# Crash triage for `swift test` (tools/mac-close-out.sh runs it after a run that crashed or never printed its summary; it works on
# Linux too, where `ulimit -s 512` reproduces the 512 KB worker-thread stacks of Apple platforms). SwiftPM links every test
# target into one test process, so one crash ends every target's results; this names what was running and gets the other
# targets' results back.
#
#   tools/swift-test-triage.sh unfinished LOG
#       The Swift Testing suites and tests that printed "started" and never "passed", "failed" or "skipped", in the order they
#       started, one per line ("Suite …", "Test …"). Under --no-parallel the last of them is the one in flight when the process
#       died. A parameterized test's cases print no end line in the default output, so they are not listed; their test is.
#   tools/swift-test-triage.sh signal LOG
#       The signal SwiftPM reported ("error: Exited with unexpected signal code 10" gives "10 (SIGBUS)"), or nothing.
#   tools/swift-test-triage.sh crash-report SINCE DEST_DIR
#       macOS: copies the newest test-process crash report in ~/Library/Logs/DiagnosticReports that is newer than the file SINCE
#       (swiftpm-testing-helper, xctest or *PackageTests; it can take ReportCrash a few seconds to write it, so this waits up to
#       30 s) into DEST_DIR, and prints the copy's path, the exception and the crashed thread's first 30 frames. Nothing when
#       there is none.
#   tools/swift-test-triage.sh rerun LOG_DIR [swift test arguments]
#       Runs every test target of the package in the current directory in its own process, one after the other:
#       `swift test --skip-build --no-parallel --filter '^<Target>\.'` (a Swift Testing ID starts with its module's name, e.g.
#       `FigureRigTests.ActionPlayerTests/deterministic()`), each with its log at LOG_DIR/test-<Target>.log. Swift Testing's
#       console output names no target, so the ones that finished before the crash cannot be told apart and every target is
#       re-run; the build is not repeated. Prints one line per target (its "Test run with …" summary, or the signal and the test
#       in flight) and a last line that sums up. Exit status 0 when every target finished with its summary and passed.
#
# Written for the bash 3.2 that macOS ships (no associative arrays, no empty-array expansion under `set -u`).
set -euo pipefail

usage() {
  echo "usage: tools/swift-test-triage.sh unfinished LOG | signal LOG | crash-report SINCE DEST_DIR | rerun LOG_DIR [args]" >&2
  exit 2
}

# ANSI colour sequences off, so the words can be matched (the symbols before them differ between terminals).
plain() {
  LC_ALL=C sed -E $'s/\x1b\\[[0-9;]*[A-Za-z]//g' "$1"
}

unfinished() {
  plain "$1" | LC_ALL=C awk '
    / Test case passing / { next }
    /Test run (started\.|with [0-9])/ { next }
    {
      line = $0
      p = index(line, "Test "); kind = "Test"
      q = index(line, "Suite ")
      if (q > 0 && (p == 0 || q < p)) { p = q; kind = "Suite" }
      if (p == 0) next
      rest = substr(line, p + length(kind) + 1)
      if (rest ~ / started\.$/) {
        name = kind " " substr(rest, 1, length(rest) - length(" started."))
        open[name]++
        if (!(name in seen)) { seen[name] = 1; order[++n] = name }
        next
      }
      if (match(rest, / (passed|failed) after /) || match(rest, / skipped(\.|:)/)) {
        name = substr(rest, 1, RSTART - 1)
        sub(/ with [0-9]+ test cases?$/, "", name)
        name = kind " " name
        if (open[name] > 0) open[name]--
      }
    }
    END { for (i = 1; i <= n; i++) if (open[order[i]] > 0) print order[i] }'
}

signal_of() {
  local code name
  code=$( (plain "$1" | grep -oE 'unexpected signal code [0-9]+' || true) | tail -1 | awk '{ print $NF }')
  [ -n "${code}" ] || return 0
  case "${code}" in
    4) name=SIGILL ;;
    5) name=SIGTRAP ;;
    6) name=SIGABRT ;;
    9) name=SIGKILL ;;
    10) name=SIGBUS ;;
    11) name=SIGSEGV ;;
    *) name="" ;;
  esac
  echo "${code}${name:+ (${name})}"
}

crash_report() {
  local since=$1 dest=$2 dir="${HOME}/Library/Logs/DiagnosticReports" report="" waited=0
  [ -d "${dir}" ] || return 0
  while [ -z "${report}" ] && [ "${waited}" -le 30 ]; do
    # Newest first; the first that is newer than SINCE.
    report=$( (ls -t "${dir}" 2>/dev/null || true) | (grep -E '^(swiftpm-testing-helper|xctest|.*PackageTests)' || true) \
      | while IFS= read -r f; do if [ "${dir}/${f}" -nt "${since}" ]; then echo "${dir}/${f}"; break; fi; done)
    if [ -z "${report}" ]; then
      sleep 5
      waited=$((waited + 5))
    fi
  done
  [ -n "${report}" ] || return 0
  mkdir -p "${dest}"
  cp "${report}" "${dest}/"
  echo "crash report: ${dest}/$(basename "${report}")"
  # An .ips file is a JSON header line followed by a JSON body (macOS 12 and later); an older .crash file is text.
  python3 -I - "${report}" <<'PY' || sed -n '1,60p' "${report}"
import json, sys
text = open(sys.argv[1], encoding="utf-8", errors="replace").read()
header, _, body = text.partition("\n")
report = json.loads(body)
exception = report.get("exception", {})
print("exception: %s %s %s" % (exception.get("type", "?"), exception.get("signal", ""), exception.get("subtype", "")))
images = report.get("usedImages", [])
index = report.get("faultingThread", 0)
thread = report.get("threads", [])[index]
print("crashed thread %d%s%s, first 30 of %d frames:" % (
    index, (" " + thread["name"]) if thread.get("name") else "", (" (queue " + thread["queue"] + ")") if thread.get("queue") else "",
    len(thread.get("frames", []))))
for number, frame in enumerate(thread.get("frames", [])[:30]):
    at = frame.get("imageIndex")
    image = images[at].get("name", "?") if isinstance(at, int) and 0 <= at < len(images) else "?"
    print("  %2d %-28s %s" % (number, image, frame.get("symbol", "0x%x" % frame.get("imageOffset", 0))))
PY
}

test_targets() {
  local json
  if json=$(swift package dump-package 2>/dev/null) && [ -n "${json}" ]; then
    python3 -I -c 'import json, sys
for target in json.load(sys.stdin)["targets"]:
    if target["type"] == "test":
        print(target["name"])' <<<"${json}"
    return 0
  fi
  # Without SwiftPM's view of the manifest: the folders under Tests/ that hold tests (TestSupport is a library).
  find Tests -mindepth 1 -maxdepth 1 -type d ! -name TestSupport -exec basename {} \; | sort
}

rerun() {
  local dir=$1 target log status summary sig inflight ran=0 clean=0 failed="" crashed="" tests=0 count
  shift
  mkdir -p "${dir}"
  for target in $(test_targets); do
    log="${dir}/test-${target}.log"
    set +e
    swift test --skip-build --no-parallel --filter "^${target}\\." ${1+"$@"} >"${log}" 2>&1
    status=$?
    set -e
    ran=$((ran + 1))
    summary=$( (plain "${log}" | grep -E 'Test run with [0-9]+ test' || true) | tail -1 | sed -E 's/^.*(Test run with)/\1/')
    if [ -n "${summary}" ]; then
      count=$(sed -E 's/^Test run with ([0-9]+) test.*/\1/' <<<"${summary}")
      tests=$((tests + count))
      if [ "${status}" = 0 ]; then
        clean=$((clean + 1))
      else
        failed="${failed}${failed:+, }${target}"
      fi
      echo "${target}: ${summary} (exit status ${status})"
    else
      sig=$(signal_of "${log}")
      inflight=$(unfinished "${log}" | awk 'NR > 1 { printf " > " } { printf "%s", $0 }')
      crashed="${crashed}${crashed:+, }${target}"
      echo "${target}: ended without its summary (exit status ${status}${sig:+, signal ${sig}})${inflight:+; in flight: ${inflight}}"
    fi
  done
  echo "Per-target re-runs: ${ran} targets, ${clean} passed, ${tests} tests reported${failed:+; failed: ${failed}}${crashed:+; ended without a summary: ${crashed}}"
  [ -z "${failed}${crashed}" ]
}

[ $# -ge 2 ] || usage
command=$1
shift
case "${command}" in
  unfinished) unfinished "$1" ;;
  signal) signal_of "$1" ;;
  crash-report) [ $# = 2 ] || usage; crash_report "$1" "$2" ;;
  rerun) rerun "$@" ;;
  *) usage ;;
esac
