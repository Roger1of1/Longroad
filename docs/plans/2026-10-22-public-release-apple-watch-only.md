# Public release scope: Apple Watch only, WHOOP hidden from the public build

Date: 22 October 2026. Status: **owner decision recorded; implementation not started** (waits for the Field Notebook branch to pass Roger's Mac round).

## 1. Decision (Roger, 22 October 2026)

- The first public App Store release is built around **Apple Watch** (Apple Health) as the only night-data source.
- The **WHOOP path is hidden from the public**: it is neither visible nor reachable in the public build. The code stays, keeps its tests, and keeps working for Roger in an internal build.
- Release flow:
  1. Roger uses the app daily through **TestFlight internal testing** (team members only; no App Review for internal builds — to be confirmed by the research note in section 8).
  2. As soon as a build is green on the Mac, submit it to App Review with **"Manually release this version"**, so the first review feedback arrives early without making the app public.
  3. When the artist's art (and the app icon, D-UI-11) is in, upload a new build, have it reviewed (approval is per build), then release manually.

## 2. Why

- **Review risk.** A third-party account, a developer-credentials form, and questions about WHOOP API authorization (guidelines 5.1.2 / 5.2) all add rejection risk; a reviewer also cannot test the WHOOP path without a WHOOP account. The Apple Watch path is testable by Apple.
- **One data source for the first evaluation.** LP3 (issued forecasts) and LP6 (calibration trial) are easier to read when every public user's nights come from the same source.
- **Already supported.** Lane I (phase 7, T29–T38) made "Apple Watch is enough" a first-class path (R-P7-I19); engines, replay sections 23–35 and the Field Notebook UI already handle Apple-Watch-only users and avoid naming WHOOP to them.
- WHOOP's written permission (release doc, B4) stays on file for a later release.

## 3. Mechanism

- **Compile-time build variant, not a runtime or remote switch.** Guideline 2.3.1 forbids hidden, dormant or undocumented features; a secret in-app unlock or a server flag would be exactly that. Two variants of the same app record:
  - **Public** (App Store; the build submitted for review): no WHOOP.
  - **Internal** (Roger's own use: Xcode install or a TestFlight internal-only build with its own build number, never submitted for App Store review): WHOOP available as today.
- **Where the flag lives.** `SWIFT_ACTIVE_COMPILATION_CONDITIONS` set in `project.yml` reaches the App and Widget targets only, not the Swift packages. So the App target reads it once (proposed name `LONGROAD_WHOOP`, present in the Internal configuration and in Debug) and passes a plain `Bool` (e.g. `whoopAvailable`) into the composition root (`AppEnvironment.production`), which hands it to the models that need it. Package code takes it as a parameter, which keeps it testable and deterministic.
- **Configurations.** Debug: WHOOP on (existing development and UI tests keep working), plus a DEBUG-only launch argument (e.g. `-DVPublicBuild`) that forces the public behaviour so UI tests and the screenshot tour can cover it. Release: public (WHOOP off). New "Internal" configuration: Release + `LONGROAD_WHOOP`.
- **Guard against shipping the wrong variant.** The archive/upload checklist (release doc section 8) and, if practical, a build-phase check refuse to submit an Internal build for App Store review.

## 4. What the public build must not show or do

Inventory to confirm during implementation (66 App files mention WHOOP today; many already switch on the night source, e.g. `SessionEntry.mentionsWhoop`, `NotificationSettingsModel.mentionsWhoopAlerts`, the detail pages' "Data by WHOOP"):

- **Onboarding:** the night-data page shows only the Apple Watch path (no credentials form, no "Sign in with WHOOP", no "Use WHOOP" link); the duplicate-steps page (`WhoopWritesStep`) never appears.
- **Settings:** no WHOOP page, no night-source switch (`NightSourceRow`), no cross-source row; data page and delete-all sheet without WHOOP-history wording; alert-layers footnote without the WHOOP sentence.
- **Home, detail pages, focus, Live Activity, widget:** no WHOOP wording (already true when the night source is Apple Watch — verify the night source can never become `.whoop`).
- **Night source:** fixed to `.appleWatch` in the public build (note `TriggerHub` currently defaults its parameter to `.whoop`; the composition root must pass the right value everywhere).
- **Network:** no WHOOP network calls; the WHOOP reader, authorizer and credential store are not constructed in the public build.
- **Strings and metadata:** methods page, paywall "What's included", App Store description (release doc lines with "WHOOP or Apple Watch"), review notes, screenshots — public wording names Apple Watch only. Keywords already exclude WHOOP (guideline 2.3.7).
- **Privacy:** the privacy manifest stays "data not collected". The privacy policy must stay word-for-word with the web version; whether its WHOOP section stays (as a future option) or the public text drops it is Roger's call (section 7).

## 5. Tests and validation

- Pure tests for the composition decision (`whoopAvailable == false` → night source Apple Watch, no WHOOP routes, no WHOOP strings selected).
- UI tests and screenshot tour run the public behaviour (`-DVPublicBuild`) for onboarding, settings and Home; the existing WHOOP UI tests keep running in Debug.
- Mac close-out: build both Release (public) and Internal with zero warnings; UI tests on the public behaviour.
- Device checklist: install the public build over an internal one and confirm stored WHOOP data stays hidden and untouched.

## 6. Documents to update with the implementation

Spec (onboarding and settings sections), `docs/architecture.md` ("two kinds of users" → public release is Apple-Watch-only), `docs/release/app-store-submission.md` (description, review notes, screenshots, archive checklist), `docs/progress.md` (section 5 "WHOOP master switch" item → decided here), and the research handoff if LP3/LP6 assumptions mention WHOOP users.

## 7. Decisions still needed from Roger

1. Internal variant delivery: Xcode install only, or also TestFlight internal builds (recommended: TestFlight internal, separate build numbers).
2. Privacy policy: keep the WHOOP section in the single public text, or publish a public text without it (it must match the web version word for word either way).
3. Reviewer access: reviewers may not have an Apple Watch with sleep history. Options: describe the example scenes / first-run path in the review notes (current text), add a demo video link, or both (recommended: both).
4. App Store version number for the first release (`VERSION` is 3.0.0; docs say 1.0).

## 8. Facts to confirm

An App Store review research note (review times, TestFlight internal/external rules and limits, manual release behaviour, guideline wording for 1.4.1, 2.1, 2.3.1, 3.1.x, 5.1.x, 5.2) is being prepared on 22 October 2026; this plan will be updated with its verified figures.
