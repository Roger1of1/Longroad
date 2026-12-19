#!/usr/bin/env bash
# Archive a shipping scheme and upload it to TestFlight, from the Mac (8 November 2026). The upload of 3 November 2026 failed on
# the command line with "Failed to find an account with App Store Connect access" (a session without Xcode's account token), and
# Roger finished it in the Organizer; an App Store Connect API key on the Mac removes the need for that account.
#
# Usage (at the repository root, on a clean checkout of the commit to ship):
#   tools/testflight-upload.sh [--scheme "Longroad Beta"] [--archive-only] [--external]
#     --scheme NAME     "Longroad Beta" (default: Release + LONGROAD_FREE, no purchase), "Longroad Internal" (Internal: + WHOOP,
#                       TestFlight Internal Only, never App Review) or "Longroad" (Release, the App Store build)
#     --archive-only    archive and check, then stop with the Organizer open at the archive and its steps printed (also what
#                       happens when no API key is set up; LONGROAD_NO_ORGANIZER=1 leaves the Organizer closed)
#     --external        let the build go to external TestFlight groups (the pilot's "Pilot" group; Beta App Review first);
#                       default: TestFlight Internal Only. Not for "Longroad Internal"
#
# Steps:
#   1. tools/generate-project.sh with LONGROAD_REQUIRE_UPLOADABLE=1: the build number must be above the floor in
#      docs/release/builds.md (LONGROAD_BUILD_NUMBER sets it; a shallow clone is refused);
#   2. `xcodebuild archive` for generic iOS into ~/Library/Developer/Xcode/Archives/<date>/, where Xcode's Organizer lists it;
#   3. tools/check-release-harness.sh --app on the archived app (no DEBUG harness, complete privacy manifests); a finding stops;
#   4. with a key: `xcodebuild -exportArchive` with tools/release/ExportOptions-testflight.plist (destination upload), authenticated
#      by the key; without one, or with --archive-only: the Organizer, opened at the archive, and its steps;
#   5. prints the row for docs/release/builds.md (add it in the commit that records the upload);
#   6. on every way out, a stop before anything is built included, tools/mac-report.sh pushes one empty commit to the work
#      branch that says how far the script got, with the row after a good archive (19 December 2026: the script pushed
#      nothing until then, and for two days the record spoke of an archive that had never been made). It cannot see an upload
#      made by hand in the Organizer. LONGROAD_NO_REPORT=1 turns it off.
#
# The App Store Connect API key (App Store Connect → Users and Access → Integrations → Team Keys, role App Manager; a key of its
# own for uploads) stays on the Mac and never in the repository:
#   ~/.appstoreconnect/private_keys/AuthKey_<KEY ID>.p8      chmod 600
#   ~/.config/longroad/asc.env                               not secret: ASC_KEY_ID=<KEY ID>, ASC_ISSUER_ID=<issuer UUID>, and
#                                                            optionally LONGROAD_TEAM_ID=<team ID> (one KEY=value per line)
# ASC_KEY_ID, ASC_ISSUER_ID and DEVELOPMENT_TEAM in the environment win over the file. Without a team ID the team of the first
# "Apple Development" (else "Apple Distribution") certificate in the keychain is used.
# Logs: "/Volumes/Longroad Build/close-out-logs" when that volume is mounted, else ~/longroad-close-out-logs, as
#   upload-<date>-<time>-<commit>/ (LONGROAD_LOG_ROOT wins). Written for the bash 3.2 macOS ships.
# The T7's volume (LONGROAD_BUILD_VOLUME, default "/Volumes/Longroad Build"): before anything is built, tools/mac-build-volume.sh
#   has it mounted and readable, as tools/mac-close-out.sh does: it mounts the T7's image, and repairs a dead mount left when
#   the T7 drops off and comes back (28 November 2026). When it cannot be had, the script stops if LONGROAD_DERIVED_DATA or
#   LONGROAD_LOG_ROOT points into it, and otherwise uses the Mac's own disk.
# Build cache: "/Volumes/Longroad Build/DerivedData-LongroadCloseOut" when that volume is mounted, else Xcode's default
#   DerivedData (LONGROAD_DERIVED_DATA wins). Only the
#   archive itself goes to the Mac's own disk, where the Organizer lists it. tools/mac-disk-room.sh checks that disk first and
#   stops the script when it has under 1.5 GB free after clearing the regenerable caches (LONGROAD_ARCHIVE_MIN_FREE_MB sets
#   the floor). After a good archive, the older Longroad archives move to "/Volumes/Longroad Build/Xcode Archives (from the
#   Mac)/<date>/" on the T7, and the newest two stay in the Organizer (Roger, 25 November 2026: "把多余的放在t7").
#   First of all it takes the Mac's build lock (tools/mac-build-lock.sh, 27 November 2026), and stops while a round or a widget
#   check is building with the same cache.
set -euo pipefail

# The outcome goes to the work branch by itself (tools/mac-report.sh, 19 December 2026; step 6 above), from the script's first
# line on: an argument it does not know is an outcome too. STAGE is how far the script got, in words; NOTES are the lines it
# leaves for the report (the archive's name, the row). The report never changes this script's exit status.
STAGE="stopped at its start: an argument or the scheme was refused (the line is on the terminal)"
NOTES=""
report_outcome() {
  local status=$?
  trap - EXIT
  case "${status}" in
    129) STAGE="${STAGE} (the terminal was closed)" ;;
    130) STAGE="${STAGE} (stopped with ^C)" ;;
    143) STAGE="${STAGE} (terminated)" ;;
  esac
  if [ -f tools/mac-report.sh ] && [ "$(uname -s)" = Darwin ]; then
    if [ -n "${NOTES}" ] && [ -n "${LOG_DIR:-}" ] && [ -d "${LOG_DIR:-}" ]; then
      printf '%s\n' "${NOTES}" >"${LOG_DIR}/report-notes.txt" || true
    fi
    LONGROAD_REPORT_REDACT="${TEAM:-} ${KEY_ID:-} ${ISSUER_ID:-} ${LONGROAD_REPORT_REDACT:-}" \
      bash tools/mac-report.sh testflight-upload "${status}" "${STAGE}" "${LOG_DIR:-}" || true
  fi
  exit "${status}"
}
trap report_outcome EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

SCHEME="Longroad Beta"
ARCHIVE_ONLY=0
EXTERNAL=0
while [ $# -gt 0 ]; do
  case "$1" in
    --scheme)
      [ $# -ge 2 ] || { echo "testflight-upload: --scheme needs a name" >&2; exit 2; }
      SCHEME=$2
      shift
      ;;
    --archive-only) ARCHIVE_ONLY=1 ;;
    --external) EXTERNAL=1 ;;
    *) echo "testflight-upload: unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done
case "${SCHEME}" in
  "Longroad") CONFIG=Release ;;
  "Longroad Internal") CONFIG=Internal ;;
  "Longroad Beta") CONFIG=Beta ;;
  *) echo "testflight-upload: the scheme is \"Longroad Beta\", \"Longroad Internal\" or \"Longroad\", not \"${SCHEME}\"" >&2; exit 2 ;;
esac
if [ "${CONFIG}" = Internal ] && [ "${EXTERNAL}" = 1 ]; then
  echo "testflight-upload: the Internal build (WHOOP) is TestFlight Internal Only; --external is for Beta or Release" >&2
  exit 2
fi
if [ "$(uname -s)" != Darwin ]; then
  echo "testflight-upload: run this on the Mac (this is $(uname -s))" >&2
  exit 1
fi
cd "$(git rev-parse --show-toplevel)"
STAGE="stopped before anything was built"
# The Mac fully awake until the archive ends (tools/mac-stay-awake.sh, 30 November 2026).
bash tools/mac-stay-awake.sh testflight-upload "$$" || true
# One Longroad build at a time on this Mac (tools/mac-build-lock.sh, 27 November 2026): the archive builds with the rounds' cache.
STAGE="nothing built: this Mac's build lock is held (another round, widget check or archive is running)"
bash tools/mac-build-lock.sh testflight-upload "$$" || exit 1
STAGE="nothing built: the checkout has uncommitted changes"
if [ -n "$(git status --porcelain)" ]; then
  echo "testflight-upload: the checkout has uncommitted changes; an upload is built from a commit:" >&2
  git status --short >&2
  exit 1
fi
SHA=$(git rev-parse --short HEAD)
BRANCH=$(git symbolic-ref --quiet --short HEAD || echo "detached")
# The logs and the build cache go to Roger's T7 build-cache volume when it is mounted, as tools/mac-close-out.sh and
# tools/widget-sim-check.sh do (20 November 2026: the Mac's own disk is nearly full); LONGROAD_LOG_ROOT and
# LONGROAD_DERIVED_DATA win. The build cache moved there on 24 November 2026: the Beta archive from b02b1d52 built in Xcode's
# default DerivedData on the Mac's own disk, filled it and failed three times. tools/mac-build-volume.sh, after the lock and
# before anything is built, mounts the T7's image and repairs a dead mount (28 November 2026); a variable that points into a
# volume that cannot be had stops the script here, not later on a mkdir.
BUILD_VOLUME=${LONGROAD_BUILD_VOLUME:-"/Volumes/Longroad Build"}
VOLUME_READY=0
STAGE="nothing built: the T7's build volume cannot be used, and a variable points into it"
if bash tools/mac-build-volume.sh testflight-upload; then
  VOLUME_READY=1
else
  NEEDS_VOLUME=""
  for wanted in "LONGROAD_DERIVED_DATA=${LONGROAD_DERIVED_DATA:-}" "LONGROAD_LOG_ROOT=${LONGROAD_LOG_ROOT:-}"; do
    case "${wanted#*=}" in
      "${BUILD_VOLUME}" | "${BUILD_VOLUME}"/*) NEEDS_VOLUME="${NEEDS_VOLUME} ${wanted%%=*}" ;;
    esac
  done
  if [ -n "${NEEDS_VOLUME}" ]; then
    echo "testflight-upload: nothing was built. Pointing into ${BUILD_VOLUME}, which cannot be used now:${NEEDS_VOLUME}." >&2
    echo "  The lines above say why." >&2
    exit 1
  fi
fi
DEFAULT_DERIVED_DATA=""
if [ "${VOLUME_READY}" = 1 ]; then
  DEFAULT_LOG_ROOT="${BUILD_VOLUME}/close-out-logs"
  DEFAULT_DERIVED_DATA="${BUILD_VOLUME}/DerivedData-LongroadCloseOut"
else
  DEFAULT_LOG_ROOT="${HOME}/longroad-close-out-logs"
  if [ -z "${LONGROAD_DERIVED_DATA:-}" ]; then
    echo "testflight-upload: warning: ${BUILD_VOLUME} cannot be used; the archive builds in Xcode's default DerivedData on the Mac's own disk" >&2
  fi
fi
STAGE="nothing built: the log folder could not be made"
LOG_DIR="${LONGROAD_LOG_ROOT:-${DEFAULT_LOG_ROOT}}/upload-$(date +%Y%m%d-%H%M%S)-${SHA}"
mkdir -p "${LOG_DIR}"
DERIVED_DATA_DIR=${LONGROAD_DERIVED_DATA:-${DEFAULT_DERIVED_DATA}}
DERIVED_ARGS=()
if [ -n "${DERIVED_DATA_DIR}" ]; then
  DERIVED_ARGS=(-derivedDataPath "${DERIVED_DATA_DIR}")
fi
# The archive itself (the app, the widget and their symbols, a few hundred MB) is written on the Mac's own disk, where the
# Organizer lists it: stop before building anything when that disk has too little room.
STAGE="nothing built: too little room on the Mac's own disk"
if ! bash tools/mac-disk-room.sh testflight-upload "${LONGROAD_ARCHIVE_MIN_FREE_MB:-1536}"; then
  echo "testflight-upload: nothing was built" >&2
  exit 1
fi

# The non-secret IDs: the environment first, then ~/.config/longroad/asc.env (read, not sourced).
STAGE="nothing built: no signing team (DEVELOPMENT_TEAM, or LONGROAD_TEAM_ID in ~/.config/longroad/asc.env)"
CONFIG_FILE="${HOME}/.config/longroad/asc.env"
config_value() {
  [ -f "${CONFIG_FILE}" ] || return 0
  sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*[\"']\{0,1\}\([^\"'[:space:]]*\)[\"']\{0,1\}[[:space:]]*\$/\1/p" "${CONFIG_FILE}" | tail -1
}
KEY_ID=${ASC_KEY_ID:-$(config_value ASC_KEY_ID)}
ISSUER_ID=${ASC_ISSUER_ID:-$(config_value ASC_ISSUER_ID)}
TEAM=${DEVELOPMENT_TEAM:-$(config_value LONGROAD_TEAM_ID)}
if [ -z "${TEAM}" ]; then
  for kind in "Apple Development" "Apple Distribution"; do
    TEAM=$( (security find-certificate -c "${kind}" -p 2>/dev/null || true) | (openssl x509 -noout -subject 2>/dev/null || true) \
      | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p' | head -1)
    [ -z "${TEAM}" ] || break
  done
fi
if [ -z "${TEAM}" ]; then
  echo "testflight-upload: no signing team: set DEVELOPMENT_TEAM, or LONGROAD_TEAM_ID in ${CONFIG_FILE} (Xcode → Settings → Accounts)" >&2
  exit 1
fi
KEY_PATH=""
if [ -n "${KEY_ID}" ] && [ -n "${ISSUER_ID}" ] && [ -f "${HOME}/.appstoreconnect/private_keys/AuthKey_${KEY_ID}.p8" ]; then
  KEY_PATH="${HOME}/.appstoreconnect/private_keys/AuthKey_${KEY_ID}.p8"
  MODE=$(stat -f %Lp "${KEY_PATH}" 2>/dev/null || echo "")
  case "${MODE}" in
    600 | 400) ;;
    *) echo "testflight-upload: warning: ${KEY_PATH} is readable by others (mode ${MODE:-unknown}); chmod 600 it" >&2 ;;
  esac
fi
AUTH_ARGS=()
if [ -n "${KEY_PATH}" ]; then
  AUTH_ARGS=(-authenticationKeyPath "${KEY_PATH}" -authenticationKeyID "${KEY_ID}" -authenticationKeyIssuerID "${ISSUER_ID}")
fi

echo "== ${SCHEME} (${CONFIG}) from ${BRANCH} at ${SHA}; team ${TEAM}; logs ${LOG_DIR}"
STAGE="nothing built: the project was not generated (xcodegen, or a build number that is not above the floor in docs/release/builds.md)"
command -v xcodegen >/dev/null || brew install xcodegen
LONGROAD_REQUIRE_UPLOADABLE=1 DEVELOPMENT_TEAM="${TEAM}" tools/generate-project.sh
STAGE="nothing built: the version and the build number could not be read from the generated project"
SETTINGS=$(xcodebuild -project Longroad.xcodeproj -scheme "${SCHEME}" -configuration "${CONFIG}" -destination 'generic/platform=iOS' \
  -showBuildSettings 2>/dev/null)
setting() { awk -F ' = ' -v key="$1" '$1 ~ "^ *" key "$" { print $2; exit }' <<<"${SETTINGS}"; }
VERSION=$(setting MARKETING_VERSION)
BUILD=$(setting CURRENT_PROJECT_VERSION)
if [ -z "${VERSION}" ] || [ -z "${BUILD}" ]; then
  echo "testflight-upload: could not read the version and build number from the generated project" >&2
  exit 1
fi
ARCHIVE_DIR="${HOME}/Library/Developer/Xcode/Archives/$(date +%Y-%m-%d)"
ARCHIVE="${ARCHIVE_DIR}/Longroad ${CONFIG} ${VERSION} (${BUILD}) ${SHA}.xcarchive"
STAGE="nothing built: an archive of ${CONFIG} ${VERSION} (${BUILD}) from ${SHA} exists already"
if [ -e "${ARCHIVE}" ]; then
  echo "testflight-upload: ${ARCHIVE} exists already; remove it or ship a new commit" >&2
  exit 1
fi
mkdir -p "${ARCHIVE_DIR}"

STAGE="the archive of ${CONFIG} ${VERSION} (${BUILD}) from ${SHA} failed (xcodebuild archive); nothing uploaded"
echo "== Archive: ${VERSION} (${BUILD}) → ${ARCHIVE} (log ${LOG_DIR}/archive.log)"
CACHE_SHOWN=${DERIVED_DATA_DIR:-"the default of Xcode"}
echo "== Build cache (DerivedData): ${CACHE_SHOWN}"
set +e
xcodebuild archive -project Longroad.xcodeproj -scheme "${SCHEME}" -configuration "${CONFIG}" -destination 'generic/platform=iOS' \
  -archivePath "${ARCHIVE}" ${DERIVED_ARGS[@]+"${DERIVED_ARGS[@]}"} -allowProvisioningUpdates ${AUTH_ARGS[@]+"${AUTH_ARGS[@]}"} \
  DEVELOPMENT_TEAM="${TEAM}" >"${LOG_DIR}/archive.log" 2>&1
ARCHIVE_STATUS=$?
set -e
if [ "${ARCHIVE_STATUS}" != 0 ] || [ ! -d "${ARCHIVE}/Products/Applications/Longroad.app" ]; then
  (grep -E 'error:' "${LOG_DIR}/archive.log" || tail -20 "${LOG_DIR}/archive.log") | sort -u | awk 'NR <= 40' >&2
  echo "testflight-upload: the archive failed (exit status ${ARCHIVE_STATUS}; log ${LOG_DIR}/archive.log)" >&2
  exit 1
fi

STAGE="${CONFIG} ${VERSION} (${BUILD}) was archived from ${SHA}, but the archived app failed the release harness check; nothing uploaded"
echo "== Release harness check on the archived app (log ${LOG_DIR}/release-harness.log)"
if ! tools/check-release-harness.sh --app "${ARCHIVE}/Products/Applications/Longroad.app" "${CONFIG}" >"${LOG_DIR}/release-harness.log" 2>&1; then
  grep -E '^(FAIL |Release harness:)' "${LOG_DIR}/release-harness.log" >&2 || tail -20 "${LOG_DIR}/release-harness.log" >&2
  echo "testflight-upload: the archived app failed the release harness check; nothing was uploaded (the archive stays in the Organizer)" >&2
  exit 1
fi
tail -1 "${LOG_DIR}/release-harness.log"
STAGE="${CONFIG} ${VERSION} (${BUILD}) archived from ${SHA}, the release harness clean"
NOTES="The archive: $(basename "${ARCHIVE_DIR}")/$(basename "${ARCHIVE}")
$(tail -1 "${LOG_DIR}/release-harness.log")"

# The older Longroad archives go to the T7, the newest two stay in the Organizer (Roger, 25 November 2026: "把多余的放在t7").
# They are kept, not deleted: their symbols read a TestFlight crash report. A move that fails leaves the archive where it was.
if [ -d "${BUILD_VOLUME}" ] && [ -w "${BUILD_VOLUME}" ]; then
  ARCHIVES_ROOT="${HOME}/Library/Developer/Xcode/Archives"
  KEPT_ROOT="${BUILD_VOLUME}/Xcode Archives (from the Mac)"
  OLDER=$( (ls -1dt "${ARCHIVES_ROOT}"/*/Longroad\ *.xcarchive 2>/dev/null || true) | awk 'NR > 2')
  while IFS= read -r old; do
    [ -n "${old}" ] || continue
    day=$(basename "$(dirname "${old}")")
    if mkdir -p "${KEPT_ROOT}/${day}" && mv "${old}" "${KEPT_ROOT}/${day}/"; then
      echo "== Moved to the T7: ${day}/$(basename "${old}")"
    else
      echo "testflight-upload: warning: could not move ${old} to the T7; it stays on the Mac" >&2
    fi
    rmdir "${ARCHIVES_ROOT}/${day}" 2>/dev/null || true
  done <<<"${OLDER}"
fi

ROW_RESULT="Uploaded with tools/testflight-upload.sh"
DESTINATION="TestFlight Internal Only"
[ "${EXTERNAL}" = 0 ] || DESTINATION="App Store Connect (external TestFlight groups allowed)"
if [ -z "${KEY_PATH}" ] || [ "${ARCHIVE_ONLY}" = 1 ]; then
  if [ -z "${KEY_PATH}" ]; then
    echo "== No App Store Connect API key (~/.appstoreconnect/private_keys/AuthKey_<KEY ID>.p8 with ASC_KEY_ID and ASC_ISSUER_ID): stopping after the archive."
  fi
  echo "In Xcode: Window → Organizer → Archives → Longroad, the archive of today, ${VERSION} (${BUILD})"
  if [ "${EXTERNAL}" = 1 ]; then
    echo "  → Distribute App → App Store Connect → Distribute"
  else
    echo "  → Distribute App → TestFlight Internal Only → Distribute"
  fi
  # Roger, 1 December 2026 ("给我弹出那个推的页面"): the Organizer opens by itself at the new archive, so Distribute App is one
  # click away. Only on a Mac; LONGROAD_NO_ORGANIZER=1 skips it.
  if [ "$(uname -s)" = Darwin ] && [ "${LONGROAD_NO_ORGANIZER:-}" != 1 ]; then
    if open "${ARCHIVE}"; then
      echo "== The Organizer is open at ${VERSION} (${BUILD})."
      STAGE="${STAGE}; the Organizer was opened at it"
    else
      echo "testflight-upload: warning: could not open the Organizer; open it from Xcode's Window menu as above" >&2
    fi
  fi
  ROW_RESULT="Uploaded from the Organizer (${DESTINATION})"
  STAGE="${STAGE}; the upload is by hand from the Organizer (${DESTINATION}), and this report cannot see it"
else
  OPTIONS="${LOG_DIR}/ExportOptions.plist"
  cp tools/release/ExportOptions-testflight.plist "${OPTIONS}"
  /usr/libexec/PlistBuddy -c "Add :teamID string ${TEAM}" "${OPTIONS}"
  [ "${EXTERNAL}" = 0 ] || /usr/libexec/PlistBuddy -c "Set :testFlightInternalTestingOnly false" "${OPTIONS}"
  echo "== Upload: ${DESTINATION} (log ${LOG_DIR}/export.log)"
  ARCHIVED=${STAGE}
  STAGE="${ARCHIVED}; the upload with the API key failed (xcodebuild -exportArchive)"
  set +e
  xcodebuild -exportArchive -archivePath "${ARCHIVE}" -exportOptionsPlist "${OPTIONS}" -exportPath "${LOG_DIR}/export" \
    -allowProvisioningUpdates "${AUTH_ARGS[@]}" >"${LOG_DIR}/export.log" 2>&1
  EXPORT_STATUS=$?
  set -e
  if [ "${EXPORT_STATUS}" != 0 ]; then
    (grep -E 'error:|Error' "${LOG_DIR}/export.log" || tail -20 "${LOG_DIR}/export.log") | sort -u | awk 'NR <= 30' >&2
    echo "testflight-upload: the upload failed (exit status ${EXPORT_STATUS}; log ${LOG_DIR}/export.log). The archive is in the" >&2
    echo "  Organizer: Distribute App → ${DESTINATION} finishes it by hand." >&2
    exit 1
  fi
  grep -E 'EXPORT SUCCEEDED|Upload succeeded|Uploaded' "${LOG_DIR}/export.log" | tail -2 || true
  ROW_RESULT="Uploaded with tools/testflight-upload.sh (${DESTINATION})"
  STAGE="${ARCHIVED}, and uploaded with the API key (${DESTINATION})"
fi
ROW="| ${BUILD} | ${CONFIG} (\`${SCHEME}\`) | \`${SHA}\` (\`${BRANCH}\`) | $(date '+%e %B %Y' | sed 's/^ //') | ${ROW_RESULT} |"
NOTES="${NOTES}
The row for docs/release/builds.md, to add once the build shows in App Store Connect:
${ROW}"
echo
echo "Add this row to docs/release/builds.md (it raises the floor) once the build shows in App Store Connect:"
echo "${ROW}"
