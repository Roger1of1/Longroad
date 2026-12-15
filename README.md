# Longroad

**A private, on-device readiness app for iPhone and Apple Watch.**

![Platform](https://img.shields.io/badge/platform-iOS%2026%2B-lightgrey)
![Swift](https://img.shields.io/badge/Swift-6.2-orange)
![Data](https://img.shields.io/badge/data-on--device%20only-2f6f4f)

Longroad turns last night's recovery and today's activity into a single picture: a small figure walking up a hillside.
The steepness of the slope is how much resistance your body has today, how far the figure has walked is how far you've come,
and the sky is your mental-energy forecast for the next few hours. Open the app and every element of the picture comes with
the number behind it and a plain-language explanation.

Everything is computed on the phone. There is no server, no account and no third-party SDK.

---

## Contents

- [What it does](#what-it-does)
- [Design principles](#design-principles)
- [Project status](#project-status)
- [Getting started](#getting-started)
- [Testing](#testing)
- [Architecture](#architecture)
- [Repository layout](#repository-layout)
- [Documentation](#documentation)
- [Privacy](#privacy)

## What it does

| | |
|---|---|
| **One glance** | The home screen and the widget show one hand-drawn scene. The picture itself never shows raw metrics. |
| **The numbers behind it** | In the app, each part of the scene has a readout (resistance, forecast, body age, today's road) that opens into a detail page explaining what it is based on. |
| **A field notebook around the picture** | Outside the picture, the app reads like a field notebook: each readout is a dated entry on gridded paper, pen blue marks what you can tap, timers are shapes rather than numbers, and there is a matching dark version. |
| **Daily readiness** | A personal state model (discounted dynamic linear model, acute change detection with a confirmation layer, long-term trends) learns your own normal from overnight data. |
| **Body age** | A weekly estimate from slow-moving signals (cardio fitness, sleeping heart rate, sleep regularity, walking speed), shown as a range. |
| **Mental-energy forecast** | A two-process model of sleep pressure and circadian rhythm, scored against your own check-ins. |
| **Focus sessions** | Reading sessions with walking breaks, paced by today's slope, plus a Live Activity. |
| **Personal experiments** | Randomized N-of-1 experiments with honest statistics (Newey–West, confidence sequences). |
| **Apple Watch is enough** | The App Store build reads Apple Watch only. WHOOP 5.0 / MG support stays in the code and in an internal build (see [the release scope](docs/plans/2026-10-22-public-release-apple-watch-only.md)). |

| | |
|---|---|
| App Store name | Longroad: Daily Readiness |
| Bundle ID prefix | `com.longroad.app` (App Group `group.com.longroad.app`, URL scheme `longroad://`) |
| In-app purchase | One-time unlock (`com.longroad.app.unlock`, $12.99) with a 14-day free trial: what the code sells until launch. The three-tier pricing baseline replaces it then ([CLAUDE.md](CLAUDE.md), "Pricing baseline") |
| Platform | iPhone, iOS 26 or later; features that need iOS 27 switch on automatically |

## Design principles

- **Auditable rules, no black boxes.** Every threshold traces back to a source in the specification. No LLM generates advice.
- **Show uncertainty.** Ranges, not false precision. Low-confidence signals only shade the picture; they never trigger a notification.
- **Degrade honestly.** When data is missing or poor, the app says so instead of reusing yesterday's value.
- **Never rewrite the past.** A day's verdict, once shown, is not changed afterwards; recalculations are recorded alongside it.
- **Pre-register before tuning.** Any parameter that can trigger a notification is chosen against a pre-registered goal on a synthetic population, then confirmed on held-out seeds.
- **Wellness, not medicine.** Longroad is not a medical device.

## Project status

| Area | Status |
|---|---|
| Data foundation, model engine, scene and focus (phases 1–3) | Done |
| Algorithms, action engine (phases 4, 4b) | Done |
| English copy, purchase and data rights, hardening (phase 5) | Done |
| Algorithms and data products, Apple-Watch-only support (phase 7) | Done |
| Gray-box UI: paywall, onboarding, settings, scene, focus, widget, methods (phase 6) | Done |
| Final UI in the "Field Notebook" style, cards on every screen: home readouts and detail pages, focus, check-in, paywall, settings, methods, onboarding, Live Activity | Done |
| Hand-drawn artwork | The illustrator's watercolor figure at three ages (the child, the grown-up in his coat, the older man with his cane) and the app icon are in; her next batch (the scenery, a hanging scarf tail, the five rating figures) waits on timing |
| Figure animation | In `main` since 13 November 2026 (pull request #6): one clip player, the walk and the run, sitting on the ground to rest and read, a figure that breathes and acts in every posture, drawn at the day's age ([handoff](docs/handoffs/figure-animation.md)). On the work branch: the actions pruned by age and energy, four kinds of slope, and the illustrator's figure as drawn frames on the scene Home and in a moving Home Screen widget, both in the Internal and Beta builds only ([drawn Home](docs/handoffs/drawn-home.md), [widget animation](docs/handoffs/widget-animation.md)) |
| Product v3 | On the work branch: the Notebook hub and the metric pages in every build; the scene as Home in the Internal and Beta builds, while the public build keeps the classic Home ([plan](docs/plans/2026-11-13-product-v3.md)) |
| TestFlight and App Store submission | First build (1.0.0) uploaded to App Store Connect on 27 October 2026; the latest upload is Beta 1.0.0 (2258.2), 2 December 2026, from the work branch ([every upload](docs/release/builds.md)); the on-device checklist is open |

Latest full verification before a merge into `main` (12 November 2026, on macOS, pull request #6): 5,187 package tests pass, the app and
widget build with zero warnings in all four configurations, and the 100 UI tests that ran pass. `main` has not moved since; the work
branch `claude/sleepy-meitner-fcf9up` is more than 500 commits ahead, and its latest full round (6 December 2026) passed 5,535 package
tests and 119 UI tests with zero warnings. The current state is in [docs/progress.md](docs/progress.md); engine versions and the full
history are in [CHANGELOG.md](CHANGELOG.md).

## Getting started

**Requirements:** macOS 15 or later, Xcode 26.3 or later (Swift 6.2), and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
# One-time setup per clone: merge driver for the String Catalog
git config merge.xcstrings.driver "python3 tools/strings.py merge %O %A %B"

# Run the package tests
swift test --no-parallel

# Generate and open the Xcode project (it is generated, not committed)
tools/generate-project.sh
open Longroad.xcodeproj
```

To run on a device, set your team first: `export DEVELOPMENT_TEAM=<your team ID>` before `tools/generate-project.sh`.

The App Store (Release) and TestFlight Beta builds read overnight data from Apple Watch only. The Debug and Internal builds can also
connect WHOOP, which requires the Client ID and Secret of a WHOOP developer app, stored only in the Keychain.

## Testing

```sh
swift test --no-parallel                      # Fast suite (about 5 minutes on a Mac)
DV_SLOW_TESTS=1 swift test --no-parallel      # Full suite, required before merging (about 15 minutes)

xcodebuild test -project Longroad.xcodeproj -scheme Longroad \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:LongroadUITests
```

- Tests must run with `--no-parallel` (suites that create a SwiftData container are only stable serially).
- Large-scale tests (Monte Carlo, multi-seed convergence, long series) run a reduced version by default; the full version runs with `DV_SLOW_TESTS=1`.
- Source guards check the String Catalog (both languages, no dead keys, sentence-case English), Dynamic Type rules, the determinism of the computation packages,
  the bundled fonts and the generated icon catalog, and that there are no third-party dependencies (the only third-party material in
  the app and widget is four SIL Open Font License fonts, shipped with their license texts; the standalone example in
  `examples/widget-animation-mvp/`, which is never linked into the app, adapts MIT-licensed code with its notices in `Licenses/`).
- UI tests launch the app in a debug-only harness (temporary store, stubbed data sources, scripted purchases), find elements by accessibility
  identifier, take a screenshot tour in English and Simplified Chinese, and run Xcode's accessibility audit.
- `tools/mac-close-out.sh` runs everything on a Mac in one go and commits the results; `tools/linux-check/` compiles and tests the pure
  computation packages on Linux. See [tools/README.md](tools/README.md).

## Architecture

```
App / Widget (Xcode targets)
  └─ AppPresentation (view models)  ·  SceneRendering (draws the scene)  ·  WidgetCore
       └─ AppCore (pipeline trigger hub and app services)
            └─ Ingestion (fetch, backfill, daily settlement, engine service)
                 ├─ Engines: ModelEngine · AgeEngine · SceneEngine · ActionEngine · Experiment · FocusSession · Insights
                 └─ Data sources and storage: WhoopClient · HealthKitSource · Storage (SwiftData)
                      └─ VitalsCore (domain model, calendar, bilingual copy)

Mac tools: lr-inspect (real-data audit; `lr-inspect lp6` runs the LP6 trial analysis) · EngineReplayCLI (synthetic-population replay lab) · CalibrationTrialCLI (LP6 trial analysis on exports or synthetic data, also on Linux)
```

The computation packages are deterministic value-type code: they never read the clock, use system randomness, or depend on SwiftData or
HealthKit, so replaying the same observations always produces bit-identical output. See [docs/architecture.md](docs/architecture.md)
for layers, data flow, storage, versioning rules and how to extend the app.

The interface uses one design system, "Field Notebook": color tokens, bundled fonts, generated marks and the rating figures live in `Shared/Notebook`
(shared with the Live Activity), the app's components in `App/Notebook`. The logic behind each readout is a set of pure functions in
`AppPresentation`, tested like the rest of the packages.

## Repository layout

```
App/            iOS app: composition root, system-framework adapters, views (Field Notebook components in App/Notebook), debug-only UI test harness
Widget/         WidgetKit widget and Live Activity
Shared/         Shared by app and widget: Live Activity attributes, App Intents, String Catalog, Field Notebook fonts, marks, color tokens and rating figures
Sources/        Swift package LongroadKit: 16 libraries and 3 command-line tools
Tests/          One Swift Testing target per library, plus shared test support
UITests/        XCUITest: key flows, screenshot tour, accessibility audit
docs/           Specification, plans, architecture, progress, validation checklist, replay results, research
tools/          Project generation, verification, data audit, strings and reference implementations
Package.swift   Package manifest (every dependency is annotated with its reason)
project.yml     Xcode project definition (XcodeGen)
```

## Documentation

- [Review guide](docs/handoffs/2026-11-20-review-guide.md): the way in to the current work branch, its areas, the validation still owed and the branches not merged.
- [Figure animation handoff](docs/handoffs/figure-animation.md): the walk, the action clips, the parts lab and its tools.
- [Widget animation handoff](docs/handoffs/widget-animation.md): how the drawn-figure Home Screen widget moves (Internal and Beta builds only): the timer-font technique, the loop and relay lanes, the bake, the checks and the known limits.
- [Standalone widget animation MVP](examples/widget-animation-mvp/): the independent app/extension example of October 2026 the technique came from, artwork exporter, fonts and measured playback evidence.
- [Builds](docs/release/builds.md): every upload to App Store Connect.
- [Product v3 plan](docs/plans/2026-11-13-product-v3.md) and the [subscription and analytics plan](docs/plans/2026-11-20-subscription-analytics-plan.md) (a proposal; the pricing baseline is in CLAUDE.md).

The documents written before 14 October 2026 are in Chinese: the specification, the phase plans, the early research, the
on-device checklist and the App Store submission material. Everything since is in English, and so are the guides (this README,
[CONTRIBUTING](CONTRIBUTING.md), the architecture, the documentation index and the tools' guide, translated on 14 December 2026),
the handoffs, the standalone example and the user interface.

| Document | Contents |
|---|---|
| [Specification](docs/specs/2026-09-12-dual-wearable-health-app-design.md) | The single source of truth: goals, data sources, models, parameters and their evidence |
| [UI design decisions](docs/specs/ui-design-decisions.md) | Art direction and the Field Notebook style; mocks in [docs/specs/ui-mocks/](docs/specs/ui-mocks/index.html) |
| [Architecture](docs/architecture.md) | Layers, data flow, storage, determinism and extension guide |
| [Progress](docs/progress.md) | Current status, owner decisions, blockers and next steps |
| [Documentation index](docs/README.md) | Plans, validation checklist, replay results, release material, research |
| [Contributing](CONTRIBUTING.md) | Workflow, commit format, pre-registration, localization, verification |
| [Changelog](CHANGELOG.md) | Changes by phase, and what is on the work branch but not yet in `main` |
| [Working rules](CLAUDE.md) | The working rules for the agents that maintain the repository (the single source of them) |

## Privacy

- Health data stays on the device and is excluded from iCloud backup. The only backup is an encrypted export the user creates.
- No analytics, crash reporting, advertising or other third-party SDKs; the App Store privacy label is "Data Not Collected". A later subscription may add
  RevenueCat and opt-in PostHog analytics, each approved by name and never with health data; neither is in the code, and the label and
  policy change only when one is added ([plan](docs/plans/2026-11-20-subscription-analytics-plan.md)).
- Diagnostics are kept on the device and shared only if the user chooses to send a report.

The privacy policy is in [docs/privacy-policy.md](docs/privacy-policy.md).

---

This repository is private. All rights reserved; no use or distribution without permission.
