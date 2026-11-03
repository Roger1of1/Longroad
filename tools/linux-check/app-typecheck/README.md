# App type-check on Linux (stub SDK)

Type-checks the macOS/iOS-only code (App/, Shared/, Widget/, UITests/, AppCore, AppPresentation, WidgetCore, the
SceneRendering bodies) on Linux before a Mac round, against hand-written stand-ins for the Apple frameworks. It finds
compile errors, Swift 6 concurrency errors and warnings early, so a 40-minute Mac round is not spent on them. It is a
pre-flight check, not a substitute for the Mac round (`tools/mac-close-out.sh`): see the limits below.

Built in the cloud sessions of 22–24 October 2026 and kept in the session scratchpad until the account move of
26 October 2026; committed here so later sessions can use it.

## Run

Needs the Linux Swift 6.2 toolchain at `/opt/swift-root` (`tools/linux-check/setup-swift.sh`) and python3.

```sh
tools/linux-check/app-typecheck/run-all.sh          # every step from scratch, about 10 minutes on 4 cores
tools/linux-check/app-typecheck/typecheck.sh app debug   # after a full run: one target, one configuration
tools/linux-check/app-typecheck/silcheck.sh widget both  # SIL-stage diagnostics (data races, definite initialization)
tools/linux-check/app-typecheck/silcheck.sh packages     # SIL diagnostics for AppPresentation, WidgetCore, AppCore
tools/linux-check/app-typecheck/sanity.sh                # self-test: injected errors must be reported
python3 tools/linux-check/app-typecheck/missing.py       # rough list of identifiers no source and no stub declares
```

`env.sh` holds the settings: `WT` (the checkout to check, default this repository), `OUT` (modules, prepared sources and
logs, default `.build/app-typecheck`, git-ignored) and `SWIFTC`. `run-all.sh` exits 0 only when every step is clean;
read `$OUT/logs/` for details.

Steps: `build-real.sh` (the pure packages, API only), `build-sys.sh` (system stubs, Metal and QuartzCore among them, and the
lower Mac-only packages, API only; `prep-storage.py` expands the SwiftData macros), `build-upper.sh` (AppCore and
AppPresentation, full bodies), `build-ui.sh` (UI stubs, SceneRendering with full bodies, SceneRenderingTests against Swift
Testing, WidgetCore), `typecheck.sh` (App and Widget in Debug,
Release, Internal and Beta, each with that configuration's compilation conditions from `project.yml`; UITests; `preview.py`
turns `#Preview` blocks into functions), `silcheck.sh`.

## Reading the result

- An error in repository code is a real finding. An error that points into `stubs/` or names an SDK API the stubs lack
  is a stub gap: add the declaration to the matching stub (`stubs/ui/SwiftUIMore*.swift` for SwiftUI) with the SDK's
  exact signature, never a catch-all overload, and rerun.
- Known Linux-only UITests errors, ignored by `run-all.sh`: `NSPredicate(format:)` is unavailable in
  swift-corelibs-foundation, and `NSNumber` is not `CVarArg` there. Both are valid on Darwin.
- Stubs follow the iOS 26 SDK, including `@MainActor` on `View`, `App`, `Widget` and UIKit classes, and the SDK's
  interpolation rules (`Logger` messages, `LocalizedStringKey`, `String.LocalizationValue`), which are real compile
  errors on the Mac.

The figure's Metal path (3 November 2026, the GPU mesh plan's phase P2): `stubs/Metal.swift` and `stubs/QuartzCore.swift`
hold the device, buffers, textures, pipeline and encoders, `CAMetalLayer`, `CADisplayLink` and `CACurrentMediaTime()`; UIKit
re-exports QuartzCore, as the SDK's does, and `stubs/ui/SwiftUIMore4.swift` adds `UIViewRepresentable`, `displayScale` and
`ImageRenderer`. With them `canImport(Metal)`, `canImport(QuartzCore)` and `canImport(UIKit)` are true here, so the iOS-only
`FigureMetalView` is checked too. Code that needs the Objective-C runtime (the display link's target and selector) sits under
`#if _runtime(_ObjC)` and is read, not compiled, on Linux.

## Limits

- **Stubs are not the SDK.** SwiftUI modifiers all return one generic wrapper, so result-builder inference is easier
  than with the real `ModifiedContent` types; overloads the stubs leave out and availability (`@available`, iOS 27
  `#available` paths) are not checked.
- **No deprecation warnings.** Stubs carry no deprecation attributes (except `UIWindow.init()`); search for deprecated
  APIs by hand before relying on a zero-warning result.
- **Not covered:** asset catalogs, Info.plist and entitlements, string-catalog extraction, linking, signing, App Intents
  metadata, run-time and preview behaviour. Packages compiled without bodies (Storage, WhoopClient, HealthKitSource,
  Ingestion, the pure packages) contribute only their public API; `tools/linux-check/run.sh` and the Mac round cover
  their bodies.
