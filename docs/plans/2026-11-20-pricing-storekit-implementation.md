# Pricing baseline on StoreKit 2: implementation (20 November 2026)

Roger's pricing baseline of 20 November 2026 (CLAUDE.md, "Pricing baseline": "以后就拿这个作为基准不改了") built into the app:
a three-tier paywall sold through **StoreKit 2 only**, no third-party SDK (RevenueCat, PostHog and any attribution SDK are not
part of this work; `ThirdPartyDependencyGuardTests` is unchanged).

**Branch status (Roger, 20 November 2026):** this code waits on its own branch (`claude/pricing-storekit`) and is **not merged**
into the work line until Roger says the app is ready to launch: the current builds are test builds. So CLAUDE.md is not edited
here, and `docs/progress.md` only gains an entry for each merge into this branch (CLAUDE.md, "Handoff discipline"; the first on
5 December 2026, "Re-synced with the work branch" below); the coordinator records the branch on the main line. The shared
documents changed with the code (`docs/release/app-store-submission.md`, the purchase-rights plan, the privacy policy and its
site copies) ride along when it is merged.

| Tier | Product ID | Type | Price (US) | Trial | Role |
|---|---|---|---|---|---|
| Yearly, **selected by default** | `com.longroad.app.yearly` | auto-renewable subscription, group "Longroad", level 1, 1 year | $39.99 | Apple's introductory offer: 2 weeks free, renews automatically | the main plan |
| Monthly | `com.longroad.app.monthly` | auto-renewable subscription, same group, level 2, 1 month | $7.99 | none | the anchor: the yearly costs about five months |
| Lifetime | `com.longroad.app.unlock` (the earlier unlock's ID, new name and price) | non-consumable | $99.99; **$59.99** early-bird for the first three months (a scheduled price change) | none | for people who do not want a subscription |

The $0 non-consumable "14-day Trial" (`com.longroad.app.trial14`) is retired from the code; nobody bought it or the $12.99
unlock (the app is not on the App Store), so nothing is migrated.

## What changed, by area

**Policy (AppCore, pure, no StoreKit import).**
- `EntitlementProduct`: `yearly`, `monthly`, `lifetime` (= `com.longroad.app.unlock`); `isSubscription`.
- `EntitlementTransaction` gains `expirationDate`, `isIntroductoryOffer` (the free trial: `Transaction.offer?.type ==
  .introductory`; the yearly plan's two weeks are Longroad's only introductory offer) and `isUpgraded`.
- New `EntitlementRenewal`: a value mirror of `Product.SubscriptionInfo.Status` (renewal state, auto-renew, billing grace end,
  ownership, verified, signed date).
- `EntitlementState`: `.neverSubscribed`, `.subscribed(EntitlementSubscription)` (product, period start and end, `isTrial`,
  `gracePeriodEndsAt`, `willRenew`), `.expired(endedAt:wasTrial:)`, `.unlocked` (lifetime, and the purchase-free build),
  `.revoked(at:)`. Admitted: `.unlocked` and `.subscribed`.
- `EntitlementPolicy.evaluate(transactions:renewals:now:trustedFloor:)`: only verified transactions and statuses count; Family
  Sharing is not honoured for any product (R-P5-B1 as revised); the trusted-time floor (R-P5-B2) now also holds subscription
  periods and takes the renewal info's signed date; access = a lifetime purchase, or an unrevoked period that has not ended, or
  Apple's billing grace period; otherwise locked with the reason (never subscribed / trial or subscription ended / refunded,
  whichever came last). The rulings as they stand: purchase-rights plan, section 9.
- `EntitlementService`: reads the statuses with the transactions (a failed status read keeps the last ones); re-reads the store
  once when it crosses the end of the access it last reported, so a renewal that has not reached the process yet does not lock
  and unlock; the lock and catch-up rules (R-P5-B7) are unchanged.
- `EntitlementAccessCache` (App Group, read by the widget): `access` = `unlocked` / `subscribed` / `locked`, `expiresAt` (the
  access end) and `renews`. The widget (`WidgetCore.EntitlementAccess`) locks itself at `expiresAt` only for a plan that does
  not renew; a renewing plan stays drawn until the app reruns and rewrites the cache. A pre-tier cache does not decode.
- `EntitlementProductInfo` carries the price as a number (`EntitlementPrice`: amount, currency, storefront locale) and the
  yearly plan's `freeTrialDays` when StoreKit says the Apple Account is eligible.
- Constants: `trialLength` is gone (the trial's length is App Store Connect's); new `cancelNoticeHours` (24, Apple's rule, in
  the terms through a placeholder) and `earlyBirdBelowYearlyMultiple` (2).

**Adapter (`App/Adapters/StoreKitPurchaseStore.swift`, StoreKit 2).** `Transaction.all` mapped with the new fields;
`Product.SubscriptionInfo.status(for:)` for the group the transactions name; `Product.purchase()` for each tier (Apple's sheet
shows the trial to an eligible account); `AppStore.sync()` to restore; `Transaction.updates` and `Transaction.unfinished` as
before; products with `displayPrice`, `price`/`priceFormatStyle` and the introductory free trial gated by
`isEligibleForIntroOffer`. Auto-renew changes made in the system settings are read when the app returns to the foreground (the
composition root's refresh). Manage subscriptions is SwiftUI's `manageSubscriptionsSheet(isPresented:)` in Settings.
`App/StoreKit/Longroad.storekit`: the subscription group with both plans (yearly level 1 with a 2-week free introductory offer,
monthly level 2), the lifetime, billing grace period on. `ScriptedPurchaseStore` (UI tests): the three sample products, the
trial only for an account that never subscribed, purchases that create the right periods; new UI-test scenario
`subscribedTrial`.

**Presentation (AppPresentation).** `PaywallOffer` is the plans (`PaywallPlan`: billed price, trial days, the yearly plan's
per-month equivalent, the monthly anchor in months, the lifetime's early-bird flag, the current plan) with the yearly plan as
the default selection. Early-bird = the lifetime price below twice the yearly price: the regular $99.99 is 2.5 yearly prices and
the early-bird $59.99 is 1.5, ratios Apple keeps on every storefront, so no price is written in code. `PaywallModel`: `select`,
`selection`, `purchaseSelected`, `purchase(_:)`, `startTrial` (the yearly plan's purchase); a pending approval finishes when the
entitlement changes. `LockReason`: `neverSubscribed`, `trialEnded`, `subscriptionEnded`, `refunded`. `PurchaseStatus`:
`subscribed`, `lifetime`, `locked`, `pending`, with `offersManageSubscription`. The "trial ends within a day" line only for a trial
set not to renew. `OnboardingModel`: `.startTrial` or `.subscribe` (the yearly plan).

**UI (App).**
- Paywall (`App/Paywall/PaywallContent.swift`, `PaywallPlanRow.swift`): three plan rows, yearly preselected, each with the
  billed price as its value (the most prominent number, guideline 3.1.2) and, smaller, "That's $3.33 a month." / "The yearly
  plan costs about 5 months of this." / "One payment, not a subscription."; notes "14 days free" (eligible accounts only),
  "Early-bird price", "Current plan". Under them the selected plan's terms, e.g. "14 days free, then $39.99 a year. It renews
  automatically; cancel at least 24 hours before the trial ends so you aren't charged." and "Payment is charged to your Apple
  Account. Manage or cancel anytime in your Apple Account settings."; a subscriber choosing Lifetime is told it does not cancel
  the subscription. Then "Start free trial" / "Subscribe" / "Buy Lifetime", and "Restore purchases", "Terms of Use" (Apple's
  standard EULA, `AppCoreConstants.Links.termsOfUse`) and "Privacy Policy". What's included shows "Paused" only while locked.
- Onboarding's trial page (`TrialStep`, `TrialTerms`): the yearly plan only. The billed price "$39.99 a year" as the hero
  figure, under it the full sentence (14 days free, then $39.99 a year, renews automatically, cancel 24 hours before), then the
  trial's length, "Renews yearly" and "Charged to your Apple Account when the trial ends, unless you cancel."; "Start free trial"
  opens Apple's sheet. Without eligibility: the yearly price with its renewal terms and "Subscribe". Restore, Terms of Use and
  Privacy Policy links under the buttons.
- Settings, "Longroad plans" (`UnlockSection`): the plan (free trial with its tally and end date, and whether it turns into
  the yearly plan; Yearly or Monthly plan with "Renews …" / "Ends …" / "Until …"; a billing-problem line in the grace period;
  Lifetime "Yours for good"), "See other plans" for a subscriber, "Manage subscription" (Apple's sheet) and "Restore purchases".
- The lock card: "Start free trial" before any purchase, "See plans" after; "Your subscription has ended" as a new reason.
- Strings: added, changed and removed through `tools/strings.py`, English and Chinese; the unit keys `paywall.price.perYear` and
  `paywall.price.perMonth` join the lowercase-start lists (`tools/strings.py` and `UIStringCatalogTests`).

**Docs.** `docs/release/app-store-submission.md` (section 2: products and the App Store Connect steps; the description's
PRICING bullets with the Terms of Use line; the review notes' purchase paragraph, 3,869 of 4,000 bytes before the device line);
the purchase-rights plan, section 9 (the rulings as revised); the privacy policy (`PrivacyPolicyContent`, `docs/privacy-policy.md`,
`docs/privacy-site/index.html`, dated November 20, 2026: subscriptions, automatic renewal, deleting data does not cancel) and the
support page.

## What Roger sets up in App Store Connect

The step-by-step list is in `docs/release/app-store-submission.md`, section 2. In short:
1. Remove the old `com.longroad.app.trial14` if it was created.
2. Lifetime `com.longroad.app.unlock` (non-consumable, Family Sharing off): base price **$59.99** from launch and a **scheduled
   price change to $99.99** three months later. The early-bird label disappears by itself when StoreKit reports the new price.
3. Subscription group "Longroad": `com.longroad.app.yearly` (1 year, $39.99, level 1, introductory offer **Free, 2 weeks**) and
   `com.longroad.app.monthly` (1 month, $7.99, level 2); Family Sharing off; **billing grace period on**; localizations and a
   review screenshot (the paywall) for each; attach them to the app version for review.
4. The Terms of Use line in the description (Apple's standard EULA), and the updated privacy site pages copied to
   `Roger1of1/longroad-privacy`.

## Checks

On Linux (this session):
- `python3 tools/strings.py check`: clean.
- `tools/linux-check/run.sh --filter VitalsCoreTests`: the catalog and source guards, among them the updated
  `PaywallCatalogTests` and `CatalogCountNounTests`, the new `StoreKitConfigurationGuardTests` (the `.storekit` products, types,
  periods, intro offer and prices; the same IDs in `EntitlementProduct`; no baseline price written in shipping code) and the
  unchanged `ThirdPartyDependencyGuardTests`.
- AppCore and AppPresentation do not build on Linux, so a probe package (session scratchpad, sources symlinked from the branch,
  warnings as errors) compiled the entitlement files of AppCore, the paywall files of AppPresentation and WidgetCore's
  `EntitlementAccess`, and ran the branch's `EntitlementPolicyTests`, `EntitlementServiceTests`, `PaywallModelTests`,
  `PurchaseStatusTests`, `LockPresentationTests` and `TrialDatesTests` plus a probe of the widget reading the app's cache:
  69 of 69 passed. Mutation check: counting unverified transactions in the policy turns 2 tests red (4 issues); reverted.
- `tools/linux-check/app-typecheck/run-all.sh` (App, Widget, UI tests and the Mac-only packages and test targets against stub
  SDKs): AppCore and AppPresentation with full bodies and SIL, AppCoreTests, AppPresentationTests, WidgetCoreTests and the other
  test targets, App and Widget in Debug, Release, Internal and Beta (type-check and SIL): 0 errors, 0 warnings, no slow
  type-check. LongroadUITests: the known 6 Linux-only errors (`NSPredicate(format:)` ×4, `NSNumber` as `CVarArg`,
  `executionTimeAllowance`), nothing else. Harness changes: the StoreKit stub gained the subscription API the adapter reads
  (`Product.SubscriptionInfo` with its status, renewal state and renewal info, `SubscriptionOffer`, `SubscriptionPeriod`,
  `Transaction.offer`, `isUpgraded`, `subscriptionGroupID`), SwiftUI's stub `manageSubscriptionsSheet(isPresented:)`, XCTest's
  `XCUIElement.isSelected`; and `preview.py` now tags previews with the whole CRC of the file path (with `% 100000`,
  `IndexPage.swift` and `StampPress.swift` collided under this worktree's path and the Debug pass reported 4 false errors).

Only the Mac can check (the next Mac round, `tools/mac-close-out.sh --ui-tests --slow` on this branch):
- The real StoreKit API names and the adapter on device (`Product.SubscriptionInfo.status(for:)`, `Transaction.offer`,
  `isEligibleForIntroOffer`, `manageSubscriptionsSheet`): the stubs were written from the SDK's documented shapes.
- AppCore, AppPresentation and WidgetCore test targets in full (`EntitlementGateTests`, `OnboardingModelTests`,
  `SceneChromeTests`, `SceneScreenModelTests`, `PrivacyPolicyContentTests`, `EntitlementAccessTests` and the rest).
- The UI tests: `PaywallRestoreTests` (terms above the trial button on one screen with three plan rows; Lifetime bought from the
  lock card; a subscriber's Settings and paywall), `OnboardingFlowTests`, `FreeBuildTests`, the accessibility audits of the
  paywall and the trial page, and the screenshot tour's new stops (`paywall-expired`, `paywall-subscriber`,
  `settings-purchase-trial`).
- Xcode reading the new `Longroad.storekit` (subscription group format) and a manual StoreKit run: start the trial, let the
  configuration's clock renew or expire it, refund, turn off auto-renew, the billing grace period, restore, buy Lifetime while
  subscribed.
- Layout: the paywall's rows and terms at large text sizes and in Chinese.

## Open points

- Whether App Review wants the Terms of Use link in the description or a custom EULA in App Store Connect (the description line
  is drafted; Apple's standard EULA applies either way).
- The early-bird rule assumes App Store Connect keeps the lifetime at $59.99 and the yearly at $39.99 together during the first
  three months; a different launch price for either would need the multiple looked at again.
- A trial that renews keeps the widget drawn past its end until the app runs again; one cancelled while the app never runs
  again would also stay drawn until then. This is the trade-off chosen over locking every renewing subscriber's widget at each
  renewal.

## Re-synced with the work branch (5 December 2026)

The branch had fallen 303 commits behind the work branch since it forked at `de3c6d69`. On 5 December 2026 the work branch
(`claude/sleepy-meitner-fcf9up` at `0db3657b`) was merged into it with a merge commit (`f01e7599`; no rebase, nothing
force-pushed), so that the launch merge stays small. The branch is still merged nowhere (Roger's rule above); the record and
the Mac round's list are in `docs/progress.md`, "The paywall branch re-synced with the work branch (5 December 2026, …)".

- **The paywall is as it was.** The work branch had changed none of its files. It had changed what is around them: the first day
  (the last onboarding page follows the Apple Watch history), the UI text pass of 28 November (D-UI-22), the scene Home without
  its notes (D-UI-23), the drawn figure and widgets, two UI-test scenarios, the screenshot tour and the release harness.
- **Conflicts** in five files, each resolved by keeping both sides: the lowercase-start key lists (`tools/strings.py`,
  `UIStringCatalogTests`: the work branch's list plus `paywall.price.perMonth` and `paywall.price.perYear`), `UITestFixtures`
  (this branch's transactions for every scenario of both sides), `NotebookWeekTests` and the type-check harness's
  `SwiftUIMore5.swift` stub. One semantic conflict, found by the app type-check: three tests the work branch had added to
  `NotebookWeekTests` named the retired `.trialExpired(endedAt:)`; they now say `.expired(endedAt:wasTrial: true)`, as this
  branch's own tests do. The string catalog, merged again key by key with `tools/strings.py merge`, came out byte for byte as
  git's merge: no key changed on both sides. No version is renumbered: this branch bumps none.
- **Checks on Linux** (the merge result):
  - `tools/strings.py check` and `selftest`: clean. `tools/linux-check/run.sh`: `--filter VitalsCoreTests` 289 tests (the
    catalog, source, StoreKit configuration and third-party guards among them), `--filter WidgetCoreTests` 45, the default run
    3,389 in 493 suites: all passed. `tools/linux-check/python-tests.sh` passed (the widget bake's and the drawn Home packer's
    suites skipped: no numpy, Pillow or fontTools here).
  - `tools/linux-check/app-typecheck/run-all.sh`: App and Widget clean in Debug, Release, Internal and Beta (type-check and SIL),
    every package and Mac-only test target clean once the three tests were renamed, the UI tests' 6 known Linux-only errors only,
    no slow type-check.
  - The probe package (as under "Checks"): 70 of 70 passed, the branch's 68 entitlement, paywall, purchase-status, lock and
    trial-dates tests and two of the widget reading the app's cache; the mutation of 20 November (unverified transactions
    counted) still turns 2 of them red.
- **Open, for Roger** (progress has the recommendations): leaving the trial page without starting the trial (the last page then
  shows the history form, whose reading stays at 0 while the app is locked); a trial started in onboarding settling before
  "Get started" (`entitlementChanged`); the UI text audit's rows for these screens (`docs/reviews/2026-11-25-ui-text-audit.md`,
  section 2.15 and item 14, proposals); and "hillside" or "picture" (the lock card's new lines say "hillside").
- **Only the Mac** can show what "Checks" above lists under "Only the Mac can check", now on the merged line, and in addition the
  trial page followed by the first day's last page (`OnboardingFlowTests`, the `onboarding-finale-*` stops) and the work
  branch's UI suite with the paywall in it.
