# Plan: a yearly subscription with RevenueCat, web checkout, and PostHog analytics

20 November 2026 (the date is UTC: written on the evening of 19 November in Seattle; CLAUDE.md, "Dates and times"). Status:
**proposal, not adopted.** No SDK has been added and no app code has changed. Revised on 19 November 2026 (Seattle) after the
outside review of that day (items S-1 to S-6): the pricing baseline carried through, the link-out switch and the build variants
set out as decisions, the two promises the subscription retires, the Supreme Court's grant, the missing costs, and the buyer's
email and recovery.

**Pricing decided the same day.** Roger fixed the pricing (CLAUDE.md, "Pricing baseline"; change it only with his say):
- yearly $39.99 with a 14-day trial;
- monthly $7.99;
- lifetime $99.99, with a $59.99 early-bird price for three months.

Launch is StoreKit 2 only. RevenueCat and the web checkout below wait until the paid ads start. The research behind the
numbers and the eight decisions it sets out: [2026-11-20-subscription-pricing-decisions.md](../research/2026-11-20-subscription-pricing-decisions.md).

The pricing code goes on branch `claude/pricing-storekit` (not on GitHub yet when this was revised) and is merged into the work
branch only when the app is ready to launch (Roger, 20 November 2026: the current builds are test builds).

Roger asked how to add PostHog and RevenueCat to the app, so that we pay Apple less, and wanted an MVP that shows a user paying,
with screenshots ("给个思路怎么把posthog和revenue cat插入app来避免苹果税并做出一个mvp演示截图用户支付的操作").

What already stands:
- Roger approved both SDKs by name on 18 November 2026 (CLAUDE.md). Adding either still needs, in the same change:
  - the privacy policy updated;
  - the App Store privacy label changed;
  - the privacy manifests changed;
  - `ThirdPartyDependencyGuardTests` widened;
  - a legal review before anything ships (Washington's My Health My Data Act).
- The demo is in [`docs/specs/ui-mocks/paywall-v2/`](../specs/ui-mocks/paywall-v2/README.md): committed in `9b70043e`, just
  after this plan's first commit (`0fd5c496`, which the outside review read and which did not yet have it), and redrawn on the
  pricing baseline in `8124d7b2` and `e2553d66` (three plans, Apple only at launch, the paywall after the first picture).

## 1. How much of Apple's cut can be avoided

Example: the baseline's yearly plan, $39.99, a US card, the price before sales tax. Longroad is in the App Store Small Business
Program. The research's table has the other routes (a merchant of record, Apple's proposed link-out fee).

| How the user pays | Who takes what | Longroad keeps |
| --- | --- | --- |
| In-app purchase through Apple | Apple 15% (Small Business Program; after a subscriber's first year it is 15% for everyone anyway). Apple also collects and remits the sales tax | $33.99 |
| Our web checkout, opened from a button in the app (US App Store only) | Stripe 2.9% + $0.30, Stripe Tax 0.5%; RevenueCat 1% of monthly tracked revenue above $2,500 (none below; it adds no fee for Web Billing itself); **Apple 0% today** | about $38.33 (about $37.93 above RevenueCat's free tier) |
| Our web checkout reached from an ad or the website, then the app installed | Stripe and RevenueCat as above; Apple nothing: the purchase never touched the app | the same |

So paying on the web keeps about 11 points more of each payment: about $4 per subscriber per year at this price. What the web
also costs, and what an Apple sale does not:
- **Sales tax is Longroad's job on the web.** With RevenueCat Web Billing on Stripe, Longroad is the merchant of record: it
  registers with Washington's Department of Revenue, collects the tax at the buyer's rate (Seattle about 10.55% in 2026) and
  files the returns. Stripe Tax's 0.5% (above) calculates it; the filing is still ours. A merchant of record (Paddle, or
  Stripe Managed Payments through RevenueCat's Stripe Billing route) does it for 2-4 points more.
- **Disputes.** Stripe charges $15 for every dispute received (kept by Stripe even when we win) and another $15 to counter one
  (returned if we win). One uncontested chargeback costs more than a third of a year's revenue from that subscriber, on top
  of the refund, so an easy refund on request is cheaper than a fight.
- **Professional fees, once.** A Washington lawyer for the web terms, the refund policy, the checkout and renewal consent, the
  analytics consent and the privacy policy (My Health My Data Act), and an accountant for the state registration and filing;
  the research suggests a one-hour consult with each before the first web sale. No quote yet: Roger asks for one. These are
  fixed costs the web's ~$4 a subscriber has to pay back, so they belong to the step with the ads, not to launch.
- **The business.** The research recommends a Washington LLC (about $200 to form, about $70 a year, licences about $125) before
  the first web sale (decision 5 below).

Four caveats:

1. **Apple's 0% on link-outs may not last.**
   - The Ninth Circuit (11 December 2025) upheld most of the injunction, but held that Apple may charge a commission on
     linked-out purchases, limited to its genuine costs, and sent the amount back to the district court.
   - In August 2026 Apple proposed rates: 15% standard, 10% for renewals and partner programmes, 5% for Small Business
     Program members.
   - In the latest reports found (17 November 2026), Apple was charging nothing and the district court had not decided.
   - **The Supreme Court granted Apple's petition on 30 June 2026** (*Apple Inc. v. Epic Games, Inc.*, No. 25-1311), limited to
     the petition's Question 1. Most reports describe it as the standard for holding Apple in civil contempt, and say the Court
     did not take up the commission and the link rules themselves; the docket's question page, as excerpted, also mentions
     Apple's argument that the injunction reaches beyond Epic (an exception to *Trump v. CASA*, the universal-injunction
     ruling), and the outside review read the grant that way. Apple filed its merits brief on 14 September 2026; argument is
     reported for 11 January 2027, so a decision is likely by the end of June 2027. If Apple wins, the zero fee and the link
     rules could unwind for every developer, not only Epic. Only search summaries of the docket and the reports could be read
     from this environment: read the docket's question page itself before relying on the scope.
   - So nothing in the plan may depend on the 0% lasting, and Longroad must be able to stop showing the web button, or point
     it elsewhere, when a ruling changes the terms. How it does that is decision 7 below: an app update or a documented
     remote switch.
2. **Outside the US, an in-app link to web checkout needs Apple's separate programmes and fees.** So the button shows only
   on the US storefront. A purchase that starts outside the app, from an ad or the website, is a different case. Apple's
   multiplatform rule (guideline 3.1.3(b)) lets the app honour it anywhere, as long as the same subscription can also be
   bought in the app.
3. **Leaving the app costs conversions.** Some apps sell more through Apple's sheet, which takes one Face ID, than through a
   web form; RevenueCat itself publishes both sides. At equal prices the web must convert at least 89% as well as Apple's
   sheet to break even (the research). Measure it: show both buttons and let the numbers decide (section 3).
4. **Apple can require parity.** The Ninth Circuit let Apple require its in-app purchase button and the external link to
   match in size, form and placement. The web button's design must meet that when it comes.

**The bigger lever is paid acquisition, not the in-app button.** Roger plans to buy ads and use AI go-to-market. People who
arrive from an ad can subscribe on longroadhealth.com before they install anything. That money never passes through Apple.
The website can also carry normal ad attribution, which iOS limits inside apps.

## 2. The three ways to pay, and what RevenueCat does in each

RevenueCat is a layer between the app, Apple and Stripe. It does not process payments itself. It keeps one record of each
customer's subscription, whichever way they paid, and the app asks it one question: "is Plus active, and until when?"

1. **Apple in-app purchase** (the only way at launch).
   - Three products in App Store Connect, the baseline's: an auto-renewable yearly subscription with a 14-day free trial as its
     introductory offer, an auto-renewable monthly subscription without a trial, and a lifetime non-consumable (with the
     early-bird price for the first three months).
   - At launch StoreKit 2 runs them directly; RevenueCat's SDK takes over only with the web step (the source of truth,
     decision 6).
2. **Web checkout from the app (US App Store only; with the ads, not at launch).**
   - A second button on the paywall opens RevenueCat Web Billing's checkout in Safari. Stripe handles the card or Apple Pay
     on the web. The web sells the yearly plan only at first, at the same price.
   - The link carries the app's anonymous RevenueCat ID, so the purchase lands on this install (whether a web purchase link
     accepts an anonymous ID is unconfirmed, so plan on a redemption link as well). When the user comes back, the app sees
     Plus active.
   - The app shows the button only on the US storefront (`Storefront.current?.countryCode == "USA"`) and only in a build or
     state that decision 7 allows.
3. **Web first, from an ad.**
   - A landing page and checkout on longroadhealth.com, then "Download the app".
   - On first launch, a RevenueCat redemption link (one tap, from the confirmation email or the page) attaches the web
     purchase to the new install.
   - No accounts or passwords in the app: Longroad keeps its no-sign-in design.

Restore and manage:
- Settings shows whether the user bought through Apple or on the web.
- "Manage" opens Apple's subscription settings or the web customer portal, to match.
- "Restore purchases" asks StoreKit at launch, RevenueCat once the web is on.

**The web buyer's email, and getting a web purchase back on a new phone.** The web checkout cannot work without an email: Stripe
and RevenueCat send the receipt, the renewal notices the state laws require and the redemption link to it. So for a web buyer
the email is the account, even though the app has none:
- **What is collected.** The email, the card's country and the purchase, held by Stripe and RevenueCat as Longroad's
  processors; the app itself never asks for or stores the email. The privacy policy names this; whether the App Store label
  must list "Email Address" (the research says a buyer's email linked to the app's records can count) is for the legal review.
- **A new phone, or the app deleted and reinstalled.** Apple buyers restore through their Apple Account. A web buyer's
  purchase is tied to the anonymous RevenueCat ID, which lives in the app's own storage: it survives a backup restored to a
  new phone, not a fresh install. Proposed, for the code step:
  1. keep the anonymous ID in the iCloud Keychain as a synchronizable item, so a new phone signed in to the same Apple Account
     finds it (no account, no server; to be confirmed with RevenueCat's identity rules);
  2. Settings › subscription gets "I subscribed on the web": the person types the email, and RevenueCat sends a new
     redemption link to it (links work once and expire after 60 minutes; an expired one triggers a fresh email);
  3. when neither works, support re-sends the link by hand (the support address on the receipt).
- **Deleting.** Delete All Data cannot reach RevenueCat's record from the phone (that needs the secret API key, which an app
  without a server cannot hold), so deletion of a web buyer's record is a support request; the legal review checks that
  path.

## 3. How it fits the code

The current purchase design (phase 5, `docs/plans/2026-09-24-phase5-purchase-rights.md`):
- a one-time unlock plus a 14-day free trial;
- the policy is pure logic in AppCore (`Sources/AppCore/Entitlement/`, `EntitlementPolicy`);
- StoreKit sits behind `PurchaseStoreProviding` (`App/Adapters/StoreKitPurchaseStore.swift`).

Nobody has bought the unlock (the app is not on the App Store yet), so it can be replaced rather than migrated.

| Piece | Change |
| --- | --- |
| AppCore `EntitlementPolicy` | From "unlock or trial" to "subscription active until a date, or lifetime". Add grace and billing-retry periods, and the trial as the yearly plan's introductory offer. Still pure and fully tested on Linux. Its input becomes grants (source: Apple or web; expiry or none for lifetime; verified), not StoreKit transactions |
| `App/Adapters/` | At launch: the StoreKit 2 store behind `PurchaseStoreProviding`, for the three products. With the web: a `RevenueCatPurchaseStore` behind the same seam. It maps RevenueCat's customer info for the `plus` entitlement to grants, and also handles purchase, restore and opening the web checkout. Only the app target imports RevenueCat; package code and the widget never do |
| Source of truth | Today StoreKit alone (R-P5-B8). Web purchases are not StoreKit transactions, so the truth then becomes RevenueCat's customer info for web buyers (the research recommends a hybrid: StoreKit for Apple buyers, RevenueCat for web ones). RevenueCat caches it on the device, so the app keeps working offline until the expiry date. This needs Roger's approval: it changes a recorded decision (decision 6) |
| Paywall (`App/Paywall/`) | The demo's: the three plans with yearly selected, one main button that follows the plan, restore, terms, privacy, and the auto-renewal terms Apple requires next to the button (price, period, trial, renewal, how to cancel). The US web button only with the web step, at equal weight to Apple's. Copy through the string catalog in both languages |
| Widget | Unchanged: it reads the access cache in the App Group (`EntitlementAccessCache`), as now |
| Build variants | See decision 8: today the purchase-free flag also carries the prototypes, so "Internal with purchases" is not a one-line change |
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
  and the same tool's web analytics on longroadhealth.com for the ad funnel. A PostHog feature flag that shows or hides an
  app feature is a remote switch too: decision 7 applies to it.

## 4. Privacy and legal

- **Two promises the subscription retires** (decision 9). Both are written in shipped text today:
  1. **"No automatic charge."** The onboarding trial page says "Nothing to enter now, and no automatic charge." (Chinese:
     "现在什么都不用填，到期也不会自动扣费。", and "开始试用不需要付款信息，到期也不会自动扣费。"; `Shared/Localizable.xcstrings`),
     the App Store description says "Free to download, with a 14-day free trial. No payment information needed to start, and
     no automatic charge." ([app-store-submission.md](../release/app-store-submission.md), the description), and its
     in-app purchase table calls the unlock "One-time purchase … Not a subscription". The yearly plan's trial renews
     automatically, so all of these go at launch, with the StoreKit code: the strings, the store text, the products table, the
     onboarding's trial page and the screenshots that show it.
  2. **"No analytics services."** The privacy policy's short version says "The app sends nothing to us, the developer: not
     your health data, not how you use the app, nothing at all. There are no ads, no analytics services and no tracking"
     (`docs/privacy-policy.md`, word for word the in-app `PrivacyPolicyContent`), and the App Store label is "Data Not
     Collected". StoreKit 2 alone keeps both true (Apple is the seller; nothing reaches us). RevenueCat (purchase records and an
     anonymous ID leave the phone) and PostHog (usage events, with consent) each end them: the sentence, the label and the
     manifests change in the commit that adds the SDK, after the legal review.
- **Privacy label.** With the SDKs: Purchases (purchase history), Identifiers (an anonymous user ID), and Usage Data (product
  interaction, only with consent); possibly Contact Info for a web buyer's email (section 2). None of it is health data and
  none is used for tracking.
- **Privacy policy** (`docs/privacy-policy.md` and the site). Name RevenueCat, Stripe and PostHog as processors, say what
  each receives (the web buyer's email among it), and that no health data leaves the phone.
- **Washington's My Health My Data Act.** In a health app, even usage data can count as consumer health data. That is why
  analytics are opt-in and the event list excludes anything about the body. A lawyer should confirm the consent wording
  before release.
- **Terms of service and a refund policy for web subscriptions** (Apple handles refunds for its own; web refunds go
  through Stripe), and the state auto-renewal laws (California's yearly reminder for annual plans, one-step online
  cancellation in Colorado and New York; the research has the list).

## 5. Steps

| Step | Who | What |
| --- | --- | --- |
| 0 | Claude (done) | This plan, the research and the clickable demo with screenshots, no SDK |
| 1 | Roger, about an hour | Decisions in section 6. Then accounts: the three products and the yearly plan's free trial in App Store Connect. With the web step: RevenueCat (free to start), Stripe (business details, bank account, tax settings) connected to RevenueCat Web Billing, PostHog (US) |
| 2 | Claude, about 2–3 days plus a Mac round | The StoreKit 2 code of section 3 on `claude/pricing-storekit`, tested in the StoreKit sandbox (decision 8); tests on Linux and the Mac. Not merged until Roger says the app is ready to launch |
| 3 | Roger on TestFlight | Subscribe, restore and cancel in the sandbox (TestFlight purchases are not charged) |
| 4 | Claude drafts, a lawyer checks | The retired promises' new wording (decision 9), store text, terms, the auto-renewal disclosure |
| 5 | Roger | Launch on StoreKit 2 |
| 6 | Later, with the ads | RevenueCat, the web checkout, the landing page and checkout on longroadhealth.com, the redemption link, the web button per decision 7, PostHog with consent, the privacy policy, label and manifests, the LLC |

## 6. Decisions for Roger

1. **Price and trial.** Decided on 20 November 2026: the pricing baseline (CLAUDE.md).
2. **What is paid.** The whole app after the trial, as today, or a free core with Plus on top. (The research recommends the
   whole app, the paywall after the first painted reading; the demo shows that.)
3. **The web price.** The same as Apple's (keep the ~11 points), or a small web discount (share part of it to move people to
   the web). Recommendation: the same price (the research: a discount deeper than about 11% loses money).
4. **Region.** US first: the in-app web button is US-only by law; elsewhere in-app purchase only, plus web-first from ads.
5. **The business behind Stripe.** Which entity and bank account receive the money (the research recommends a Washington LLC
   before the first web sale; Roger decided on 3 November 2026 to publish 1.0 under his own name).
6. **Source of truth.** Approve RevenueCat's record replacing StoreKit-only (R-P5-B8) for web buyers, which web purchases need.
7. **How the web button is turned off: an app update, or a remote switch that App Review is told about.** The two plans
   disagree today. This plan wanted a remote switch (caveat 1). The public-release plan
   ([2026-10-22-public-release-apple-watch-only.md](2026-10-22-public-release-apple-watch-only.md), section 3, and its
   section 9 for the purchase-free Beta) chose "a compile-time build variant, not a runtime or remote switch", because
   guideline 2.5.19 reads "Don't include any hidden, dormant, or undocumented features in your app", and a server flag that
   hides a feature from the reviewer is exactly that.
   - **(a) Compile-time, as the release plan does.** The button is in the build or not (a flag such as `LONGROAD_WEB_CHECKOUT`
     in the configuration that ships it). Turning it off means an app update and a review (typically a day or two). The web
     price lives on the web and changes without an update either way. Nothing hidden: what the reviewer sees is what ships.
   - **(b) A remote switch, documented.** The button is in the binary; a value fetched at launch (or a PostHog flag) shows or
     hides it. It is on while the build is in review, and the App Review notes say what it controls and why (a court ruling
     may change the commission on linked-out purchases). Documented and visible to the reviewer, it is arguably not a
     "hidden, dormant, or undocumented" feature, but that reading is App Review's, and the release plan's open question on
     the dormant WHOOP code (section 3) shows the team has not had it confirmed.
   - **Recommendation: (a) now.** Launch has no web button at all (Apple only), so no switch is needed before the ads. Decide
     again when the web step starts, with the Supreme Court's decision near: if the switch is still wanted then, ask about it
     at an App Review appointment first, as the release plan does for WHOOP, and write the review note.
8. **Build variants for testing the subscription.** Today `LONGROAD_FREE` compiles the purchase out of Internal and Beta, and
   the same flag also carries the drawn-figure widget prototype (its motion test too until 17 December 2026; since then that
   is the Internal build's alone, under `LONGROAD_MOTION_TEST`), the app's copy of their fonts, and the
   scene Home's switch (`project.yml`, `App/BuildVariant.swift`, `App/Home/Scene/HomeStyle.swift`,
   `Widget/LongroadWidgetBundle.swift`; `BuildVariantGuardTests` holds every use). So "Internal gets purchases" would also
   take the prototypes out of Internal, or put purchases into Beta.
   - **(a) No variant change.** Test the subscription on a TestFlight upload of the Release scheme (`Longroad`), Internal Only:
     TestFlight purchases run in Apple's sandbox and are not charged. Release has no WHOOP and no prototypes, which a purchase
     test does not need. Stripe's test mode, later, runs from a Debug build.
   - **(b) Split the flag.** `LONGROAD_FREE` keeps only "no purchase"; a second flag (for example `LONGROAD_PREVIEW`) carries
     the prototypes and the scene Home's switch. Internal becomes WHOOP + PREVIEW with purchases (sandbox), Beta FREE +
     PREVIEW. The guard tests and the release harness follow. If the prototype work splits the flag anyway (the outside
     review's W-2 asks to keep the prototype's code and copy out of Release), this costs little.
   - **(c) A fourth configuration**, "Internal Paid" (Release + WHOOP + PREVIEW), beside today's three.
   - **Recommendation: (a)** for StoreKit at launch; (b) only if the web step needs a build with both purchases and the
     prototypes.
   - **28 December 2026 (D-UI-34):** what (b) wanted is done, without a second flag: `LONGROAD_FREE` says only that a build has no
     purchase, and every build has the scene Home and the drawn widget. So (a) tests the purchase in the very build people get, and a
     test build with purchases is the flag taken off its line.
9. **Retire the two promises** (section 4): "no automatic charge" goes with the yearly trial at launch; "no analytics
   services" and "Data Not Collected" stay true until RevenueCat or PostHog is added, and change then. Approve the new wording
   when Claude drafts it (step 4).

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
- Supreme Court docket, *Apple Inc. v. Epic Games, Inc.*, No. 25-1311 (petition granted 30 June 2026, limited to Question 1;
  read from search summaries only, the site could not be opened from this environment):
  https://www.supremecourt.gov/docket/docketfiles/html/public/25-1311.html and its question page
  https://www.supremecourt.gov/docket/docketfiles/html/qp/25-01311qp.pdf
- SCOTUSblog, the case page: https://www.scotusblog.com/cases/apple-inc-v-epic-games-inc-2/
- The Next Web, "Supreme Court will hear Apple's appeal over the App Store contempt finding in Epic case":
  https://thenextweb.com/news/supreme-court-apple-epic-contempt-app-store-commission
- Stripe pricing (disputes $15 received, $15 countered; Stripe Tax 0.5% per transaction where registered):
  https://stripe.com/pricing and https://support.stripe.com/questions/june-2025-pricing-updates-for-disputes
- RevenueCat, Redemption Links (one tap, expire after 60 minutes, a fresh link by email):
  https://www.revenuecat.com/docs/web/redemption-links
- RevenueCat, app-to-web purchase guidelines: https://www.revenuecat.com/blog/engineering/app-to-web-purchase-guidelines
- RevenueCat, Web Billing FAQ: https://www.revenuecat.com/docs/web/faqs
- RevenueCat, the case against app-to-web: https://www.revenuecat.com/blog/growth/why-you-shouldnt-use-app-to-web/
- The research's own sources for taxes, the LLC, the auto-renewal laws and the merchant-of-record options:
  [2026-11-20-subscription-pricing-decisions.md](../research/2026-11-20-subscription-pricing-decisions.md).

Fees and rules change. Check Stripe's, RevenueCat's and PostHog's current prices, Apple's current guidelines 2.5.19 and 3.1,
and the Supreme Court's docket when step 1 starts.
