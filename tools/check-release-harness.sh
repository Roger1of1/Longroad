#!/usr/bin/env bash
# Release harness check: no UI-test or DEBUG harness in any shipping build (phase 6 Task 3, ruling R-P6-17), a privacy manifest
# in every bundle that declares the required-reason APIs its executable references, and in every one what the scene Home and the
# moving widget draw from.
#
# The three shipping variants (docs/plans/2026-10-22-public-release-apple-watch-only.md, sections 3 and 9; project.yml):
#   Release   the public App Store build, the one App Review sees (no WHOOP, with the trial and the one-time unlock)
#   Beta      Release + LONGROAD_FREE: the TestFlight build, the same app without the purchase
#   Internal  Beta + LONGROAD_WHOOP + LONGROAD_MOTION_TEST: Roger's build, uploaded as TestFlight Internal Only
# Release and Beta differ in the purchase alone (Roger, 28 December 2026: "测试版总是要放到正式版上的，这是不用商量的"; D-UI-34), so
# this check asks the same of both. Until that day it refused in Release what the Beta had of the moving widget and the scene Home
# (RELEASE_ONLY_NEEDLES, and no drawn file, frame or coast picture).
# Each is built for the generic iOS Simulator, unsigned, and its Longroad.app (the app with the widget extension inside) is checked:
#
# 1. Harness needles. No file in the bundle contains any of NEEDLES, byte for byte. The DEBUG composition (`App/Debug/`) in a
#    shipping build would void the entitlement (scripted purchases) and the data isolation (temporary store, in-memory credentials):
#      DVUITest               the literal `UITestScenario.current` reads its launch argument with (nil in every other build)
#      UITestComposition      the DEBUG composition's file and type
#      ScriptedPurchaseStore  the scripted purchases (the type name shows up as a symbol or in metadata)
#      UITestReadouts         the sample data behind the Home scenes of the UI tests (Field Notebook, D-UI-10 item 22)
#      DVPublicBuild          the DEBUG launch argument that forces the public behaviour (`BuildVariant.forcesPublicBuild`); the
#                             shipping builds are public or not by compilation, never by a switch
#      DVFreeBuild            the DEBUG launch argument that forces the purchase-free behaviour (`BuildVariant.forcesFreeBuild`);
#                             Beta and Internal are purchase-free by compilation (`LONGROAD_FREE`)
#      DVScreen … DVWhoopConnect  the other DEBUG launch arguments (`DebugLaunchScreen`, `DebugEntitlementOverride`), each read
#                             only inside `#if DEBUG`
#      DVFigureClip … DVFigureRenderer  the figure's DEBUG launch arguments (`DebugLaunchScreen.figurePreview`, `.frameLog`,
#                             `.figureRenderer`: -DVFigureClip, -DVFigureDirector, -DVFigureTriggers, -DVFigureAt, -DVFrameLog,
#                             -DVFigureRenderer); in a shipping build one would swap Home's figure for a clip player, a console
#                             frame logger or the Metal path
#      DVFigureBody           Home's figure drawn as another body (`DebugLaunchScreen.figureBody`, `-DVFigureBody test_elder`):
#                             a shipping build that read it would draw a body the person has not been given, or a TEST-ONLY one
#      DVClock                the UI tests' pinned clock (`DebugClock`, `-DVClock <date>`): a shipping build that read it would
#                             run the app at a fixed time
#      DVLayoutWidth          Home and the Notebook's sheets laid out narrower, as Display Zoom lays them out
#                             (`DebugLaunchScreen.layoutWidth`, `DebugSheetLayoutWidth`, `-DVLayoutWidth 320`; the UI tests and
#                             the screenshot tour): a shipping build that read it would draw the app in a narrow column
#      DVHome                 which Home DEBUG draws (`DebugLaunchScreen.homeStyleIsScene`, `-DVHome scene|classic`; product v3): a shipping build
#                             that read it could draw the scene Home to everyone
#      DVMotion               the UI tests' still motion (`DebugLaunchScreen.pinsMotion`, `-DVMotion off`;
#                             docs/specs/notebook-motion.md): a shipping build that read it could have its ink, numbers and
#                             cards stand still
#      DVFirstPicture         the canned first day (`DebugFirstPicture`, `-DVFirstPicture reading`; UI plan lane 3): a shipping
#                             build that read it would tell a person their watch holds nights it does not, and skip the early reading
#      DVSceneMarks           the scene Home's marks of where the figure reaches, what answers a touch and where the handle stands
#                             (`DebugLaunchScreen.marksScene`, `-DVSceneMarks YES`; `DVFigureReach` until 1 December 2026; the
#                             UI tests only): a shipping build that read it would give VoiceOver empty elements over the picture
#      DVTouchHint            the scene Home's hint as on a new phone (`DebugLaunchScreen.showsTouchHint`, `-DVTouchHint YES`)
#      DVLink                 a link handed to Home at launch (`DebugLaunchScreen.link`, `-DVLink "longroad://scene"`; the UI
#                             tests only): a shipping build that read it would open a page nobody asked for at every launch
#      DVRequestMark          the count of what the system was asked for (`DebugLaunchScreen.marksRequests`, `-DVRequestMark YES`; the UI
#                             tests only): a shipping build that read it would put an element over the app that says nothing to anyone
#      DVHealthSheet          Apple's sheet that ends without an answer (`DebugLaunchScreen.dismissesHealthSheet`, `-DVHealthSheet
#                             dismissed`; the UI tests only)
#                             `BuildVariantGuardTests` fails when an app source reads a `DV…` launch argument not listed here
#      AuditLabScreen, DebugScreen  the DEBUG-only screens (the audit lab, the developer's data page)
#      LONGROAD-TEST-ONLY-FIGURE-BODY  the marker in every TEST-ONLY figure body's table (`App/Debug/FigureBodies/
#                             figure-body-test_*.json`, tools/figure-rig/gen_art.py): project.yml leaves those files and their
#                             images out of every configuration but Debug (EXCLUDED_SOURCE_FILE_NAMES); found in a shipping build,
#                             the TEST-ONLY bodies (made from the first PSD's pixels, never art) would ship
#    Release and Beta (RELEASE_AND_BETA_NEEDLES): what the Internal build alone compiles in on purpose, and neither the public
#    build nor the build testers get must contain (17 December 2026; Roger: "把多余的widget删掉就只剩下成品"):
#      TouchTestWidget … (MVP)  the drawn widget's touch test, a test widget (`Widget/DrawnFigure/TouchTestWidget.swift`, compiled and
#                             registered only under `#if LONGROAD_MOTION_TEST`, which project.yml sets for Internal
#                             alone; the simulator check builds Internal and films and touches it): its type name and a word of its name
#                             in the gallery, "Longroad — touch test (MVP)"; found, the build would offer a test
#                             widget in its gallery. tools/testflight-upload.sh runs this check on the archive, so such a build is not
#                             uploaded. Until 26 December 2026 two test widgets, the motion test and the words test
#      widget.words-test      its kind, `com.longroad.app.widget.words-test` (the words test's before it)
#    and, since 25 December 2026 (D-UI-25: the Beta is what people see, so nothing in it says "beta"), the testers' tools:
#      FigureAgePreview       the figure preview (the daily age's phase 2, 11 November 2026): the app's `FigureAgePreviewSetting` /
#                             `FigureAgePreviewRow` and the App Group key `LongroadFigureAgePreview` the app and the widget read
#                             (`App/Home/DrawnFigure.swift`, `Widget/WidgetStoreAccess.swift`); found, the build would let a person
#                             draw an age their days did not give
#      DrawnFilmDiagnostic    the drawn widget's tester's line (20 November 2026, the outside review's W-2: it was in WidgetCore,
#                             which every build links; `DrawnFigureDiagnostic` until 1 January 2027):
#                             `Widget/DrawnFigure/DrawnFilmDiagnostic.swift`; the needle is its type name (in the binary's metadata
#                             wherever it is compiled). Until 18 December 2026 two more needles stood
#                             here, `DrawnFigureCopy` and `(prototype)`, for the drawn widget's own gallery name: it shows the Hillside
#                             Walker's since then (`WidgetCopy`, in every build on purpose), so neither is in any source
#      DrawnFigureStopwatchLog, DrawnFigureStopwatchPage  the drawn widgets' stopwatch: the widget's writer
#                             (`Widget/DrawnFigure/DrawnFigureStopwatchLog.swift`) and the app's page (`App/Home/DrawnFigure.swift`)
#      DrawnFigureClipPreview, DrawnFilmPickSwitch, LongroadDrawnFigureClip  the drawn widget's clip preview (28 November 2026,
#                             docs/handoffs/widget-film-engine.md): the app's `DrawnFigureClipPreviewSetting` and row, the widget's
#                             `DrawnFilmPickSwitch`, and the App Group key they share (`App/Home/DrawnFigure.swift`,
#                             `Widget/DrawnFigure/DrawnFilmDiagnostic.swift`); found, the build would let a person pick what he does on
#                             the Home Screen
#      TextRates              eight self-changing texts in the place of the drawn widget's picture, for the simulator's check to film
#                             (`Widget/DrawnFigure/TextRates.swift`, 2 January 2027, docs/plans/2027-01-02-smooth-motion.md)
#    Not a needle, on purpose: those rows' words in the strings catalog (`settings.agePreview.*`, `settings.widgetStopwatch.*`,
#    `settings.widgetClip.*`, the review's A-38). The catalog is one table the app and the widget share in every build, so those strings are
#    in the Release and the Beta bundle, unreachable (their rows are compiled only under the flag); taking them out needs a second table,
#    the Internal build's (docs/reviews/2026-11-20-fixes-widget.md).
#
# 2. Privacy manifests. The app and every app extension carry PrivacyInfo.xcprivacy, and each manifest lists, under
#    NSPrivacyAccessedAPITypes, every required-reason API category its executable references (Apple, "Describing use of required
#    reason API"; the APIs per category are in Apple's documentation of NSPrivacyAccessedAPIType). The executable is searched for
#    the API names Apple lists (as Objective-C selectors, constants or Swift symbols) and its imported C functions for stat,
#    getattrlist and statfs and their relatives. Which reason codes fit is a review question; this checks only that no category is
#    missing. A category the manifest declares but the executable no longer references is reported, not failed.
#
# 3. What the drawn widget plays from (`Widget/DrawnFigure/`, written by tools/widget-film; D-UI-21, D-UI-35), in every shipping build: the
#    widget extension (PlugIns/LongroadWidget.appex/) carries the table of his film, drawn-film.json, with each age's walk, and every font it
#    names (LRFilm*.ttf, his pictures and the shutters; LRGround*.ttf, the ground), each registered in the widget's Info.plist (UIAppFonts) and
#    carrying the PostScript name its file is named after (a font whose name table says otherwise registers but never draws: the review's
#    W-24); without the table, or with a font that is not registered, the widget would quietly draw the painted scene.
#    Since the night of 18 November 2026 the app carries the same fonts at its root, each registered in the
#    app's Info.plist (UIAppFonts), as the October MVP did (examples/widget-animation-mvp), so the system finds them whichever
#    process draws the widget's timers: the check requires every font the widget's table names there too.
#    And the widget extension carries the MIT notice of the timer-font technique, WidgetAnimation-MIT.txt, which that licence asks for in
#    every copy (Widget/DrawnFigure/PROVENANCE.md, "Third-party notice").
#
# 4. The drawn Home's frames (1 December 2026, D-UI-23; `App/DrawnHome/`, tools/drawn-home/pack.py), in every shipping build: the scene
#    Home draws its figure from them. The app carries the table, drawn-home.json, at its root and every file it names (its clips' "file",
#    drawn-home-*.frames); without them the scene Home would quietly draw the rig (the app logs a line starting [drawn-home]).
#
# 5. The coast he walks along on the scene Home (25 December 2026; `App/Coast/`, tools/coast/bake.py): its table, coast.json, and the
#    pictures it names (coast-*.webp), checked as the drawn Home's frames are. Without them the scene Home would quietly draw the
#    painted hill (the app logs a line starting [coast]).
#    The drawn widget has a small set of its own (`Widget/Coast/`: coast-widget.json, coast-widget-*.webp), which the widget extension
#    carries in the same way; without it the widget would quietly draw the painted hill.
#
# Usage: tools/check-release-harness.sh [--no-build] [CONFIGURATION ...]
#        tools/check-release-harness.sh --app <path/to/Longroad.app> CONFIGURATION
#   CONFIGURATION       Release, Internal or Beta, any of them (default: all three)
#   --app <app>         check this Longroad.app as CONFIGURATION, nothing built (tools/testflight-upload.sh passes the archive's
#                       Products/Applications/Longroad.app: a device build, symbols stripped, so a required-reason API seen only
#                       through a Swift symbol may go unseen there; the simulator check of the close-out sees those)
#   --no-build          check the products that earlier builds left, `xcodebuild build -project Longroad.xcodeproj -scheme
#                       Longroad -configuration <C> -destination 'generic/platform=iOS Simulator'` (tools/mac-close-out.sh
#                       --with-app runs this after its own builds); without DERIVED_DATA, in Xcode's default DerivedData folder
#   DERIVED_DATA=<dir>  build into (with --no-build: read from) this DerivedData folder; default: a temporary folder, removed
#                       when the check ends
# Output: findings start with "FAIL"; the last line starts with "Release harness:" and sums up.
# Exit status: 0 every configuration checked and clean; 1 a finding, a failed build or a missing product; 2 a usage error.
# Written for the bash 3.2 that macOS ships (no empty-array expansion under `set -u`, no associative arrays).
set -euo pipefail

cd "$(dirname "$0")/.."

NEEDLES=(DVUITest UITestComposition ScriptedPurchaseStore UITestReadouts DVPublicBuild DVFreeBuild DVScreen DVEntitlement DVStep DVColorScheme DVLanding DVEndSheetLarge DVQuickNoteLarge DVEndSheetSample DVWhoopConnect DVFigureClip DVFigureDirector DVFigureTriggers DVFigureAt DVFrameLog DVFigureRenderer DVFigureBody DVClock DVLayoutWidth AuditLabScreen DebugScreen LONGROAD-TEST-ONLY-FIGURE-BODY DVMotion DVHome DVFirstPicture DVSceneMarks DVTouchHint DVLink DVRequestMark DVHealthSheet)
# Searched in Release and in Beta (see 1. above): compiled into Internal alone on purpose.
RELEASE_AND_BETA_NEEDLES=(TouchTestWidget '(MVP)' widget.words-test FigureAgePreview DrawnFilmDiagnostic DrawnFigureStopwatchLog DrawnFigureStopwatchPage DrawnFigureClipPreview DrawnFilmPickSwitch LongroadDrawnFigureClip TextRates)
SHIPPING_CONFIGURATIONS=(Release Internal Beta)
# The drawn widget (see 3. above): where every build carries it, and the table of his film.
DRAWN_FIGURE_WIDGET=PlugIns/LongroadWidget.appex
FILM_TABLE=drawn-film.json
# The notice of the technique its timers play by, and the line it is known by.
TECHNIQUE_NOTICE=WidgetAnimation-MIT.txt
TECHNIQUE_NOTICE_LINE='Copyright (c) 2025 Bryce Bostwick'
# The tables of the drawn Home's frames (see 4. above) and of the coast's pictures (see 5. above).
DRAWN_HOME_TABLE=drawn-home.json
COAST_TABLE=coast.json
COAST_WIDGET_TABLE=coast-widget.json
# Required-reason API names Apple lists, searched as substrings of the executable (case-sensitive), each with its category
# (the suffix of NSPrivacyAccessedAPICategory…). Objective-C selectors and constants appear by name; Swift symbols carry the name.
REQUIRED_REASON_NAMES=(
  creationDate:FileTimestamp modificationDate:FileTimestamp fileModificationDate:FileTimestamp
  NSURLCreationDateKey:FileTimestamp NSURLContentModificationDateKey:FileTimestamp
  NSFileCreationDate:FileTimestamp NSFileModificationDate:FileTimestamp
  systemUptime:SystemBootTime mach_absolute_time:SystemBootTime
  volumeAvailableCapacity:DiskSpace volumeTotalCapacity:DiskSpace NSURLVolumeAvailableCapacity:DiskSpace
  NSURLVolumeTotalCapacity:DiskSpace systemFreeSize:DiskSpace systemSize:DiskSpace NSFileSystemFreeSize:DiskSpace
  NSFileSystemSize:DiskSpace
  activeInputModes:ActiveKeyboards
  NSUserDefaults:UserDefaults
)
# C functions Apple lists, matched exactly against the executable's imported symbols. Apple lists the getattrlist family under
# both file timestamps and disk space; a hit is reported under file timestamps, so check the disk-space entry by hand then.
REQUIRED_REASON_FUNCTIONS=(
  _stat:FileTimestamp _fstat:FileTimestamp _fstatat:FileTimestamp _lstat:FileTimestamp _getattrlist:FileTimestamp
  _getattrlistbulk:FileTimestamp _fgetattrlist:FileTimestamp _getattrlistat:FileTimestamp
  _statfs:DiskSpace _statvfs:DiskSpace _fstatfs:DiskSpace _fstatvfs:DiskSpace
)

usage() {
  echo "usage: tools/check-release-harness.sh [--no-build] [Release|Internal|Beta ...] | --app <Longroad.app> Release|Internal|Beta" >&2
  exit 2
}

BUILD=1
CONFIGS=""
APP_PATH=""
while [ $# -gt 0 ]; do
  case "$1" in
    --no-build) BUILD=0 ;;
    --app)
      [ $# -ge 2 ] || usage
      APP_PATH=$2
      BUILD=0
      shift
      ;;
    Release | Internal | Beta) CONFIGS="${CONFIGS} $1" ;;
    *) usage ;;
  esac
  shift
done
if [ -n "${APP_PATH}" ]; then
  # One app, checked as the one configuration it was built in.
  case "${CONFIGS}" in
    " Release" | " Internal" | " Beta") ;;
    *) usage ;;
  esac
fi
[ -n "${CONFIGS}" ] || CONFIGS=" ${SHIPPING_CONFIGURATIONS[*]}"
CONFIGS=${CONFIGS# }

WORK=$(mktemp -d)
CLEANUP=""
if [ -z "${DERIVED_DATA:-}" ] && [ "${BUILD}" = 1 ]; then
  DERIVED_DATA=$(mktemp -d)
  CLEANUP=${DERIVED_DATA}
fi
trap 'rm -rf "${WORK}"; if [ -n "${CLEANUP}" ]; then rm -rf "${CLEANUP}"; fi' EXIT

FINDINGS=0
fail() {
  echo "FAIL $*" | tee -a "${WORK}/findings" >&2
  FINDINGS=$((FINDINGS + 1))
}

# The folder holding <configuration>'s Longroad.app. Xcode's default DerivedData folder is asked of xcodebuild itself, with the
# same project, scheme, configuration and destination as the build.
products_dir() {
  local config=$1 settings
  if [ -n "${DERIVED_DATA:-}" ]; then
    echo "${DERIVED_DATA}/Build/Products/${config}-iphonesimulator"
    return 0
  fi
  settings=$(xcodebuild -project Longroad.xcodeproj -scheme Longroad -configuration "${config}" \
    -destination 'generic/platform=iOS Simulator' -showBuildSettings 2>/dev/null) || return 1
  awk -F ' = ' '$1 ~ /^ *BUILT_PRODUCTS_DIR$/ { print $2; exit }' <<<"${settings}"
}

check_needles() {
  local config=$1 app=$2 needle hits status file needles
  needles=("${NEEDLES[@]}")
  if [ "${config}" != Internal ]; then
    needles+=("${RELEASE_AND_BETA_NEEDLES[@]}")
  fi
  for needle in "${needles[@]}"; do
    status=0
    hits=$(grep -r -l -a -F -- "${needle}" "${app}") || status=$?
    if [ "${status}" = 0 ]; then
      while IFS= read -r file; do
        fail "${config}: harness needle '${needle}' in ${file#"$(dirname "${app}")"/}"
      done <<<"${hits}"
    elif [ "${status}" != 1 ]; then
      fail "${config}: could not search $(basename "${app}") for '${needle}' (grep exit status ${status})"
    fi
  done
}

# Prints the file names a table (`$1`) gives its pictures (each entry's "file"), one per line; fails when it gives none or cannot be read.
picture_files() {
  grep -o -E '"file"[[:space:]]*:[[:space:]]*"[^"]+"' "$1" | sed -E 's/^.*"([^"]+)"$/\1/'
}

check_drawn_figure() {
  local config=$1 app=$2 widget
  widget="${app}/${DRAWN_FIGURE_WIDGET}"
  if [ ! -d "${widget}" ]; then
    fail "${config}: no widget extension at ${DRAWN_FIGURE_WIDGET}"
    return 0
  fi
  check_film "${config}" "${widget}"
  check_app_film_fonts "${config}" "${app}" "${widget}"
  if ! grep -q -s -F -- "${TECHNIQUE_NOTICE_LINE}" "${widget}/${TECHNIQUE_NOTICE}"; then
    fail "${config}: ${DRAWN_FIGURE_WIDGET} has no ${TECHNIQUE_NOTICE} (the licence of the timer-font technique asks for it in every copy)"
  fi
}

# Prints the files of the fonts the table of the film (`$1`) names, one a line: his and the shutters stand there by their files, the ground's by
# their fonts, which their files are named after. Fails when it names none.
film_fonts() {
  grep -o -E '"LR(Film|Ground)[A-Za-z0-9]+-Regular(\.ttf)?"' "$1" | sed -E 's/^"//; s/(\.ttf)?"$/.ttf/' | sort -u
}

# See 3. above: the widget `$2` carries the table of his film with each age's walk, and every font the table names, each registered in the
# widget's Info.plist.
check_film() {
  local config=$1 widget=$2 table fonts registered name count before status age walks
  table="${widget}/${FILM_TABLE}"
  before=${FINDINGS}
  if [ ! -f "${table}" ]; then
    fail "${config}: ${DRAWN_FIGURE_WIDGET} has no ${FILM_TABLE} (the table of his film: the widget would draw the painted scene)"
    return 0
  fi
  tr -d '[:space:]' <"${table}" >"${WORK}/film"
  for age in child middle old; do
    if ! grep -q -F "\"${age}\":{" "${WORK}/film"; then
      fail "${config}: ${DRAWN_FIGURE_WIDGET}/${FILM_TABLE} has no ${age}"
    fi
  done
  walks=$(grep -o -F '"walk":{' "${WORK}/film" | grep -c . || true)
  if [ "${walks}" -lt 3 ]; then
    fail "${config}: ${DRAWN_FIGURE_WIDGET}/${FILM_TABLE} has the walk of ${walks} age(s), not of each"
  fi
  status=0
  fonts=$(film_fonts "${table}") || status=$?
  if [ "${status}" != 0 ] || [ -z "${fonts}" ]; then
    fail "${config}: ${DRAWN_FIGURE_WIDGET}/${FILM_TABLE} names no font"
    return 0
  fi
  if ! registered=$(plutil -extract UIAppFonts xml1 -o - "${widget}/Info.plist" 2>/dev/null); then
    fail "${config}: ${DRAWN_FIGURE_WIDGET}/Info.plist has no UIAppFonts (the drawn widget's fonts are not registered)"
    registered=""
  fi
  count=0
  while IFS= read -r name; do
    count=$((count + 1))
    if [ ! -f "${widget}/${name}" ]; then
      fail "${config}: ${DRAWN_FIGURE_WIDGET} has no ${name} (named in its ${FILM_TABLE})"
    fi
    if ! grep -q -F "<string>${name}</string>" <<<"${registered}"; then
      fail "${config}: ${DRAWN_FIGURE_WIDGET}/Info.plist does not register ${name} (UIAppFonts)"
    fi
    if [ -f "${widget}/${name}" ] && ! grep -q -a -F "${name%.ttf}" "${widget}/${name}"; then
      fail "${config}: ${DRAWN_FIGURE_WIDGET}/${name} does not carry the PostScript name ${name%.ttf} (it would register and never draw)"
    fi
  done <<<"${fonts}"
  if [ "${FINDINGS}" = "${before}" ]; then
    echo "   ${config}: $(basename "${widget}") carries ${FILM_TABLE} and the ${count} font(s) it names, each registered and named as its file"
  fi
}

# See 3. above: the app `$2` carries at its root every font the widget `$3`'s table names, each registered in the app's Info.plist.
check_app_film_fonts() {
  local config=$1 app=$2 widget=$3 table fonts registered name count before status
  table="${widget}/${FILM_TABLE}"
  [ -f "${table}" ] || return 0 # check_film has failed it already
  before=${FINDINGS}
  status=0
  fonts=$(film_fonts "${table}") || status=$?
  if [ "${status}" != 0 ] || [ -z "${fonts}" ]; then
    return 0 # check_film has failed it already
  fi
  if ! registered=$(plutil -extract UIAppFonts xml1 -o - "${app}/Info.plist" 2>/dev/null); then
    fail "${config}: $(basename "${app}")/Info.plist has no UIAppFonts (the drawn widget's fonts are not registered in the app)"
    registered=""
  fi
  count=0
  while IFS= read -r name; do
    count=$((count + 1))
    if [ ! -f "${app}/${name}" ]; then
      fail "${config}: $(basename "${app}") has no ${name} at its root (the widget's ${FILM_TABLE} names it)"
    fi
    if ! grep -q -F "<string>${name}</string>" <<<"${registered}"; then
      fail "${config}: $(basename "${app}")/Info.plist does not register ${name} (UIAppFonts)"
    fi
  done <<<"${fonts}"
  if [ "${FINDINGS}" = "${before}" ]; then
    echo "   ${config}: $(basename "${app}") carries the ${count} of the widget's fonts too, each registered in its Info.plist"
  fi
}

# Prints the categories (one per line, sorted, each with the names that matched) that the executable `$1` references.
referenced_categories() {
  local exe=$1 entry status
  : >"${WORK}/patterns"
  for entry in "${REQUIRED_REASON_NAMES[@]}"; do
    echo "${entry%%:*}" >>"${WORK}/patterns"
  done
  status=0
  grep -a -o -F -f "${WORK}/patterns" "${exe}" >"${WORK}/names" || status=$?
  [ "${status}" -le 1 ] || return 1
  # Imported symbols, one per line (a universal binary lists them per architecture; the `$INODE64` variants count as the function).
  xcrun nm -u -j "${exe}" 2>/dev/null >"${WORK}/nm" || return 1
  # shellcheck disable=SC2016 # `$INODE64` is a literal suffix of the symbol names, not a variable.
  sed 's/\$INODE64$//' "${WORK}/nm" >"${WORK}/imports"
  : >"${WORK}/hits"
  for entry in "${REQUIRED_REASON_NAMES[@]}"; do
    if grep -q -x -F -- "${entry%%:*}" "${WORK}/names"; then
      echo "${entry#*:} ${entry%%:*}" >>"${WORK}/hits"
    fi
  done
  for entry in "${REQUIRED_REASON_FUNCTIONS[@]}"; do
    if grep -q -x -F -- "${entry%%:*}" "${WORK}/imports"; then
      echo "${entry#*:} ${entry%%:*}()" >>"${WORK}/hits"
    fi
  done
  # "Category name1, name2" per category.
  sort -u "${WORK}/hits" | awk '
    $1 != last { if (line != "") print line; line = $1 " (" $2; last = $1; next }
    { line = line ", " $2 }
    END { if (line != "") print line }' | sed 's/$/)/'
}

# A folder of pictures the scene Home or the drawn widget draws from (see 4. and 5. above): $2 the bundle that carries it (the app or
# the widget extension), $3 its table, $4 what its files are called, $5 what would be drawn without them. The bundle carries the table at
# its root and every file it names.
check_home_pictures() {
  local config=$1 app=$2 table=$3 all=$4 without=$5 files name count before status
  if [ ! -f "${app}/${table}" ]; then
    fail "${config}: $(basename "${app}") has no ${table} (${all}: ${without})"
    return 0
  fi
  status=0
  files=$(picture_files "${app}/${table}") || status=$?
  if [ "${status}" != 0 ]; then
    fail "${config}: $(basename "${app}")/${table} names no file"
    return 0
  fi
  count=0
  before=${FINDINGS}
  while IFS= read -r name; do
    count=$((count + 1))
    if [ ! -f "${app}/${name}" ]; then
      fail "${config}: $(basename "${app}") has no ${name} (named in its ${table})"
    fi
  done <<<"${files}"
  if [ "${FINDINGS}" = "${before}" ]; then
    echo "   ${config}: $(basename "${app}") carries ${table} and the ${count} file(s) it names"
  fi
}

check_drawn_home() {
  check_home_pictures "$1" "$2" "${DRAWN_HOME_TABLE}" "the drawn Home's frames" "the scene Home would draw the rig"
}

check_coast() {
  check_home_pictures "$1" "$2" "${COAST_TABLE}" "the coast's pictures" "the scene Home would draw the painted hill"
  check_home_pictures "$1" "$2/${DRAWN_FIGURE_WIDGET}" "${COAST_WIDGET_TABLE}" "the widget's coast" "the widget would draw the painted hill"
}

check_manifests() {
  local config=$1 app=$2 bundle name exe manifest declared used used_line category declared_list
  for bundle in "${app}" "${app}"/PlugIns/*.appex; do
    [ -d "${bundle}" ] || continue
    name=$(basename "${bundle}")
    exe="${bundle}/${name%.*}"
    manifest="${bundle}/PrivacyInfo.xcprivacy"
    if [ ! -f "${manifest}" ]; then
      fail "${config}: ${name} has no PrivacyInfo.xcprivacy"
      continue
    fi
    if [ ! -f "${exe}" ]; then
      fail "${config}: ${name} has no executable at ${exe#"${app}"/}"
      continue
    fi
    if ! declared=$(plutil -convert xml1 -o - "${manifest}" 2>/dev/null); then
      fail "${config}: ${name}'s PrivacyInfo.xcprivacy is not a property list"
      continue
    fi
    if ! used=$(referenced_categories "${exe}"); then
      fail "${config}: could not search ${name}'s executable for required-reason APIs"
      continue
    fi
    declared_list=$( (grep -o -E 'NSPrivacyAccessedAPICategory[A-Za-z]+' <<<"${declared}" || true) \
      | sed 's/^NSPrivacyAccessedAPICategory//' | sort -u | paste -sd ' ' -)
    used_line=$(paste -sd ';' - <<<"${used}" | sed 's/;/; /g')
    echo "   ${config}: ${name} references ${used_line:-no required-reason API}; declares ${declared_list:-none}"
    while IFS= read -r category; do
      [ -n "${category}" ] || continue
      case " ${declared_list} " in
        *" ${category%% *} "*) ;;
        *) fail "${config}: ${name} references ${category} but its PrivacyInfo.xcprivacy does not declare NSPrivacyAccessedAPICategory${category%% *}" ;;
      esac
    done <<<"${used}"
    for category in ${declared_list}; do
      if ! grep -q -E "^${category} " <<<"${used}"; then
        echo "   ${config}: ${name} declares ${category}, but its executable references none of the APIs Apple lists for it"
      fi
    done
  done
}

if [ "${BUILD}" = 1 ]; then
  tools/generate-project.sh
fi

CHECKED=""
UNCHECKED=""
for config in ${CONFIGS}; do
  echo "== ${config}"
  if [ "${BUILD}" = 1 ]; then
    echo "   building (generic iOS Simulator, unsigned) into ${DERIVED_DATA}"
    if ! xcodebuild -project Longroad.xcodeproj -scheme Longroad -configuration "${config}" \
      -destination 'generic/platform=iOS Simulator' -derivedDataPath "${DERIVED_DATA}" \
      CODE_SIGNING_ALLOWED=NO build -quiet; then
      fail "${config}: the build failed"
      UNCHECKED="${UNCHECKED}${UNCHECKED:+, }${config}"
      continue
    fi
  fi
  if [ -n "${APP_PATH}" ]; then
    dir=$(dirname "${APP_PATH}")
    app=${APP_PATH%/}
  else
    dir=$(products_dir "${config}") || dir=""
    app="${dir}/Longroad.app"
  fi
  if [ -z "${dir}" ] || [ ! -d "${app}" ]; then
    fail "${config}: no product at ${app} (build it first, or drop --no-build)"
    UNCHECKED="${UNCHECKED}${UNCHECKED:+, }${config}"
    continue
  fi
  before=${FINDINGS}
  check_needles "${config}" "${app}"
  check_manifests "${config}" "${app}"
  check_drawn_figure "${config}" "${app}"
  check_drawn_home "${config}" "${app}"
  check_coast "${config}" "${app}"
  if [ "${FINDINGS}" = "${before}" ]; then
    # The needles searched in this configuration (check_needles).
    searched=${#NEEDLES[@]}
    if [ "${config}" != Internal ]; then
      searched=$((searched + ${#RELEASE_AND_BETA_NEEDLES[@]}))
    fi
    echo "   ${config}: clean (${searched} needles absent; privacy manifests complete; the table of the drawn figure's clips and its registered fonts in the widget and the app, with the technique's notice; the drawn Home's frames in the app; the coast's pictures in the app and the widget)"
  fi
  CHECKED="${CHECKED}${CHECKED:+, }${config}"
done

if [ "${FINDINGS}" = 0 ]; then
  echo "Release harness: clean (${CHECKED})"
  exit 0
fi
echo "Release harness: ${FINDINGS} finding(s); checked: ${CHECKED:-none}${UNCHECKED:+; not checked: ${UNCHECKED}}"
exit 1
