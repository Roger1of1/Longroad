# App Store Review, Visibility and Release Timing

Research note · 22 October 2026

Scope: how long App Review takes, how strict it is for an app like Longroad, what App Store Connect asks for at submission, and who sees a newly released app. It feeds the release flow in [Public release scope: Apple Watch only](../plans/2026-10-22-public-release-apple-watch-only.md) (Roger, 22 October 2026). That plan hides WHOOP from the public build through a compile-time variant. This note assumes that public build throughout. It changes no production behaviour and no release decision.

Inputs: three research angles (review time, strictness, visibility) and a fact check of every claim against saved Apple pages. Where the angles and the fact check disagreed, the fact check won.

How to read this note:
- **Quotes** in double quotes were matched word for word against Apple's page on 22 October 2026.
- **Unverified** means the page could not be opened from our environment (only a search excerpt was seen), or Apple says nothing on the point. Section 7 lists them all.
- **"Our estimate"** and **"our judgement"** are ours. Apple publishes no per-guideline rejection rates and no per-app-type review times.
- The App Review Guidelines show "Last Updated: October 16, 2026". Most Apple Help pages carry no date; they are listed as "undated, fetched 22 Oct 2026".
- Only developer.apple.com was reachable. apple.com, fda.gov, developer.whoop.com and press sites were blocked.

## 1. Summary

| Roger's assumption | Short answer |
|---|---|
| "Review takes a long time." | **Usually not, but Longroad is not a usual case.** Apple's target is "at least 50% of submissions in less than 24 hours and 90% in less than 48 hours." Apple also names three reasons a review takes longer. Two of them apply: limited review history, and complex or novel issues ("enabled entitlements, or other sensitive features"), with HealthKit as the entitlement. The two in-app purchases also go in the same submission, and the app can only publish when every item is accepted. Forum posts from August to October 2026 report first submissions waiting about 4 to 12 days, and one submission of unstated type 21 days (anecdotal). Our estimate: 1–2 weeks for a clean first pass; about 2–4 weeks with one round of questions or rejection; about 3–6 weeks with two. |
| "Without advertising nobody will notice." | **Few will notice, but not nobody.** Apple says a released app can take up to 24 hours to reach the storefronts. It publishes no delay for search (section 5.1). Ranking for generic words like "sleep" will be low, because ranking uses downloads and ratings. The few people who find it write the first ratings, and written reviews never reset. The store page also shows your legal name as seller if you enrolled as an individual, and, if you declare as a trader and distribute in the EU, your trader address, phone and email. |
| "Submit early, then hold the approved build." | **Holding is private and allowed, but it buys less than it seems.** An approved version waits in Pending Developer Release and is not public. But approval belongs to one build. The art build is reviewed again from scratch. A build with placeholder art risks a guideline 2.1 rejection, because Apple says placeholder content "cannot be approved". |

**What we recommend** (section 6):
1. TestFlight internal now, for Roger's daily use.
2. A small TestFlight external group when the public build is green on the Mac. Its first build goes through Beta App Review. That is the early compliance signal.
3. An App Review appointment for the open questions.
4. An optional held App Store submission, only if the build is final apart from art and the art is more than about a month away.
5. The art build is reviewed from scratch either way. Submit it with "Manually release this version". That keeps the manual release in Roger's "submit, then release manually" preference; his early App Store submission survives only as the optional step 4.

## 2. Review time

### 2.1 What Apple says

| Point | Apple's wording | Source |
|---|---|---|
| Target | "typically reviewing at least 50% of submissions in less than 24 hours and 90% in less than 48 hours." | App Review overview (undated). The old `/app-store/review/` address redirects there. |
| Older wording | "On average, 90% of submissions are reviewed in less than 24 hours" (old Apple wording, quoted by a developer in forum 841789). It is no longer on Apple's page. | Same page; forum 841789 (Aug 2026) |
| Some take longer | "Most submissions are reviewed within 48 hours. Some need additional time…" | Review status page (undated) |
| Not first come, first served | "Submissions may not be reviewed in the order you submit them." | Overview of submitting for review (undated) |
| Incomplete submissions | "If your submission is incomplete, review times may be delayed or your submission may not pass." | App Review overview |
| Repeated rejections | "if your app is repeatedly rejected for the same guideline violation… review of your app will take longer" | Guidelines, "After You Submit" |
| Calls | "Calls are typically completed within three to five business days." | Contact App Review (undated) |
| Expedited review | "Only submissions that have already been sent to App Review can be expedited." It is for "fixing a critical bug or timing your release to coincide with an event", and granted "as allowed by availability and demand." | Request expedited review (undated) |
| Going live | "it can take up to 24-hours for your app to appear on all selected storefronts." After a manual release it "may take up to 24 hours". | Guidelines; release option page (undated) |

### 2.2 Slow-down reasons that apply to Longroad

Apple lists three reasons a review needs more time ("Limited review history", "Required documentation", "Complex or novel issues: Regulated content, new platform capabilities, enabled entitlements…"). For the public build:

- **Limited review history: applies.** This is Roger's first app.
- **Complex or novel issues (enabled entitlements, sensitive features): applies.** `App/Longroad.entitlements` enables HealthKit, HealthKit background delivery and time-sensitive notifications.
- **Required documentation: mostly gone.** It applied to WHOOP's API permission. The public build has no WHOOP. It returns if a later release brings WHOOP back.

So two of Apple's three reasons apply to the public build.

**Other Longroad factors, not on Apple's list**

- **In-app purchases in the same submission.** The first in-app purchase of each type "must be submitted with a new app version". Both of ours are non-consumable, so both ride with the first version. "The app can only publish when all items in the submission are accepted."
- **The reviewer cannot see real data.** A reviewer may not have an Apple Watch with sleep history. The review notes and a demo video carry the weight (section 3, guideline 2.1).

### 2.3 Rejection and resubmission rules

- "Resubmitting starts a new review, after which App Review can no longer reply to your previous message."
- Don't resubmit until every issue is resolved. Apple says resubmitting with unresolved issues "delays review and results in the same outcome".
- If Apple only asks for information, or the problem is metadata, reply instead of resubmitting. A Metadata Rejected status needs no new build: "edit the metadata to resolve the issue, and reply to the message from App Review."
- Appeals: reply with a clarification first. "Only submit one appeal per rejected or removed app." "Resubmitting will initiate a new review and the appeal will be closed." Apple does not publish how long the App Review Board takes.
- Removing a version from review, including one in Pending Developer Release, sets it to Developer Rejected. "If you resubmit the review process will start over." When a submission is cancelled, "any items marked as Accepted must be resubmitted."
- Screenshots cannot change while waiting: "you can't upload or edit screenshots or app previews." They are already locked at Ready for Review. Final screenshots must be ready before submitting.

### 2.4 Current backlog reports (anecdotal)

These are forum posts. People with fast reviews rarely post, so they overstate delays. They are still the only recent signal.

- **Forum tag page, snapshot 22 Oct 2026:** 13 or 14 of the 21 newest threads complain about waiting. Examples: "First submission stuck in 'Waiting for Review' since October 13", "21 days in review and no contact from support", "Expedited review granted twice, but app still 'Waiting for Review' since October 10", "Two first submissions on a new account stuck… for 7 and 12 days". No Apple staff replies were visible.
- **Thread 843410 (Aug 2026):** a version 1.0 waited almost 4 days without review.
- **Thread 841789 (Aug 2026):** a first app waited more than a week; a 3-hour phone hold got no result.
- **Thread 815989 (Feb–Aug 2026):** Apple App Review replied in February: "We believe we have resolved this issue." Developers later reported 30 days (March), over 2 months across two submissions (March), 3–4 days (June to August), and same-day review and release (June).
- **Unverified (excerpt only):** an Apple spokesperson figure of 90% within 48 hours, more than 200,000 submissions a week and a 1.5-day average (quoted by 9to5Mac, seen via a 2 Mar 2026 mjtsai.com post). Appfigures reports iOS new-app releases up 80% year on year in Q1 2026 (TechCrunch, 18 Apr 2026). Runway customer data showed about 7 hours waiting plus about 2 hours review on 26 Sep 2026; those are mostly updates to existing apps.

### 2.5 Realistic timeline (our estimate)

The middle column is Apple's own figure where one exists. The right column is our planning estimate, not Apple's number.

| Step | Apple's figure | Our planning estimate (Oct 2026) |
|---|---|---|
| TestFlight internal build | No review needed (implied, not stated; section 5.5) | Usable once the upload finishes processing |
| TestFlight external, first build (Beta App Review) | None published | 1–7 days |
| App Store review, first submission, approved first time | 50% < 24 h, 90% < 48 h, across all submissions | Longroad: 1–2 weeks, mostly queue |
| Each rejection round | "Resubmitting starts a new review" | Add 1–2 weeks. A question answered by a reply, with no resubmission, may add less |
| Longroad public 1.0, planning case (one or two rounds of questions or rejection) | None | **One round: about 2–4 weeks. Two rounds: about 3–6 weeks** |
| Phone call with App Review | 3–5 business days | Same |
| D-U-N-S number, if an organisation account is needed (section 4.5) | Up to 5 business days from D&B, then up to 2 for Apple | Plan for up to 7 business days (Apple's two "up to" figures added). Longer if D&B is slow; Apple says to email D&B if it takes "longer than two weeks" |
| App Launch featuring nomination | "minimum lead time of 3 weeks" | Same |
| Manual release to visible on the store | Up to 24 hours | Same |

## 3. Strictness, guideline by guideline

Risk levels are our judgement for the **public, Apple-Watch-only build**:
- **High:** almost certain rejection or a blocked submission unless fixed.
- **Medium:** a realistic chance of rejection or a question round.
- **Low:** rare.

Context: Apple says that last year it "prevented over 150K apps with safety issues from reaching customers and terminated over 193K developer accounts" (Apple News, 16 Oct 2026). A 2025 rejection rate of about 23% (2,093,244 of 9,100,620 submissions) comes from the transparency report, which we could not open: **unverified**.

### 3.1 Summary table

| Guideline | Risk now (our judgement) | Main fix |
|---|---|---|
| 1.4.1 Medical accuracy | Low; medium to high if disease or accuracy claims appear | Keep wellness wording; no accuracy figures or disease prediction in metadata or UI |
| 2.1(a) Completeness: placeholder art | High with placeholder art in an App Store build | App Store only with final art; betas go to TestFlight |
| 2.1 Reviewer cannot see core features | Medium without a video; low with one | Camera-filmed demo video plus full review notes |
| 2.1(b) In-app purchases | Medium if the agreement is not active; low otherwise | Paid Apps agreement active; both IAPs in the first submission |
| 2.2 Betas | Guidance, not a risk | Use TestFlight for pre-release builds |
| 2.3.x Metadata | Low to medium | No price in store screenshots; no WHOOP in public metadata; honest age rating |
| 2.5.1 HealthKit purpose | Low | Keep "Apple Health" visible in UI and description |
| 2.5.19 Hidden features | Low to medium until the appointment answers the open question | Compile-time variant; document example scenes; ask about unreachable WHOOP code |
| 3.1.1 Free trial | Low | Rename the trial IAP to "14-day Trial" |
| 4.2 / 4.3 Minimum function, spam | Medium with placeholder art and no data; low with final art and video | Final art; demo video |
| 5.1.1(i) Privacy policy | High if missing | Host the policy and fill both URLs |
| 5.1.1(ii) Purpose strings | Low | Rewrite the HealthKit purpose string as one brief, complete sentence in active voice about purpose (Apple's help page), in English and Chinese |
| 5.1.1(ix) Legal entity | Low to medium; depends on account type | Confirm account type; ask at the appointment |
| 5.1.2 / 5.1.3 Health data use and storage | Low | Already met (no SDKs, no server, no iCloud storage of health data) |
| 5.2 Third-party IP (WHOOP) | Low in the public build | Attach WHOOP's written permission when WHOOP returns |
| 5.6.1 / 5.6.4 Ratings and quality | After launch | System rating prompt only; watch refunds and reviews |

### 3.2 Details

**1.4.1 Medical and health measurement**
- Apple: "may be reviewed with greater scrutiny"; "if the level of accuracy or methodology cannot be validated, we will reject your app"; apps should "remind users to check with a doctor".
- Regulatory documents are asked of apps that make diagnostic or treatment claims: "Medical apps that make diagnostic or treatment claims: Regulatory clearance…". This is not a blanket 1.4.1 requirement.
- Longroad already shows a disclaimer ("For general wellness only. Not a medical device…") on the onboarding finale and the methods page. It reads blood pressure; it does not measure it.
- Watch the wording. The store description line "often comes before feeling run down" is predictive; the methods page should say what data and method it rests on. Keep body age as "estimate plus range".
- One forum case (thread 826615, May 2026): a diabetes-risk questionnaire app was asked for regulatory approval despite a disclaimer. The wording is the poster's paraphrase and no guideline is cited. It is a weak signal that risk-style outputs draw document requests.

**2.1 Completeness**
- 2.1(a): submissions "should be final versions… placeholder text, empty websites, and other temporary content should be scrubbed before submission". It covers pre-orders too.
- App Review overview: "Items that are still in progress and contain placeholder content… cannot be approved." Also: "over 40% of unresolved issues are related to guideline 2.1".
- Whether a coherent code-drawn scene counts as "temporary content" is the reviewer's call: **unverified**. The hillside is the core of the app, so we treat placeholder art as high risk.
- Review information should include "Devices and OS versions tested", "External services and platforms" and "Regional differences". "Incomplete submissions will be rejected."
- Hardware-dependent apps need "a video (not a screen recording)" of the app on a physical device with the hardware. Film the iPhone and Apple Watch with a camera.
- 2.1(b): "If any configured in-app purchase items cannot be found or reviewed in your app, explain the reason in your review notes." IAPs are reviewed in the sandbox, and "Paid In-App Purchases won't function in review until this agreement is active."

**2.2 Betas**
- "Demos, betas, and trial versions… use TestFlight instead". TestFlight builds "should comply with the App Review Guidelines".
- The Introduction adds: "…just want to show to family and friends, the App Store isn't the best way".

**2.3 Accurate metadata**
- 2.3.1(a) forbids "promoting content or services that it does not actually offer". The current store description and promotional text mention WHOOP. The public build must drop them, as the plan's section 4 already says. Medium if WHOOP stays in metadata while the app hides it.
- 2.3.7: metadata "should not include prices… not specific to the metadata type". Do not use the $8.99 paywall as a store screenshot. Use it only as the IAP review screenshot. Low to medium.
- 2.3.6: answer the age rating questions honestly (section 4.2). 2.3.9: use fictional account data in screenshots; the screenshot tour's synthetic data fits.

**2.5.1 HealthKit**
- "HealthKit should be used for health and fitness purposes and integrate with the Health app".
- HealthKit docs: usage must be clear "in both your marketing text and your user interface", and a privacy policy is required.
- A September 2025 rejection read: "does not clearly identify the HealthKit and CareKit functionality in the app's user interface." Longroad says "Read from Apple Health" in onboarding. The HIG says "Don't use the term HealthKit."
- Apple's HealthKit setup page: "App Review may reject apps that enable the Clinical Health Records capability if the app doesn't actually use the health record data." A forum case shows it happening (thread 822361, April 2026). Longroad's entitlements do not include it. Low.

**2.5.19 Hidden, dormant or undocumented features (new, 16 Oct 2026)**
- "Don't include any hidden, dormant, or undocumented features". Apple's news item says this was "formerly covered in Guideline 2.3.1". The release plan's section 3 now cites 2.5.19.
- The guideline goes on: "your app's functionality should be clear to end users and App Review. Attempting to hide undocumented features in your app binary, such as through code obfuscation or other methods, is grounds for removal of your app from the App Store and termination of your developer account."
- Apple frames it as bait-and-switch: "misrepresenting what they do during the App Review process and then changing after approval".
- The compile-time variant fits: no remote switch, nothing unlocks after approval. Keep running `tools/check-release-harness.sh` before archiving. Document the example scenes in the review notes. Guideline 2.3.1(a) backs this: "All new features, functionality, and product changes must be described with specificity in the Notes for Review section of App Store Connect (generic descriptions will be rejected)".
- **Open question (unverified):** the public binary still contains the WHOOP package code, unreachable. An Apple DTS forum reply says review scans the binary for linked frameworks and symbols (source thread not recorded; unverified). Whether a reviewer would call unreachable code "dormant" is unknown. Our judgement: compiling WHOOP out of the UI, with no obfuscation, is not "hiding" in the sense of the sentence above. Risk: low to medium until the appointment answers it.

**3.1.1 Free trial**
- Apple: "Non-Consumable IAP item at Price Tier 0 that follows the naming convention: 'XX-day Trial.'"
- The paywall already states duration, what stops and the later price. The trial IAP's display name "14-Day Free Trial" does not match the convention. Recommended: rename it to "14-day Trial" (Roger confirms; plan section 7, item 9). How strictly reviewers apply the naming is **unverified**; the rename costs nothing.
- An Apple DTS reply in April/May 2026 (thread 823270) confirms the $0 non-consumable trial is still the current approach.

**4.2 / 4.3 Minimum function and spam**
- Readiness apps are a crowded field. Longroad's difference is the hillside and the methods page. With placeholder art and no visible data, a reviewer sees the least of that. On 8 June 2026 Apple clarified 4.3(a) and 4.3(b) and added examples. Medium before final art; low after.

**5.1.1 Privacy: collection and storage**
- (i) A privacy policy link is required in App Store Connect and in the app. Missing or broken: high.
- (ii) "Ensure your purpose strings clearly and completely describe your use of the data." Apple's purpose-string help: "Write one brief, complete sentence in active voice…" and "Don't fill the request with marketing copy or a full feature list." The HIG says the same: "Aim for a brief, complete sentence". At the fact check, `NSHealthShareUsageDescription` was 133 words and still left out resting heart rate, VO2 max, walking speed, stand time and menstrual flow. Rewrite it as one brief, complete sentence in active voice about purpose (Apple's help page). Apple also says "you must provide localized purpose strings", so rewrite the English and Chinese versions together. Low.
- (ix) Apps that "provide services in highly regulated fields (such as… healthcare…) or that require sensitive user information should be submitted by a legal entity… and not by an individual developer". See section 4.5.

**5.1.2 and 5.1.3 Health data**
- 5.1.2(vi): HealthKit data "may not be used for marketing, advertising or use-based data mining". 5.1.3(ii): apps "may not store personal health information in iCloud".
- Longroad has no SDKs and no server, and keeps its database out of iCloud backup. Low.

**5.2 Third-party IP**
- The public build does not name WHOOP. Low.
- When WHOOP returns, attach the written permission before submitting. Apple asks for "Trademark or rights documentation…" and says to "attach everything… before you submit." The release doc now says to attach it at submission.

**5.6 After launch**
- 5.6.1: "we will disallow custom review prompts". 5.6.4 names "excessive refund requests" and negative reviews as quality signals.

**HealthKit device availability (code finding, low review risk)**
- Apple: Xcode adds `healthkit` to required device capabilities, and apps should call `isHealthDataAvailable()` first.
- Longroad has no `UIRequiredDeviceCapabilities` in `App/Info.plist` or `project.yml`, and calls `isHealthDataAvailable()` nowhere.
- So the iPhone app would appear on Apple-silicon Macs, which happens "provided no edits are made to the app availability". It would also appear on Vision Pro: iPhone apps "will be available to users on Apple Vision Pro unless you edit their availability in App Store Connect". The HIG says HealthKit is "Not supported in macOS, tvOS, or visionOS."
- Fix: turn off Mac and Vision Pro availability in App Store Connect. That is the sure route. Adding the `healthkit` capability is an extra guard: Apple says it "prevents users from purchasing or installing the app on devices that don't support HealthKit", but does not say whether it keeps the iPhone app off the Mac App Store or Vision Pro (**unverified**). Also add the availability check.

## 4. New App Store Connect gates

The release doc (`docs/release/app-store-submission.md`, section 1) now lists these gates. The release plan lists Roger's open calls on them (section 7, items 5–8).

### 4.1 Regulated medical device status

- Required since 26 March 2026 for new apps in the EEA, UK and US whose primary or secondary category is Health & Fitness or Medical. Answering "Frequent" to medical or treatment information in the age rating also triggers it.
- Apple: "this status is required for new apps…"; "If your app is not a regulated medical device, you can select No."
- Longroad's primary category is Health & Fitness, so the declaration is required. Answer **No**, consistent with its general-wellness position.
- Where: App Information → App Store Regulations & Permits.
- Background (**unverified**, fda.gov blocked): FDA revised its General Wellness guidance on 6 Jan 2026 and issued draft guidance on cuffless blood pressure on 23 Jan 2026. FDA sent WHOOP a warning letter dated 14 Jul 2025.

### 4.2 Age rating: likely 9+

- New required questions since 24 July 2025. Social-media questions became required in September 2026; Longroad answers No.
- Apple's mapping: "Health or Wellness Topics" ("Content that provides self-care or lifestyle recommendations… exercise recommendations") gives **9+**. Infrequent medical or treatment information gives 13+. Frequent gives 16+ and also triggers the medical device declaration.
- Longroad suggests easier days, walk breaks and earlier bedtimes. Answered honestly, "Health or Wellness Topics" is Yes. **Our judgement: 9+.** "Medical or Treatment Information" can stay None if the blood-pressure hint only says "consider measuring" and "talk to your doctor". Roger decides.
- The release doc's older draft said "all None/No → 4+". It now records 9+ for Roger to confirm (plan section 7, item 5).

### 4.3 EU Digital Services Act trader status

- Asked when a new app is first submitted. Apple: "Even if you don't distribute apps in the EU, you'll still need to declare a trader status."
- One factor is revenue, for example in-app purchases. Traders give "an address, phone number, and email address", which Apple publishes on the product page only when the app is distributed in the EU.
- A non-trader's EU customers are told that consumer-protection rights do not apply to them.
- Option: leave the EU out at launch. Apple: "If you don't distribute apps on the App Store in the EU (for example … on the App Store only outside the EU), you're not acting as a trader on the App Store. Apple can't determine whether you're a trader." So without the EU you declare that you are not a trader, and nothing is published. With the EU, whether Roger counts as a trader is a legal question that Apple leaves to him.

### 4.4 Seller name

- Individual members: "Your name will be displayed as the seller name". Organisations show the organisation's name.
- This works against "nobody will notice": the store page shows Roger's legal name if he enrolled as an individual.

### 4.5 Organisation account question under 5.1.1(ix)

- 5.1.1(ix) names healthcare among fields that "should be submitted by a legal entity… and not by an individual developer". It has a second trigger: apps "that require sensitive user information". Health data plausibly counts (our reading). Apple's App Review overview repeats this in a "Submitted by incorrect entity" section and names healthcare.
- Longroad is a read-only wellness app, not a healthcare service. Many individual developers ship HealthKit apps. Our judgement: low to medium risk. How strictly reviewers apply this to individuals is **unverified**.
- Whether Roger's account is individual or organisation is **unknown**. The entitlements file comments suggest a personal team upgraded to paid.
- If App Review asks for an organisation: D-U-N-S takes up to 5 business days from D&B, then up to 2 for Apple, before enrolment. Ask at the appointment first.

### 4.6 Other gates and dates

- **Paid Apps agreement, tax and banking** must be active before review, or the IAPs will not work for the reviewer.
- **China mainland:** some apps need an ICP Filing Number; without one the app is unavailable there. Whether Longroad needs one is **unverified**. Leave China mainland out until answered.
- **April 2027:** uploads must be "built with the iOS 27 & iPadOS 27 SDK or later". From the same month, Apple says every submission must include iPhone Duo screenshots (news of 5 Oct 2026). iPhone Duo goes on sale on 23 Oct 2026; apps built with the iOS 26 SDK run on it but "won't adapt to all layouts". If the art build slips past April 2027, plan for both. Whether a held build made with an older SDK can still be released after the cutoff is **unverified**.

## 5. Visibility

### 5.1 How fast a released app can be found

- Up to 24 hours to appear on all selected storefronts (section 2.1).
- Apple publishes no search-indexing delay. Vendor estimates range from hours to two weeks (**unverified**, excerpt only).
- Indexing can fail. In one forum case (thread 815203, Dec 2025 to Feb 2026) an app was invisible even for its own name for 6 weeks while its direct link worked. The developer later blamed a pricing change. Apple support's relayed reply: "we don't guarantee app placement." **Unverified** as a pattern.

### 5.2 Where a new app ranks

- Search uses "title, subtitle, keywords, and primary category" plus user behaviour (downloads, ratings and reviews). The optional secondary category is indexed too. The description is not in that list.
- So a new app with no downloads ranks low for "sleep" or "hrv". It ranks for its exact name and for rare words in name and subtitle. That last point is our inference.
- Keywords must not repeat words in the name, subtitle or category, and Apple counts plurals as duplicates. The draft keywords repeated "readiness" (in the app name) and "heart rate" (twice). The release doc dropped them on 22 Oct 2026, which left 26 characters free.

### 5.3 Who watches for new apps (all unverified, excerpt only)

- Third-party index trackers (for example ASO.dev "Index Changes") log apps that appear for a keyword for the first time.
- Feed and automation services (AppAgg, IFTTT) alert on new apps for a keyword or developer.
- Apple's public iTunes Search API lets anyone query the store.
- Since about 3 Nov 2025 the App Store can be browsed and searched on the web, without installing.

### 5.4 Do early ratings and reviews stay?

- **Written reviews stay.** The summary rating can be reset when a new version is released, but "you won't be able to restore the previous rating", the reset applies everywhere at once, and it "won't apply to written customer reviews".
- Apple advises "using this feature sparingly".
- The summary rating is "specific to each territory". A rating counts in the storefront "where the customer initially purchased the app". Whether written reviews are also per storefront is **unverified**.
- Product pages show an LLM-written review summary. Apple's page gives two minimum iOS versions (18.1 in one sentence, 18.4 in another).
- Rating prompts: "up to three times in a 365-day period", system prompt only (5.6.1).

### 5.5 Low-visibility options

| Option | Public? | Review | Key facts | Fit for Longroad |
|---|---|---|---|---|
| **TestFlight internal** | No | None for internal-only use. This is implied, not stated: Apple says "If you invite external testers, your beta build may require review." | Up to 100 App Store Connect users. "Internal testers can download and test all builds for 90 days." Builds uploaded as Internal Only: "you can't submit them for external testing or to customers." | **Yes, now.** Upload Roger's internal (WHOOP) variant as Internal Only. Apple then enforces that it never reaches external testers or the store. |
| **TestFlight external** (email or public link) | Not in search; a public link can spread ("anyone can share this link") | Full Beta App Review for the first build: "A review is required only for the first build. Subsequent builds may not require a full review." | Up to 10,000 testers; up to six builds per 24 hours for review; builds expire after 90 days. Each tester can use up to 30 devices, and you can share up to 100 builds. TestFlight IAPs run in the sandbox and testers are not charged; you can also sign in with a Sandbox Apple Account in TestFlight to test other purchase scenarios. | **Yes.** A small invited group, public link off. An Apple DTS engineer recommends it as a pre-check before App Review (thread 822361, Apr 2026). Apple publishes no Beta App Review time. Guideline 2.2: "Significant updates to your beta build should be submitted to TestFlight App Review before being distributed to your testers." That covers the art build when it reaches this group. |
| **App Store submission, manual release, hold** | No, until released | Full App Review | Options: "Manually release this version" or "Automatically release this version". After "Release This Version" is clicked, the release can still be cancelled while it goes live ("Cancel This Release"). Apple sends a reminder after 30 days in Pending Developer Release; no maximum is documented. Swapping builds means removing the version, and review starts over. | **Optional** (section 6, step 4). |
| **Unlisted distribution** | Direct link only | Full App Review plus a request | "Requests will be declined… if your app is in a beta or prerelease state." After approval the only allowed change is public to unlisted, and "Future versions of your app will remain unlisted." | **No.** It is one-way and not meant for a consumer app that will go public. |
| **Selected countries or regions** | Yes, in chosen storefronts | — | 175 countries or regions. Removing one keeps updates for existing users ("continue to receive app updates"); changes "may require up to 24 hours". Ratings are per territory. | **Yes, at release.** Start with the US and maybe a few English-speaking storefronts. Leave out China mainland (ICP) and decide the EU (section 4.3). |
| **Pre-order** | **Yes**: publishes a limited product page; "Pre-orders are also discoverable in search results" | Full App Review; 2.1(a) and 2.3.11 apply | Release 2–180 days later. "In-App Purchases aren't eligible for pre-order". | **No** as a way to hide. Possibly a launch tool later. |
| **App Review appointment** | No | None | Tuesdays and Thursdays, 30 minutes, over Webex. "doesn't replace, expedite, or guarantee the outcome"; "cannot preapprove apps or specific features"; "every submission is evaluated… at the time of review". | **Yes, and cheap.** |
| **Phased release** | Yes | — | For updates only, and only for automatic updates; anyone can still download manually. 7 days at 1, 2, 5, 10, 20, 50 and 100%; pauses up to 30 days in total. | Not for 1.0. Use for later updates. |

### 5.6 Verdict

- Few people will notice, but they are motivated: index watchers, people searching niche words like "readiness", and people browsing Health & Fitness.
- With low volume, their first few ratings are the visible rating, and written reviews stay.
- An early public release gains almost nothing except review experience. TestFlight external and the appointment give that without exposure.

## 6. Recommended strategy for the Apple-Watch-only public build

### 6.1 Steps

1. **Now: TestFlight internal.** Roger uses the internal variant daily. Upload it as TestFlight Internal Only, so Apple blocks it from external testing and the store. Each build lasts 90 days.
2. **When the public build is green on the Mac: one small TestFlight external group.** A few trusted people, invited by email, public link off. The first build goes through Beta App Review. That is the earliest compliance signal on the real public binary. Our judgement: placeholder art should be acceptable in a TestFlight beta, because 2.2 sends betas to TestFlight. But 2.2 also says TestFlight builds "should comply with the App Review Guidelines", so Beta App Review could still flag it (**unverified**). Say in the test notes that the art is a placeholder. When the art build later reaches this group, 2.2 applies again: "Significant updates to your beta build should be submitted to TestFlight App Review before being distributed to your testers." Passing Beta App Review does not promise App Store approval (**unverified**; Apple says only that every submission is judged "at the time of review").
3. **Book an App Review appointment.** Questions are in section 6.3.
4. **Optional: a held App Store submission.** Do this only if both are true:
   - the build is final apart from art (final icon per D-UI-11 or a finished interim one, nothing labelled placeholder, IAPs working);
   - the art is more than about a month away.

   Submit with "Manually release this version" and hold it in Pending Developer Release. It gives a real App Store review of the substantive issues (1.4.1 wording, the $0 trial, HealthKit) and a first pass on the two IAPs. Accept that it may be rejected under 2.1. One rejection carries no documented penalty; repeated rejections under the same guideline slow later reviews. If the held version is withdrawn instead of released, Apple's pages say "any other items in the submission" go with it, and Accepted items "must be resubmitted". So plan on the two IAPs being reviewed again with the art build. Whether IAPs already marked Approved keep that status, and whether an unreleased approval counts as review history, are both **unverified**. If the art is weeks away, skip this step.
5. **When the art is in: submit the art build with manual release.** It is reviewed from scratch either way. Before submitting, take the final screenshots (they lock at Ready for Review). Optionally file an "App Launch" featuring nomination at least 3 weeks ahead. Apple's general featuring advice asks for "a minimum of two weeks notice" and recommends nominating "up to three months in advance". Release to the chosen country list.
6. **After launch.**
   - Ask for ratings only through the system prompt, at most three times a year, after a good moment.
   - Answer reviews publicly.
   - Keep the summary-rating reset for one real recovery release.
   - Use phased release for updates.
   - Offer codes now cover non-consumables (Apple News, 29 Oct 2025). They could give beta testers a free unlock. One-time-use and custom codes need the app "Ready for Distribution" and the IAP "Approved".

### 6.2 Prepare in App Store Connect now (no review needed)

- [ ] Confirm whether the developer account is individual or organisation (sections 4.4, 4.5).
- [ ] Sign the Paid Apps agreement; complete tax and banking.
- [ ] Create the app record. Whether this reserves the name is **unverified**.
- [ ] Create both non-consumable IAPs. Rename the trial to "14-day Trial" once Roger confirms (plan section 7, item 9). Add the review screenshot (the paywall).
- [ ] Host the privacy policy; fill the Privacy Policy URL and Support URL.
- [ ] Fill the privacy label ("Data Not Collected", as in the submission doc).
- [ ] Answer the age rating questionnaire (expect 9+).
- [ ] Declare regulated medical device status: No.
- [ ] Declare EU DSA trader status, after deciding whether the EU is in the first country list.
- [ ] Set availability: country list without China mainland; turn off Mac and Vision Pro (the sure route). The `healthkit` device capability is an extra guard only (section 3.2).
- [ ] Answer export compliance (submission doc section 7).
- [ ] Draft App Review Information for the public build: devices and OS versions tested; external services (none); regional differences; Apple-Watch-only wording; the example scenes; a camera-filmed demo video.
- [ ] Clean public metadata of WHOOP; remove the price from store screenshots.

### 6.3 Questions for the App Review appointment

1. Is the $0 non-consumable "14-day Trial" plus one-time unlock set up as Apple expects?
2. Are the body-age, readiness and "often comes before feeling run down" wordings acceptable under 1.4.1 for a general-wellness app, without regulatory documents?
3. How should a reviewer without Apple Watch sleep history evaluate the app: is the camera video plus example scenes enough?
4. Does unreachable WHOOP code in the public binary raise a 2.5.19 concern?
5. Is an individual account acceptable under 5.1.1(ix) for a read-only HealthKit wellness app?
6. Will Beta App Review accept a TestFlight build whose art is a labelled placeholder, given that 2.2 says TestFlight builds "should comply with the App Review Guidelines"?

### 6.4 Follow-ups in other documents and code

This note changes no other file. Status on 23 October 2026, after a second fact check:

**Already applied**
- **Release plan, section 1:** keeps Roger's three release steps word for word. The steps above sit beside them as a proposed refinement; adopting it is Roger's call (plan section 7, item 11). Its placeholder-art line ("so placeholder art fits there") now reads as our judgement, with the second half of 2.2 quoted (23 Oct).
- **Release plan, section 3:** cites 2.5.19 instead of 2.3.1, and adds the Internal Only upload as Apple's guard against shipping the internal variant.
- **Release plan, sections 7 and 8:** Roger's new calls (items 5–11) and a short summary of this note. Corrected on 23 Oct: section 8 no longer says all of Apple's slow-down reasons fit ("required documentation" applies only if documents are attached); "Cancel This Release" applies only after "Release This Version" is clicked (section 5.5); the forum range; the full 2.3.7 and 5.1.1(ix) quotes; Apple's definition of medical or treatment information; "required hardware" marked as our reading.
- **Release doc:** age rating (9+), medical device status, seller name, DSA, country list, Mac and Vision Pro availability, trial IAP name (pending Roger's confirmation), keywords, store screenshots without prices, review information items, camera video, WHOOP permission attached at submission (for a later WHOOP release), the April 2027 SDK deadline. Corrected on 23 Oct: the 2.3.1(a) consequence, the 2.3.7 clause, the second 5.1.1(ix) trigger, the 5.2.1 / 5.2.2 citation, "required hardware" marked as our reading, Mac and Vision Pro availability as the sure route, and the full list of files with the old trial name.

**Still open**
- **`App/Info.plist` and `App/InfoPlist.xcstrings` (en and zh-Hans):** a HealthKit purpose string of one brief, complete sentence (5.1.1(ii)). Apple requires localized purpose strings, so both languages change together. Also the availability decision: turning off Mac and Vision Pro is the sure route; the device capability is an extra guard.
- **Code:** call `isHealthDataAvailable()` before asking for HealthKit access (section 3.2).
- **Trial name in code, once Roger confirms the rename:** `App/StoreKit/Longroad.storekit`, `App/Debug/UITest/ScriptedPurchaseStore.swift`, the test fixtures in `Tests/AppCoreTests` and `Tests/AppPresentationTests`, and the comment in `Sources/AppCore/Entitlement/EntitlementProduct.swift` still say "14-Day Free Trial". Rename them together with App Store Connect.
- **Store description and methods page:** the "often comes before feeling run down" line (1.4.1, section 3.2).

## 7. Unverified items

**Apple publishes nothing on:**
- how long Beta App Review usually takes, or whether passing it predicts App Store approval;
- the longest a build can stay in Pending Developer Release;
- whether an approved build made with an older SDK can be released after the April 2027 cutoff;
- whether the `healthkit` required-capability entry alone keeps an iPhone app off the Mac App Store and Vision Pro;
- how long the App Review Board takes on an appeal;
- the search-indexing delay for a new app.

**Unknown for Longroad:**
- whether Roger's account is individual or organisation;
- whether a coherent code-drawn placeholder scene counts as "temporary content" under 2.1(a);
- whether Beta App Review accepts placeholder art in a TestFlight build (2.2 says TestFlight builds "should comply with the App Review Guidelines"; the early-signal step in section 6.1 assumes it does);
- whether unreachable WHOOP code in the public binary counts as "dormant" under 2.5.19;
- how strictly reviewers apply the 3.1.1 trial naming, and 5.1.1(ix) to individual developers with read-only HealthKit apps;
- whether IAPs already marked Approved keep that status after a held version is withdrawn (Apple's pages say Accepted items in a cancelled submission "must be resubmitted");
- whether an approved but unreleased version counts as review history;
- whether creating the app record reserves the name;
- whether written reviews are per storefront;
- whether Longroad needs a China ICP filing number;
- whether App Review tests on iPhone Duo;
- whether the old ITMS-90683 upload error (missing `NSHealthUpdateUsageDescription`) still hits read-only apps in 2026. The only thread is from December 2021.

**Excerpt only (source blocked):**
- Apple spokesperson figures: 90% within 48 hours, more than 200,000 submissions a week, 1.5-day average. The earliest excerpt quoting them is dated 2 Mar 2026; a 6 Apr 2026 date given elsewhere looks wrong.
- 2025 transparency report (9,100,620 reviewed, 2,093,244 rejected, 387,087 approved after rejection) and Apple Newsroom of 20 May 2026. The split "1.2M new apps / about 800K updates" is MacTrast's, not Apple's.
- Appfigures +80% (TechCrunch); Runway timings.
- Web App Store since 3 Nov 2025; third-party trackers; iTunes Search API.
- FDA guidance of January 2026 and the WHOOP warning letter of July 2025.
- WHOOP API trademark clause (developer.whoop.com blocked). WHOOP's general Terms of Use were seen only through a ConductAtlas summary.
- Vendor estimates of search-indexing delay.
- An Apple DTS forum reply that review scans the binary for linked frameworks and symbols (source thread not recorded).

## 8. Sources

Fetched 22 October 2026 unless stated. Apple Help and program pages are undated ("© 2026" only).

**Apple guidelines and news (dated)**
- App Review Guidelines, Last Updated 16 Oct 2026: https://developer.apple.com/app-store/review/guidelines/
- 2.5.19 hidden features, 16 Oct 2026: https://developer.apple.com/news/?id=92th7e5i
- Bait-and-switch and enforcement figures, 16 Oct 2026: https://developer.apple.com/news/?id=vvzx6cul
- iPhone Duo screenshots from April 2027, 5 Oct 2026: https://developer.apple.com/news/?id=kkphp5qo
- iOS 27 SDK required from April 2027, 9 Sep 2026: https://developer.apple.com/news/?id=k1mtkt1k
- Age rating social-media questions, 9 Jul 2026: https://developer.apple.com/news/?id=tlur8uvi
- 4.3 clarification, 8 Jun 2026: https://developer.apple.com/news/?id=a233fmpw
- Regulated medical device status, 26 Mar 2026: https://developer.apple.com/news/?id=nyqbfz1y
- Guideline update (4.1(c), 5.1.2(i)), 13 Nov 2025: https://developer.apple.com/news/?id=ey6d8onl
- Offer codes for all IAP types, 29 Oct 2025: https://developer.apple.com/news/?id=gf6mgrs6
- New age rating questions, 24 Jul 2025: https://developer.apple.com/news/?id=ks775ehf

**Apple pages (undated, fetched 22 Oct 2026)**
- App Review overview: https://developer.apple.com/distribute/app-review/
- Review status: https://developer.apple.com/help/app-review/after-submitting-for-review/review-status/
- Contact App Review: https://developer.apple.com/help/app-review/after-submitting-for-review/contact-app-review/
- Expedited review: https://developer.apple.com/help/app-review/after-submitting-for-review/request-expedited-review/
- Appeal: https://developer.apple.com/help/app-review/after-submitting-for-review/appeal-to-the-app-review-board/
- Complete review information: https://developer.apple.com/help/app-review/before-submitting-for-review/complete-review/
- Configure IAPs for review: https://developer.apple.com/help/app-review/before-submitting-for-review/configure-in-app-purchases/
- App Review appointment: https://developer.apple.com/help/app-review/before-submitting-for-review/app-review-appointment/
- Purpose strings: https://developer.apple.com/help/app-review/guideline-reference/5-1-1-purpose-strings/
- Overview of submitting: https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/overview-of-submitting-for-review/
- Submit an IAP: https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase/
- Remove a submission: https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/remove-a-submission-from-review/
- App and submission statuses: https://developer.apple.com/help/app-store-connect/reference/app-information/app-and-submission-statuses/
- App information (ICP): https://developer.apple.com/help/app-store-connect/reference/app-information/app-information/
- Age ratings: https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/
- Medical device status: https://developer.apple.com/help/app-store-connect/manage-app-information/declare-regulated-medical-device-status/
- EU DSA trader: https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/
- Release options: https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/select-an-app-store-version-release-option/
- Availability: https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-for-your-app-on-the-app-store/
- Mac availability: https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-of-iphone-and-ipad-apps-on-macs-with-apple-silicon/
- Vision Pro availability: https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-of-iphone-and-ipad-apps-on-apple-vision-pro/
- Distribution methods: https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/set-distribution-methods/
- Pre-order (help): https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/publish-for-pre-order/
- Phased release: https://developer.apple.com/help/app-store-connect/update-your-app/release-a-version-update-in-phases/
- TestFlight overview: https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/
- Internal testers: https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/
- External testers: https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers/
- TestFlight IAPs: https://developer.apple.com/help/app-store-connect/test-a-beta-version/testing-subscriptions-and-in-app-purchases-in-testflight/
- Reset overview rating: https://developer.apple.com/help/app-store-connect/monitor-ratings-and-reviews/reset-an-app-overview-rating/
- Ratings and reviews overview: https://developer.apple.com/help/app-store-connect/monitor-ratings-and-reviews/ratings-and-reviews-overview/
- Featuring nominations: https://developer.apple.com/help/app-store-connect/manage-featuring-nominations/nominate-your-app-for-featuring/
- Offer codes: https://developer.apple.com/help/app-store-connect/manage-in-app-purchases/create-offer-codes-for-in-app-purchases/
- D-U-N-S: https://developer.apple.com/help/account/membership/D-U-N-S/
- Enrolment (seller name): https://developer.apple.com/programs/enroll/
- TestFlight: https://developer.apple.com/testflight/
- Unlisted distribution: https://developer.apple.com/support/unlisted-app-distribution/
- Search: https://developer.apple.com/app-store/search/
- Ratings and reviews: https://developer.apple.com/app-store/ratings-and-reviews/
- Pre-orders: https://developer.apple.com/app-store/pre-orders/
- Getting featured: https://developer.apple.com/app-store/getting-featured/
- iPhone Duo: https://developer.apple.com/iphone-duo/prepare/
- HealthKit setup: https://developer.apple.com/documentation/healthkit/setting-up-healthkit
- HealthKit privacy: https://developer.apple.com/documentation/healthkit/protecting-user-privacy
- HIG HealthKit and HIG privacy (Human Interface Guidelines)
- WWDC23 session 10142, Explore testing in-app purchases (Internal Only builds; TestFlight IAPs): https://developer.apple.com/videos/play/wwdc2023/10142/

**Apple Developer Forums (anecdotal; thread dates as shown)**
- Tag page snapshot, 22 Oct 2026: https://developer.apple.com/forums/tags/app-review
- https://developer.apple.com/forums/thread/843410 (Aug 2026)
- https://developer.apple.com/forums/thread/841789 (Aug 2026)
- https://developer.apple.com/forums/thread/835231 (Jun 2026; reported a 6+ day TestFlight wait, then approved)
- https://developer.apple.com/forums/thread/826615 (May 2026)
- https://developer.apple.com/forums/thread/823270 (Apr–May 2026)
- https://developer.apple.com/forums/thread/822361 (Apr 2026)
- https://developer.apple.com/forums/thread/821980 (Apr 2026; unlisted back to public, no answer)
- https://developer.apple.com/forums/thread/815989 (Feb–Aug 2026)
- https://developer.apple.com/forums/thread/815203 (Feb 2026)
- https://developer.apple.com/forums/thread/802626 (Sep 2025)
- Outdated, cited for history only: 131256 (Apr 2020, reply Jun 2022), 762284 (Aug 2024), 742202 (Nov 2023), 695864 (Dec 2021)

**Excerpt only (not opened; unverified)**
- mjtsai.com post of 2 Mar 2026 quoting 9to5Mac (Apple review figures)
- TechCrunch, 18 Apr 2026 (Appfigures +80%)
- Runway review-time data (runway.team)
- Apple App Store Transparency Report 2025: https://www.apple.com/legal/app-store/transparency/2025/
- Apple Newsroom, 20 May 2026 (fraud and rejection figures)
- MacTrast (the "1.2M new apps / about 800K updates" split)
- Web App Store: https://mjtsai.com/blog/2025/11/03/web-version-of-the-app-store, AppleInsider and MobileSyrup (3 Nov 2025)
- ASO.dev Index Changes: https://aso.dev/aso/index-changes/ (undated)
- semnexus.com articles on iOS indexing lag (vendor indexing-delay estimates; undated)
- AppAgg (RSS feeds of new releases): https://extensionauditor.com/scan/appagg-search-jefkdgfckofnhpdfohndankaeggekffi
- IFTTT new-app applet: https://ifttt.com/applets/hYynJZwX-add-new-app-version-release-to-ios-reading-list
- iTunes Search API documentation: https://performance-partners.apple.com/resources/documentation/itunes-store-web-service-search-api/
- ConductAtlas summary of the WHOOP Terms of Use (updated 5 May 2026; marks "may not be used without permission")
- FDA General Wellness guidance (6 Jan 2026), cuffless blood pressure draft (23 Jan 2026), WHOOP warning letter (14 Jul 2025)

**Repository files checked**
- `App/Longroad.entitlements`, `App/Info.plist`, `App/InfoPlist.xcstrings`, `project.yml`
- `Sources/HealthKitSource/HealthReadItem+HealthKit.swift`
- `Sources/AppCore/Constants/AppCoreConstants+Whoop.swift`
- `docs/release/app-store-submission.md`
- `docs/plans/2026-10-22-public-release-apple-watch-only.md`
