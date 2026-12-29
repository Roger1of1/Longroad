# App type-check on Linux (stub SDK)

Type-checks the macOS/iOS-only code (App/, Shared/, Widget/, UITests/, AppCore, AppPresentation, WidgetCore, InspectCore, the
bodies of SceneRendering, Storage, WhoopClient, HealthKitSource and Ingestion, and every Mac-only test target) on Linux before a
Mac round, against hand-written stand-ins for the Apple frameworks. It finds
compile errors, Swift 6 concurrency errors and warnings early, so a 40-minute Mac round is not spent on them. It is a
pre-flight check, not a substitute for the Mac round (`tools/mac-close-out.sh`): see the limits below.

Built in the cloud sessions of 22–24 October 2026 and kept in the session scratchpad until the account move of
26 October 2026; committed here so later sessions can use it.

## Run

Needs the Linux Swift 6.2 toolchain at `/opt/swift-root` (`tools/linux-check/setup-swift.sh`) and python3.

```sh
tools/linux-check/app-typecheck/run-all.sh          # every step from scratch, about 20 minutes on 4 cores
tools/linux-check/app-typecheck/typecheck.sh app debug   # after a full run: one target, one configuration
tools/linux-check/app-typecheck/build-tests.sh StorageTests  # after a full run: one test target (or package body) again
python3 -I tools/linux-check/app-typecheck/stub-guard.py # no stub declares an API the iOS SDK lacks (sdk-absent.txt)
tools/linux-check/app-typecheck/silcheck.sh widget both  # SIL-stage diagnostics (data races, definite initialization)
tools/linux-check/app-typecheck/silcheck.sh packages     # SIL diagnostics for AppPresentation, WidgetCore, AppCore
tools/linux-check/app-typecheck/silcheck.sh tests        # the same for the Mac-only test targets and the other packages, 6 minutes
tools/linux-check/app-typecheck/needles.sh               # after a full run: the release harness's needles in object code
tools/linux-check/app-typecheck/needles.sh --self-test   # after needles.sh: misplaced objects must be reported
tools/linux-check/app-typecheck/sanity.sh                # self-test: injected errors must be reported
python3 tools/linux-check/app-typecheck/missing.py       # rough list of identifiers no source and no stub declares
```

`env.sh` holds the settings: `WT` (the checkout to check, default this repository), `OUT` (modules, prepared sources and
logs, default `.build/app-typecheck`, git-ignored), `SWIFTC` and `TIMING` (the slow type-check limits, below). `run-all.sh`
exits 0 only when every step is clean; read `$OUT/logs/` for details (cleared at the start of each full run).

Steps: `stub-guard.py` (the list of APIs the iOS SDK lacks, below), `build-real.sh` (the pure packages, API only),
`build-sys.sh` (system stubs, Metal and QuartzCore among them, and the lower Mac-only packages, API only; `prep-storage.py`
expands the SwiftData macros), `build-upper.sh` (AppCore and AppPresentation, full bodies), `build-ui.sh` (UI stubs,
SceneRendering with full bodies, SceneRenderingTests against Swift Testing, WidgetCore), `build-tests.sh` (8 November 2026: the
bodies of Storage, WhoopClient, HealthKitSource and Ingestion; InspectCore; and the Mac-only test targets AppCoreTests,
AppPresentationTests, WidgetCoreTests, InspectCoreTests, WhoopClientTests, StorageTests and IngestionTests in full, plus
HealthKitSourceTests' HealthKit files and VitalsCoreTests' CryptoKit file, each in DEBUG against Swift Testing as `swift test`
builds them; the packages are emitted with `-enable-testing` for their `@testable import`s), `typecheck.sh` (App and Widget in
Debug, Release, Internal and Beta, each with that configuration's compilation conditions from `project.yml`; UITests;
`preview.py` turns `#Preview` blocks into functions), `silcheck.sh`, `needles.sh` (18 December 2026: the release harness's
needles, below), and last `typecheck-time.py report` over every log (the
slow type-checks, below).

## Slow type-checks

Since 12 November 2026 every step that checks full bodies (`build-upper.sh`, `build-ui.sh`, `build-tests.sh`, `typecheck.sh`)
passes the frontend's timing warnings, `$TIMING` from `env.sh`: by default `tools/linux-check/typecheck-time.py flags`, an
expression over 2 s or a function body over 6 s of type-checking. The steps that allow no warning fail on it, and the last
step of `run-all.sh` lists every one from all the logs, with repository paths and times, slowest first, and fails on any. The Mac's type checker is slower than this
one (the round on `78226561` stopped on an expression Linux had accepted after 10.7 s, `docs/architecture.md`, section 7), so a
reported line is fixed by breaking it into explicitly typed steps. The stubs offer fewer overloads than the SDK, so the times
here are a lower bound for the App's code. To list the slowest type-checks when measuring again:

```sh
TIMING="-Xfrontend -warn-long-expression-type-checking=300 -Xfrontend -warn-long-function-bodies=1000" tools/linux-check/app-typecheck/run-all.sh
```

`tools/linux-check/run.sh` applies the same limits to the Linux package (the pure packages' bodies and their tests).

## Reading the result

- An error in repository code is a real finding. An error that points into `stubs/` or names an SDK API the stubs lack
  is a stub gap: add the declaration to the matching stub (`stubs/ui/SwiftUIMore*.swift` for SwiftUI) with the SDK's
  exact signature, never a catch-all overload, and rerun.
- The UI tests have no known errors here since 28 December 2026: `stubs/ui/XCTest.swift` holds what Linux's Foundation and XCTest lack
  (`NSPredicate(format:)`, `NSNumber` as `CVarArg`, `executionTimeAllowance`). So they go through SIL's diagnostics too (`silcheck.sh uitests`),
  which nothing did before; the first Mac step that compiles them is the widget's simulator check.
- Stubs follow the iOS 26 SDK, including `@MainActor` on `View`, `App`, `Widget` and UIKit classes, and the SDK's
  interpolation rules (`Logger` messages, `LocalizedStringKey`, `String.LocalizationValue`), which are real compile
  errors on the Mac.

The figure's Metal path (3 November 2026, the GPU mesh plan's phase P2): `stubs/Metal.swift` and `stubs/QuartzCore.swift`
hold the device, buffers, textures, pipeline and encoders, `CAMetalLayer`, `CADisplayLink` and `CACurrentMediaTime()`; UIKit
re-exports QuartzCore, as the SDK's does, and `stubs/ui/SwiftUIMore4.swift` adds `UIViewRepresentable`, `displayScale` and
`ImageRenderer`. With them `canImport(Metal)`, `canImport(QuartzCore)` and `canImport(UIKit)` are true here, so the iOS-only
`FigureMetalView` is checked too. Code that needs the Objective-C runtime (the display link's target and selector) sits under
`#if _runtime(_ObjC)` and is read, not compiled, on Linux.

## The release harness's needles, ahead of the Mac

`tools/check-release-harness.sh` fails a shipping build whose bundle holds one of its needles, byte for byte: a DEBUG harness
in any of them, what the test builds alone compile in found in the public build, the touch test found in Beta. It runs on
the Mac only, on the round's shipping builds and on the archive, where a finding stops `tools/testflight-upload.sh` with
nothing uploaded. On 18 December 2026 two changes to the widgets' gallery had given Beta needles of its own and no Mac had
built a shipping variant since, so the first to find a stray word would have been the archive, on Roger's evening.

`needles.sh` looks earlier. It compiles the App and the Widget to object code (nothing is linked) in the four
configurations, with the conditions `typecheck.sh` uses, and searches the objects for the harness's own three lists by its
own rule: `NEEDLES` in Release, Internal and Beta, `RELEASE_ONLY_NEEDLES` in Release, `RELEASE_AND_BETA_NEEDLES` in Release and
Beta. The objects are made without optimisation, so they hold every literal and every type a configuration compiles: more
than the Mac's optimised build keeps, never less. About two minutes.

- **Controls.** Each needle must also be found where its code is compiled in on purpose: the every-build needles in Debug,
  the Release-only ones in Beta and in Internal, the Release-and-Beta ones in Internal. A needle found nowhere guards
  nothing: its word left the source (a renamed type, a renamed key) and the harness would pass a build that holds the code.
  The four needles no code holds are listed in the script (`NOT_IN_CODE`), each with the file that shows why: three are
  resources' text, and `UITestComposition` is a source file's name and no type's, so the Mac finds it only where a build
  carries debug information.
- **A finding** reads `FAIL beta: needle '(MVP)' in LongroadWidget's object code`: move the word under the configuration's
  flag (or, if the build is meant to hold it, change the harness's lists and `BuildVariantGuardTests` with it). A failed
  control reads `FAIL control: needle '…' is in no object code of beta, which compiles its code in`: give the harness the
  new name.
- **An object that does not compile** although the type-check passed is a stub gap at code generation (none so far): read
  `$OUT/logs/needles-<module>-<configuration>.log`.
- **Not searched:** the packages' object code (the same in every configuration: a package cannot see the flags), resources
  (the strings catalog, Info.plists, tables, fonts, drawings), what Apple's toolchain adds to a bundle, and the harness's
  other parts (privacy manifests, the drawn figure's files). The Mac's check is the one that counts.

## Stubs that work

Most stubs only declare: their bodies are `fatalError()` or return nothing of use. Since 28 December 2026 those the Mac-only packages'
tests reach have working bodies, because `../app-tests/run.sh` runs the tests against them ([its README](../app-tests/README.md) names
them and says what their answers are worth). The declarations stay the SDK's either way: a body never changes a signature. What only the
stand-ins need (a picture's pixels put in by hand, `init(standInWidth:height:pixels:)`) is `@_spi(StandIn)`, so no repository source can
use it. `prep-storage.py` prepares Storage for the type check, and with `--run` for the tests: every stored column then becomes a computed
property over a backing value, as SwiftData's macro makes it.

## Keeping the stubs honest

The stubs are hand-written, so they can accept code the real SDK rejects. On 7 November 2026 the Metal stub declared
`CAMetalDrawable.addPresentedHandler`, the Linux type-check passed, and all four iOS builds of the Mac round failed on that one
line (the macOS `swift test` compiled it). Two guards:

- **`sdk-absent.txt`, checked by `stub-guard.py` (every run):** APIs the iOS 26 SDK does not offer to Swift, each with the Mac
  evidence. No stub may declare one, outside a comment. Add an entry whenever a Mac build rejects an API the stubs had. A stub
  addition should cite its evidence too (the SDK header or a round that compiled the call).
- **An interface comparison on the Mac (by hand, about a minute per module).** `swift-api-digester` ships with both
  toolchains (`/opt/swift-root/usr/bin/swift-api-digester` here, `xcrun swift-api-digester` in Xcode). Dump a stub module after
  `run-all.sh`, dump the same module from the iOS Simulator SDK on the Mac, and diagnose the stub dump against the SDK's: every
  declaration reported as removed or changed is one the stub has and the SDK does not (or has differently). The stubs model the
  iOS Simulator SDK, not macOS. Commit neither dump (Apple's is the SDK's content).

  ```sh
  # Linux, after run-all.sh (OUT as there):
  /opt/swift-root/usr/bin/swift-api-digester -dump-sdk -module Metal -I "$OUT/mods" -o metal-stub.json -avoid-location
  # The Mac:
  xcrun swift-api-digester -dump-sdk -module Metal -o metal-ios.json -avoid-location \
    -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -target arm64-apple-ios26.0-simulator
  xcrun swift-api-digester -diagnose-sdk -input-paths metal-stub.json -input-paths metal-ios.json
  ```

  Worth doing for Metal, QuartzCore, UIKit, SwiftUI, WidgetKit, HealthKit, SwiftData, StoreKit, ActivityKit and AppIntents.
  Tried on Linux with two stub dumps (a Metal stub with `addPresentedHandler` against today's: "Func
  MTLDrawable.addPresentedHandler(_:) has been removed", under "Removed Decls"); not yet against the real SDK. The two dumps
  come from different toolchains and platforms, so expect noise (availability, platform-only members) and read the removed and
  changed declarations first.

## Limits

- **Stubs are not the SDK.** SwiftUI modifiers all return one generic wrapper, so result-builder inference is easier
  than with the real `ModifiedContent` types; overloads the stubs leave out and availability (`@available`, iOS 27
  `#available` paths) are not checked.
- **No deprecation warnings.** Stubs carry no deprecation attributes (except `UIWindow.init()`); search for deprecated
  APIs by hand before relying on a zero-warning result.
- **Not covered:** asset catalogs, Info.plist and entitlements, string-catalog extraction, linking, signing, App Intents
  metadata, run-time and preview behaviour (a test that compiles here can still crash on the Mac: the 512 KB stacks of Apple's
  worker threads, `tools/figure-rig/ci-tests.sh --small-stack`). The pure packages contribute only their API here;
  `tools/linux-check/run.sh` compiles and runs their bodies and tests.
