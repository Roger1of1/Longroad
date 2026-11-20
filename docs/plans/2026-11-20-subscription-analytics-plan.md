# Plan: a yearly subscription with RevenueCat, web checkout, and PostHog analytics

20 November 2026. Status: **proposal, not adopted.** No SDK has been added and no app code has changed.

**Pricing decided the same day.** Roger fixed the pricing (CLAUDE.md, "Pricing baseline"):
- yearly $39.99 with a 14-day trial;
- monthly $7.99;
- lifetime $99.99, with a $59.99 early-bird price for three months.

Launch is StoreKit 2 only. RevenueCat and the web checkout below wait until the paid ads start.

The pricing code is built on branch `claude/pricing-storekit` and is merged into the work branch only when the app is ready
to launch (Roger, 20 November 2026: the current builds are test builds).

Roger asked how to add PostHog and RevenueCat to the app, so that we pay Apple less, and wanted an MVP that shows a user paying,
with screenshots ("给个思路怎么把posthog和revenue cat插入app来避免苹果税并做出一个mvp演示截图用户支付的操作").

What already stands:
- Roger approved both SDKs by name on 18 November 2026 (CLAUDE.md). Adding either still needs, in the same change:
  - the privacy policy updated;
  - the App Store privacy label changed;
  - the privacy manifests changed;
  - `ThirdPartyDependencyGuardTests` widened;
  - a legal review before anything ships (Washington's My Health My Data Act).
- The demo is in [`docs/specs/ui-mocks/paywall-v2/`](../specs/ui-mocks/paywall-v2/).

## 1. How much of Apple's cut can be avoided

Example: a yearly plan at $29.99 (a placeholder; Roger sets the price). Longroad is in the App Store Small Business Program.

| How the user pays | Who takes what | Longroad keeps |
| --- | --- | --- |
| In-app purchase through Apple | Apple 15% (Small Business Program; after a subscriber's first year it is 15% for everyone anyway) | about $25.49 |
| Our web checkout, opened from a button in the app (US App Store only) | Stripe 2.9% + $0.30; RevenueCat's usual plan fee (it adds no fee for Web Billing itself); **Apple 0% today** | about $28.5 |
| Our web checkout reached from an ad or the website, then the app installed | Stripe and RevenueCat as above; Apple nothing: the purchase never touched the app | about $28.5 |

So paying on the web keeps about 12 points more of each payment: about $3 per subscriber per year at this price. Four caveats:

1. **Apple's 0% on link-outs may not last.**
   - The Ninth Circuit (11 December 2025) upheld most of the injunction, but held that Apple may charge a commission on
     linked-out purchases, limited to its genuine costs, and sent the amount back to the district court.
   - In August 2026 Apple proposed rates, reported as up to 15%, with less for small developers.
   - In the latest reports found (August 2026), Apple was charging nothing and the court had not decided.
   - The design must let us turn the web button off, or change its price, without an app update.
2. **Outside the US, an in-app link to web checkout needs Apple's separate programmes and fees.** So the button shows only
   on the US storefront. A purchase that starts outside the app, from an ad or the website, is a different case. Apple's
   multiplatform rule (guideline 3.1.3(b)) lets the app honour it anywhere, as long as the same subscription can also be
   bought in the app.
3. **Leaving the app costs conversions.** Some apps sell more through Apple's sheet, which takes one Face ID, than through a
   web form; RevenueCat itself publishes both sides. Measure it: show both buttons and let the numbers decide (section 3).
4. **Apple can require parity.** The Ninth Circuit let Apple require its in-app purchase button and the external link to
   match in size, form and placement. The demo already gives them equal weight.

**The bigger lever is paid acquisition, not the in-app button.** Roger plans to buy ads and use AI go-to-market. People who
arrive from an ad can subscribe on longroadhealth.com before they install anything. That money never passes through Apple.
The website can also carry normal ad attribution, which iOS limits inside apps.

## 2. The three ways to pay, and what RevenueCat does in each

RevenueCat is a layer between the app, Apple and Stripe. It does not process payments itself. It keeps one record of each
customer's subscription, whichever way they paid, and the app asks it one question: "is Plus active, and until when?"

1. **Apple in-app purchase.**
   - An auto-renewable yearly subscription in App Store Connect, with a free trial (14 days today).
   - RevenueCat's SDK runs it on StoreKit 2.
2. **Web checkout from the app (US App Store only).**
   - The paywall's second button opens RevenueCat Web Billing's checkout in Safari. Stripe handles the card or Apple Pay
     on the web.
   - The link carries the app's anonymous RevenueCat ID, so the purchase lands on this install. When the user comes back,
     the app sees Plus active.
   - The app shows the button only when `Storefront.current?.countryCode == "USA"` and a remote switch says so (the switch
     covers caveat 1).
3. **Web first, from an ad.**
   - A landing page and checkout on longroadhealth.com, then "Download the app".
   - On first launch, a RevenueCat redemption link (one tap, from the confirmation email or the page) attaches the web
     purchase to the new install.
   - No accounts or passwords: Longroad keeps its no-sign-in design.

Restore and manage:
- Settings shows whether the user bought through Apple or on the web.
- "Manage" opens Apple's subscription settings or the web customer portal, to match.
- "Restore purchases" asks RevenueCat.

## 3. How it fits the code

The current purchase design (phase 5, `docs/plans/2026-09-24-phase5-purchase-rights.md`):
- a one-time unlock plus a 14-day free trial;
- the policy is pure logic in AppCore (`Sources/AppCore/Entitlement/`, `EntitlementPolicy`);
- StoreKit sits behind `PurchaseStoreProviding` (`App/Adapters/StoreKitPurchaseStore.swift`).

Nobody has bought the unlock (the app is not on the App Store yet), so it can be replaced rather than migrated.

| Piece | Change |
| --- | --- |
| AppCore `EntitlementPolicy` | From "unlock or trial" to "subscription active until a date". Add grace and billing-retry periods, and the trial as the subscription's introductory offer. Still pure and fully tested on Linux. Its input becomes grants (source: Apple or web; expiry; verified), not StoreKit transactions |
| `App/Adapters/` | A `RevenueCatPurchaseStore` behind the same `PurchaseStoreProviding` seam. It maps RevenueCat's customer info for the `plus` entitlement to grants, and also handles purchase, restore and opening the web checkout. Only the app target imports RevenueCat; package code and the widget never do |
| Source of truth | Today StoreKit alone (R-P5-B8). Web purchases are not StoreKit transactions, so the truth becomes RevenueCat's customer info. RevenueCat caches it on the device, so the app keeps working offline until the expiry date. This needs Roger's approval: it changes a recorded decision |
| Paywall (`App/Paywall/`) | One yearly plan, two equal buttons (the US web button only where allowed), restore, terms, privacy. Copy through the string catalog in both languages |
| Widget | Unchanged: it reads the access cache in the App Group (`EntitlementAccessCache`), as now |
| Build variants | Release: purchases on. Beta stays purchase-free. Internal gets purchases against the sandboxes (StoreKit sandbox, Stripe test mode), so Roger can try both ways on TestFlight without paying |
| Guards | `ThirdPartyDependencyGuardTests` allows exactly `RevenueCat` (and `PostHog`) in the commit that adds them. `privacyManifestsCollectNothing` becomes a test of the exact declared types. The release harness checks the sandbox keys are absent from Release |

**PostHog (product analytics), opt-in only:**
- **Consent.** A sheet in onboarding and a switch in Settings, both **off by default**. The SDK starts opted out and sends
  nothing until the person turns it on.
- **Events from a fixed list.** An `AnalyticsEvent` enum in AppCore, for example `paywallShown`, `trialStarted`,
  `webCheckoutOpened`, `subscribed`, `screenOpened(name)` with names from a closed list, and `onboardingStep(n)`.
  - There is no free-text event and no property that carries a health value, a state word ("tired") or a Health type.
  - A test fails if any event can carry one.
- **SDK settings.** Session replay off. Automatic screen capture and autocapture of on-screen text off. Anonymous ID; no
  person profiles. US cloud host.
- **Delete All Data** resets the analytics ID and stops sending. The widget sends nothing.
- **What it gives us.** The paywall funnel (shown → trial → paid, Apple vs web), feature flags for price and paywall tests,
  and the same tool's web analytics on longroadhealth.com for the ad funnel.

## 4. Privacy and legal

- **Privacy label.** No longer "Data Not Collected": Purchases (purchase history), Identifiers (an anonymous user ID), and
  Usage Data (product interaction, only with consent). None of it is health data and none is used for tracking.
- **Privacy policy** (`docs/privacy-policy.md` and the site). Name RevenueCat, Stripe and PostHog as processors, say what
  each receives, and that no health data leaves the phone.
- **Washington's My Health My Data Act.** In a health app, even usage data can count as consumer health data. That is why
  analytics are opt-in and the event list excludes anything about the body. A lawyer should confirm the consent wording
  before release.
- **Terms of service and a refund policy for web subscriptions** (Apple handles refunds for its own; web refunds go
  through Stripe).

## 5. Steps

| Step | Who | What |
| --- | --- | --- |
| 0 | Claude (done today) | This plan and the clickable demo with screenshots, no SDK |
| 1 | Roger, about an hour | Decisions in section 6. Then accounts: RevenueCat (free to start), the yearly subscription and its free trial in App Store Connect, Stripe (business details, bank account, tax settings) connected to RevenueCat Web Billing, PostHog (US) |
| 2 | Claude, about 2–3 days plus a Mac round | The code in section 3 on a work branch, Internal build only, sandboxes only; tests on Linux and the Mac |
| 3 | Roger on TestFlight | Subscribe through Apple and on the web with test cards, restore, cancel |
| 4 | Claude drafts, a lawyer checks | Privacy policy, label, manifests, consent wording, terms |
| 5 | Roger | Release, with the web button switched on remotely only when he wants it |
| 6 | Later, with the ads | Landing page and checkout on longroadhealth.com, the redemption link, web analytics |

## 6. Decisions for Roger

1. **Price and trial.** The yearly price, whether to add a monthly plan, and the trial length (14 days today).
2. **What is paid.** The whole app after the trial, as today, or a free core with Plus on top.
3. **The web price.** The same as Apple's (keep the ~12 points), or a small web discount (share part of it to move people to
   the web). Recommendation: the same price at first, then test.
4. **Region.** US first: the in-app web button is US-only by law; elsewhere in-app purchase only, plus web-first from ads.
5. **The business behind Stripe.** Which entity and bank account receive the money.
6. **Source of truth.** Approve RevenueCat's record replacing StoreKit-only (R-P5-B8), which web purchases need.

## Sources

- Ninth Circuit opinion, *Epic Games v. Apple*, No. 25-2935, 11 December 2025:
  https://law.justia.com/cases/federal/appellate-courts/ca9/25-2935/25-2935-2025-12-11.html
- Fenwick, "Ninth Circuit Largely Upholds Ruling in Epic v. Apple":
  https://www.fenwick.com/insights/publications/ninth-circuit-largely-upholds-ruling-in-epic-v-apple
- TechCrunch, 14 August 2026, Apple's proposed commission on purchases made outside the App Store:
  https://techcrunch.com/2026/08/14/apple-proposes-to-take-a-15-cut-of-purchases-made-outside-the-app-store/
- AppleInsider, 13 August 2026, Epic's response:
  https://appleinsider.com/articles/26/08/13/apples-latest-commission-rates-for-external-app-store-purchases-havent-satisfied-epic
- Apple's stay motion, August 2026 (Apple charges no commission on linked-out purchases at present):
  https://www.courthousenews.com/wp-content/uploads/2026/08/motion-stay-epic.pdf
- RevenueCat, app-to-web purchase guidelines: https://www.revenuecat.com/blog/engineering/app-to-web-purchase-guidelines
- RevenueCat, Web Billing FAQ: https://www.revenuecat.com/docs/web/faqs
- RevenueCat, the case against app-to-web: https://www.revenuecat.com/blog/growth/why-you-shouldnt-use-app-to-web/

Fees and rules change. Check Stripe's, RevenueCat's and PostHog's current prices, and Apple's current guideline 3.1, when
step 1 starts.
