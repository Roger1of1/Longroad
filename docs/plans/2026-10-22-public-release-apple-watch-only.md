# Public release scope: Apple Watch only, WHOOP hidden from the public build

Date: 22 October 2026. Status: **implemented on `claude/public-build` (23 October 2026), not merged; waits for Roger's Mac round** (Debug, Release and Internal builds with zero warnings, unit tests, UI tests including `PublicBuildTests`) and the device check in section 5. Mechanism as in section 3: `LONGROAD_WHOOP` in Debug and the new Internal configuration, read once in `App/BuildVariant.swift`; Release is the public build. Section 7 answered on 23 October 2026. App Store review facts checked against Apple's pages on 22 October 2026 (section 8; estimates and unverified items are marked); the proposed release-flow refinement in section 1 and the new items in section 7 (5–11; item 10 needs no call) wait for Roger.

## 1. Decision (Roger, 22 October 2026)

- The first public App Store release is built around **Apple Watch** (Apple Health) as the only night-data source.
- The **WHOOP path is hidden from the public**: it is neither visible nor reachable in the public build. The code stays, keeps its tests, and keeps working for Roger in an internal build.
- Release flow:
  1. Roger uses the app daily through **TestFlight internal testing** (team members only; no App Review for internal builds — to be confirmed by the research note in section 8).
  2. As soon as a build is green on the Mac, submit it to App Review with **"Manually release this version"**, so the first review feedback arrives early without making the app public.
  3. When the artist's art (and the app icon, D-UI-11) is in, upload a new build, have it reviewed (approval is per build), then release manually.

### Proposed refinement (App Store research, 22 October 2026; waits for Roger, section 7 item 11)

Not decided. It keeps steps 1 and 3 and "Manually release this version" for every App Store submission. It replaces step 2: by default nothing goes to App Review before the art, unless the conditions in step 3 below hold. Facts and sources: section 8.

1. **Step 1, confirmed.** TestFlight internal: up to 100 App Store Connect users, each build testable for 90 days. Internal builds need no App Review. Apple does not say this in those words; it is implied by "If you invite external testers, your beta build may require review."
2. **Proposed: early review signal.** When the public (Apple-Watch-only) build is green on the Mac, add it to a **small external TestFlight group** (a few trusted people; public link off or capped). The group's first build gets Beta App Review against the App Review Guidelines: "A review is required only for the first build." Guideline 2.2 sends betas to TestFlight but says TestFlight builds "should comply with the App Review Guidelines". Whether placeholder art passes Beta App Review is not published (unverified); say in the test notes that the art is a placeholder. An Apple DTS engineer suggested external TestFlight as this kind of pre-check on the developer forums (April 2026). Also book an **App Review appointment** (30 minutes, Tuesdays and Thursdays) for the open questions: the $0 trial, the body-age and readiness wording under 1.4.1, how a reviewer without Apple Watch sleep history can evaluate the app, the WHOOP code in the public binary (section 3), whether an individual account is acceptable under 5.1.1(ix) (section 7, item 6), and whether placeholder art is acceptable in a TestFlight beta. Limits: the appointment "doesn't replace, expedite, or guarantee the outcome", and Apple publishes nothing on whether passing Beta App Review predicts App Store approval.
3. **Proposed: optional held submission.** Submit to App Review before the art only if the build is final apart from art (final icon, nothing labelled placeholder, working in-app purchases) **and** the art is more than about a month away. Apple says placeholder content "cannot be approved", so an earlier build risks a guideline 2.1 rejection. An approved build waits in Pending Developer Release. Apple emails a reminder after 30 days and documents no maximum.
4. **Proposed: art build.** When the artist's art (and the app icon, D-UI-11) is in, upload a new build and submit it with "Manually release this version". It is reviewed from scratch either way: approval belongs to one build, and removing a held version sets it to Developer Rejected, after which "the review process will start over". Then release manually; the app "may take up to 24 hours" to appear.

## 2. Why

- **Review risk.** A third-party account, a developer-credentials form, and questions about WHOOP API authorization (guidelines 5.1.2 / 5.2) all add rejection risk; a reviewer also cannot test the WHOOP path without a WHOOP account. The Apple Watch path is testable by Apple.
- **One data source for the first evaluation.** LP3 (issued forecasts) and LP6 (calibration trial) are easier to read when every public user's nights come from the same source.
- **Already supported.** Lane I (phase 7, T29–T38) made "Apple Watch is enough" a first-class path (R-P7-I19); engines, replay sections 23–35 and the Field Notebook UI already handle Apple-Watch-only users and avoid naming WHOOP to them.
- WHOOP's written permission (release doc, B4) stays on file for a later release.

## 3. Mechanism

- **Compile-time build variant, not a runtime or remote switch.** Guideline 2.5.19 (added 16 October 2026; Apple's news says this was "formerly covered in Guideline 2.3.1") reads: "Don't include any hidden, dormant, or undocumented features in your app". A secret in-app unlock or a server flag would be exactly that. Two variants of the same app record:
  - **Public** (App Store; the build submitted for review): no WHOOP.
  - **Internal** (Roger's own use: Xcode install or a TestFlight internal-only build with its own build number, never submitted for App Store review): WHOOP available as today.
- **Open question (unverified).** The WHOOP package code stays in the public binary, only unreachable. Whether a reviewer would call that a "dormant" feature under 2.5.19 is unknown. Ask at the App Review appointment (section 1, proposed refinement, step 2) before the first App Store submission.
- **Where the flag lives.** `SWIFT_ACTIVE_COMPILATION_CONDITIONS` set in `project.yml` reaches the App and Widget targets only, not the Swift packages. So the App target reads it once (proposed name `LONGROAD_WHOOP`, present in the Internal configuration and in Debug) and passes a plain `Bool` (e.g. `whoopAvailable`) into the composition root (`AppEnvironment.production`), which hands it to the models that need it. Package code takes it as a parameter, which keeps it testable and deterministic.
- **Configurations.** Debug: WHOOP on (existing development and UI tests keep working), plus a DEBUG-only launch argument (e.g. `-DVPublicBuild`) that forces the public behaviour so UI tests and the screenshot tour can cover it. Release: public (WHOOP off). New "Internal" configuration: Release + `LONGROAD_WHOOP`.
- **Guard against shipping the wrong variant.** The archive/upload checklist (release doc section 8) and, if practical, a build-phase check refuse to submit an Internal build for App Store review. Uploading Internal builds as "TestFlight Internal Only" adds Apple's own guard: for such builds "you can't submit them for external testing or to customers."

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

**Decided by Roger on 23 October 2026** (answers to the questions below; the items keep their text for the record):

- Item 1: internal variant also as TestFlight internal builds, with their own build numbers.
- Item 2: the public privacy policy text drops the WHOOP section (it comes back with a later WHOOP release); web and in-app text stay word for word the same.
- Item 3: review notes only, **no demo video**.
- Item 4: first App Store version **1.0.0**.
- Item 5: age rating answered honestly, **9+**.
- Item 6: submit with the existing account; switch to an organisation only if App Review asks under 5.1.1(ix).
- Items 7–8: storefronts **United States and the EU** (Roger reports the EU trader verification is already done); China mainland left out until the ICP question is answered.
- Item 9: trial display name **"14-day Trial"**.
- Item 11: release route: TestFlight internal for daily use and, in parallel, an App Store submission with "Manually release this version"; the first submission is treated as a way to learn the review findings, not as the release build.
- New: the privacy policy is hosted on GitHub Pages from this repository (Roger enables Pages; Claude prepares the page and fills `AppCoreConstants.Links.privacyPolicy`).

**Decided by Roger on 26 October 2026:** the app stays a free download with the free 14-day trial, and after it a **one-time unlock at $12.99** (was $8.99), permanent, not a subscription. Only the price changes: the app shows the App Store's `displayPrice`, so nothing in the code states it; set the `com.longroad.app.unlock` price in App Store Connect. The local StoreKit configuration, the DEBUG sample store, previews, test fixtures and the store texts now say $12.99.


1. Internal variant delivery: Xcode install only, or also TestFlight internal builds (recommended: TestFlight internal, separate build numbers).
2. Privacy policy: keep the WHOOP section in the single public text, or publish a public text without it (it must match the web version word for word either way).
3. Reviewer access: reviewers may not have an Apple Watch with sleep history. Options: describe the example scenes / first-run path in the review notes (current text), add a demo video link, or both (recommended: both). Apple asks apps with required hardware for "a video (not a screen recording)" of the app on a physical device. Whether Apple Watch counts as "required hardware" is our reading; filming the iPhone and Apple Watch with a camera is the safe choice either way.
4. App Store version number for the first release (`VERSION` is 3.0.0; docs say 1.0).

New items from the App Store research (22 October 2026; details in section 8 and the release doc):

5. **Age rating answers. Roger's call.** Recommended: "Health or Wellness Topics" = Yes, because Longroad suggests easier days, walk breaks and earlier bedtimes. That gives **9+**, not the 4+ in the release doc's older draft. "Medical or Treatment Information": recommended None. Apple's definition ("Content that provides diagnoses or guidance around the management of medical conditions or health and wellness") is broad; our reading is that a one-off prompt to measure blood pressure and see a doctor is not such guidance (that prompt was removed on 1 November 2026, decision 12, F1, and since 2 November the app reads no blood pressure at all). Infrequent would give 13+, Frequent 16+. Guideline 2.3.6: answer "honestly".
6. **Individual or organisation developer account. Roger's call.** Guideline 5.1.1(ix): apps that "provide services in highly regulated fields (such as … healthcare …) or that require sensitive user information should be submitted by a legal entity … and not by an individual developer." Our reading: health data is plausibly "sensitive user information", so the second trigger may apply even though Longroad provides no healthcare service. Apple does not publish how strictly this applies to read-only HealthKit wellness apps from individuals. An individual account shows Roger's legal name as the seller. An organisation needs a D-U-N-S number (up to 5 business days, then up to 2 more for Apple to receive it). First confirm which kind the current account is.
7. **EU DSA trader status and the public address. Roger's call.** App Store Connect asks for the declaration at the next new-app submission if the account has not made it yet, "Even if you don't distribute apps in the EU". In-app purchase revenue is one of the trader factors. A trader distributing in the EU has "an address, phone number, and email address" shown on the EU product page. Options: publish trader contact details, or leave the EU out of the first release.
8. **Storefront list. Roger's call.** Pick the countries or regions explicitly (up to 175). Ratings are per storefront, so a short first list keeps early ratings off the other pages. China mainland: some apps need an ICP Filing Number, and without one the app is not available there; whether Longroad needs one is unverified. Recommended: start with the US and perhaps a few English-speaking storefronts; leave China mainland out until the ICP question is answered.
9. **Trial product display name. Recommended; Roger confirms.** Rename "14-Day Free Trial" to **"14-day Trial"**, the naming convention in guideline 3.1.1 ("XX-day Trial."). The product ID `com.longroad.app.trial14` stays. How strictly reviewers apply the name is not public; the rename costs nothing.
10. **Store screenshots without prices. Conservative reading of 2.3.7; recommended, no call needed.** Guideline 2.3.7: "Metadata such as app names, subtitles, screenshots, and previews should not include prices, terms, or descriptions that are not specific to the metadata type." The paywall ($12.99) leaves the store set and is used only as the in-app purchase review screenshot.
11. **Early review route (section 1, proposed refinement). Roger's call.** Small external TestFlight group plus an App Review appointment first; a held App Store submission only if the build is final apart from art and the art is more than about a month away.

## 8. App Store facts (checked against Apple's pages, 22 October 2026)

Sources, quotes, risk per guideline and the full unverified list: [App Store review and release research](../research/2026-10-22-app-store-review-and-release.md). Guideline quotes are from the version "Last Updated: October 16, 2026". Most Apple Help pages carry no date.

- **Review time.** Apple: "typically reviewing at least 50% of submissions in less than 24 hours and 90% in less than 48 hours." Apple names three reasons for longer reviews, two of which fit Longroad 1.0: "Limited review history" and "enabled entitlements" (HealthKit). "Required documentation" applies only if documents are attached (for example, if an organisation account or WHOOP rights come into play). Forum posts from August–October 2026 report first submissions waiting about 4 to 12 days, and one submission (not stated as a first) 21 days (anecdotal). Planning estimate, **not Apple's number**: 1–2 weeks for a clean first pass; about 2–4 weeks with one round of rejection or questions; about 3–6 weeks with two.
- **Rounds.** Resubmitting starts a new review. A metadata-only problem is fixed by editing the metadata and replying, with no new build. A call with App Review is "typically completed within three to five business days". Placeholder content "cannot be approved", and Apple says "over 40% of unresolved issues are related to guideline 2.1" (completeness).
- **In-app purchases.** The first non-consumable must go in with an app version, so both products are reviewed with 1.0. "The app can only publish when all items in the submission are accepted." Paid in-app purchases do not work in review until the Paid Apps agreement is active.
- **TestFlight.** Internal: up to 100 App Store Connect users, 90 days per build, no review (implied, not stated verbatim). External: up to 10,000 testers; the first build gets a full review; up to six builds per 24 hours for review. Apple publishes no figure for how long Beta App Review takes. TestFlight in-app purchases run in the sandbox and are not charged.
- **Release.** Three options: manual, automatic after approval, or automatic but no earlier than a date. After you click Release This Version, the app can take up to 24 hours to appear; during that time the release can be cancelled ("Cancel This Release"). Pending Developer Release has no documented expiry; Apple emails a reminder after 30 days. Phased release applies to updates only.
- **Deadlines.** From April 2027, uploads must be built with the iOS 27 SDK, and every submission needs iPhone Duo screenshots. Apple does not say whether an approved build made with an older SDK can still be released after that date.
- **Not for the first release.** Unlisted distribution is refused for beta or prerelease apps, and the only documented change after approval is public → unlisted, never back. Pre-order publishes a searchable product page, and in-app purchases are not eligible.
- **Still unverified.** Whether a held, never-released approval counts as review history; whether approved in-app purchases keep that status if the held version is withdrawn; whether Longroad needs a China ICP Filing Number; whether the unreachable WHOOP code counts as "dormant" (section 3); whether placeholder art passes Beta App Review (section 1, proposed refinement).

## 9. Purchase-free Beta build (decision of 27 October 2026)

- **Decision (Roger, 27 October 2026):** "现在测试版本不需要有任何付费的部分，把那块板块隐藏" (the test version needs no paid part; hide that section). Implemented on `claude/free-beta`, waiting for a Mac round.
- **Mechanism:** as in section 3, a compile-time condition, `LONGROAD_FREE`, never a runtime TestFlight or sandbox check: guideline 2.5.19 forbids hidden or dormant switches, and App Review also runs in the sandbox, so such a check would hide the purchase from the reviewer. The new **Beta** configuration is Release + `LONGROAD_FREE` (scheme `Longroad Beta`, build number `<commits>.2`); **Internal** gains `LONGROAD_FREE`; **Release** (the App Store build, the one submitted for review) and **Debug** (the paywall UI tests) keep the purchase exactly as before. The App reads the flag once (`BuildVariant.purchasesAvailable`) and passes a Bool through the composition root; the widget reads it itself.
- **Behaviour:** unlocked for good from launch. No trial clock, lock or paywall; the StoreKit purchase store is not constructed and `Transaction.updates` is not observed; the widget is unlocked by its own compile-time flag and ignores any access cache an earlier install left. Hidden: Settings "Longroad Unlock" (status, paywall link, Restore purchases), the onboarding trial page, the lock card, "Your free trial ends within a day", the paywall sheet and the DEBUG shortcuts to it, the data page's unlock note and the delete-all sheet's App Store purchase line.
- **Left as is:** the in-app privacy policy keeps its "Purchases and Free Trial" and "When Access Ends" sections, because it stays word for word the same as the hosted page (section 7, item 2). Whether the Beta should show a shorter text is Roger's call.
- **Distribution:** upload Beta as "TestFlight Internal Only" unless Roger later wants external testers; never add a Beta or Internal build to an App Store version (release doc section 8, item 14).
