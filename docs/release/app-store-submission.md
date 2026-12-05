# App Store 提交材料（草稿，2026-10-09）

> 给 owner 填 App Store Connect 用。英文是商店页正文（美区，en-US），中文是说明。
> 凡是写着 **owner** 的是人工项（要你的账号、你的判断或你的手）；其余照抄即可，改了文案只改这里。
> 依据：规格（第 2、3、10、11 节）、阶段 5 计划第 5 节（内购商品）、阶段 6 计划附录 C（Apple Watch 单持，Q4 作废）、`App/Info.plist`、`App/PrivacyInfo.xcprivacy`、
> `docs/privacy-policy.md`（与 app 内隐私政策页同一份正文）。
>
> **Update, 22 October 2026.** The first public release is Apple-Watch-only, with WHOOP hidden from the public build ([plan](../plans/2026-10-22-public-release-apple-watch-only.md)). Lines marked **Apple-Watch-only** say what changes for that release; the WHOOP text stays here for the internal build and a later WHOOP release.
>
> **Update, 23 October 2026.** The public build is implemented (branch `claude/public-build`): Release is the public App Store build, the new Internal configuration is Roger's WHOOP build (section 8, item 14). First App Store version **1.0.0** (`VERSION`); trial display name **14-day Trial**; review notes without a demo video (Roger's decisions, plan §7). The public store text and review notes below are the ones to paste. App Store facts were checked against Apple's pages on 22 October 2026 ([research note](../research/2026-10-22-app-store-review-and-release.md)); corrected and new lines are in English.
>
> **Update, 27 October 2026.** Roger: the test version has no paid part. A third variant, **Beta** (scheme `Longroad Beta`, Release + `LONGROAD_FREE`), is the public experience without the trial, the unlock, prices or StoreKit, for TestFlight; Internal is purchase-free too. The App Store build (scheme `Longroad`, Release) keeps the purchase exactly as before, since App Review tests it (section 8, item 14; [plan](../plans/2026-10-22-public-release-apple-watch-only.md) §9).
>
> **Update, 31 October 2026.** Pre-submission self-check (section 9): the app's privacy manifest declares the system boot time API the store compaction uses; the in-app purchase descriptions fit Apple's 45-character limit; the public description names no price and follows today's app; the review notes are rewritten (section 5); a support page for the Support URL (`docs/privacy-site/support.html`, section 3); `tools/check-release-harness.sh` checks Release, Internal and Beta (section 8, item 9).
>
> **Update, 2 November 2026.** Body age no longer uses blood pressure (Roger; AgeEngine 3.7.0): the app no longer requests the
> systolic blood pressure and hypertension notification types; the HealthKit purpose string (section 9.2) and the privacy policy
> (dated November 2, 2026) drop them, so Roger copies the updated `docs/privacy-site/index.html` into `Roger1of1/longroad-privacy`
> again; device check 52 is no longer a must-pass item (section 8, item 8; section 9.5).
>
> **Update, 20 November 2026: three tiers on StoreKit 2** (Roger's pricing baseline, CLAUDE.md; the implementation:
> [docs/plans/2026-11-20-pricing-storekit-implementation.md](../plans/2026-11-20-pricing-storekit-implementation.md)). The $0
> "14-day Trial" and the $12.99 one-time unlock are replaced by a yearly subscription ($39.99, with a 14-day free trial that renews
> automatically), a monthly subscription ($7.99) and a lifetime purchase ($99.99; $59.99 early-bird for the first three months).
> Section 2 is rewritten (what to create in App Store Connect), and so are the description's PRICING bullets (section 3) and the
> review notes' purchase paragraph (section 5). Earlier sections and checks that name the trial product or $12.99 are history.

## 1. 基本信息

| 项 | 值 | 备注 |
|---|---|---|
| App 名称（30 字以内） | Longroad: Daily Readiness | 已过商标与重名筛查（R-P6-33） |
| 副标题（30 字以内） | Your day, drawn as a hillside | 29 个字符 |
| Bundle ID | `com.longroad.app` | widget `com.longroad.app.widget` |
| SKU | `longroad-ios` | 自定，只给你自己看 |
| 主类别 / 次类别 | Health & Fitness / Productivity | 次类别可选 |
| Age rating questionnaire | "Health or Wellness Topics": Yes → **9+**. "Medical or Treatment Information": None. Social media: No. Everything else: None / No | Longroad suggests easier days, walk breaks and earlier bedtimes, which matches Apple's "Content that provides self-care or lifestyle recommendations." Infrequent medical information would give 13+, Frequent 16+. Guideline 2.3.6: answer "honestly". **owner** confirms (plan §7, item 5) |
| Regulated medical device status | No | Required since 26 March 2026 for new apps whose primary or secondary category is Health & Fitness or Medical, to be distributed in the EEA, UK or US. App Information → App Store Regulations & Permits. Apple: "If your app is not a regulated medical device, you can select No." **owner** |
| Seller name | Individual account: Roger's legal name. Organisation: its name | Apple: "Your name will be displayed as the seller name of your apps on the App Store." Guideline 5.1.1(ix) asks apps in healthcare, or that "require sensitive user information", to come from a legal entity. **owner** decides (plan §7, item 6) |
| EU DSA trader status | Declare when App Store Connect asks (the next new-app submission, if the account has not declared it yet) | Needed "Even if you don't distribute apps in the EU". In-app purchase revenue is a trader factor. A trader distributing in the EU has an address, phone number and email address shown on the product page. **owner** decides (plan §7, item 7) |
| Countries or regions | An explicit list, not all 175 | Ratings are per storefront. China mainland: some apps need an ICP Filing Number; leave it out until that is answered. **owner** decides (plan §7, item 8) |
| Mac and Apple Vision Pro | Not available | HealthKit is "Not supported in macOS, tvOS, or visionOS" (HIG), yet iPhone apps appear on Apple-silicon Macs "provided no edits are made to the app availability", and on Vision Pro "unless you edit their availability". Either turn both off in Pricing and Availability, or add `healthkit` to `UIRequiredDeviceCapabilities` (neither `App/Info.plist` nor `project.yml` has it today). Apple says that entry "prevents users from purchasing or installing the app on devices that don't support HealthKit"; whether it alone keeps the app off Mac and Vision Pro is not stated, so turning availability off is the sure route. **owner** |
| 内容版权 | 自有；美术由画师交付、署名在「关于」（D-UI-3） | **owner**：画师的版权转让或授权书要先签 |
| 语言 | English（主）、简体中文 | 与 app 内一致 |
| 价格 | 免费下载 + App 内购买 | 见第 2 节 |

## 2. App 内购买（three tiers since 20 November 2026; the product IDs must match the code letter for letter）

Roger's pricing baseline (20 November 2026, CLAUDE.md). The app never writes a price: every price on screen is StoreKit's
`displayPrice`, and the per-month equivalent, the monthly anchor and the early-bird label are worked out from App Store prices
(`docs/plans/2026-11-20-pricing-storekit-implementation.md`). Nobody bought the earlier two products (the app was not on the App
Store), so they are replaced, not migrated.

| Product ID | Type | Price (US) | Reference name | Display name (en-US) | Description (en-US, ≤ 45 characters) | Review notes (for App Review only) |
|---|---|---|---|---|---|---|
| `com.longroad.app.yearly` | Auto-Renewable Subscription, group "Longroad", **level 1**, duration 1 year | $39.99 | Yearly | Longroad Yearly | Every feature. 14 days free, then yearly. (41) | The main plan, selected by default on the paywall. Introductory offer: Free, 2 weeks, for new subscribers. Apple's sheet shows the trial and what it renews into; the paywall and onboarding's "Try Longroad free" page say "14 days free, then $39.99 a year. It renews automatically; cancel at least 24 hours before the trial ends" before the button. |
| `com.longroad.app.monthly` | Auto-Renewable Subscription, group "Longroad", **level 2**, duration 1 month | $7.99 | Monthly | Longroad Monthly | Every feature, billed monthly. (30) | No introductory offer. On the paywall under the yearly plan, with "The yearly plan costs about 5 months of this." |
| `com.longroad.app.unlock` | Non-Consumable | $99.99 regular; **$59.99** for the first three months after launch | Lifetime | Longroad Lifetime | One payment. Every feature, for good. (37) | Lifetime access, not a subscription. The paywall labels it "Early-bird price" while its price is below twice the yearly price (so $59.99, not $99.99). It keeps the product ID of the earlier one-time unlock, which never sold. |

**What Roger creates in App Store Connect:**

1. **Agreements, tax and banking:** the Paid Apps agreement signed, with tax and bank details (already needed for the earlier unlock).
2. **Delete the old $0 trial.** `com.longroad.app.trial14` is retired: if it was created in App Store Connect, remove it from sale
   (or delete it while it was never submitted). Its product ID cannot be reused for anything else.
3. **Lifetime** (`com.longroad.app.unlock`, Non-Consumable): if it already exists as "Unlock Longroad" ($12.99), edit it (reference
   name Lifetime, display name "Longroad Lifetime", description "One payment. Every feature, for good."); otherwise create it.
   Family Sharing **off** (R-P5-B1 as revised: not honoured for now; once on it cannot be turned off).
   - **Price schedule:** base price $59.99 (United States) starting at launch, and a **scheduled price change** to $99.99 three
     months later (In-App Purchases → the product → Price Schedule → add a future price with its start date). Apple converts
     both for the other storefronts; the app's early-bird label follows whatever price StoreKit reports, so it disappears on its
     own when the $99.99 price starts.
4. **Subscription group "Longroad"** (Subscriptions → create the group; display name "Longroad" in en-US and zh-Hans), then in it:
   - `com.longroad.app.yearly`, duration 1 year, price $39.99 (United States; let Apple equalize the others), **level 1**.
   - `com.longroad.app.monthly`, duration 1 month, price $7.99, **level 2**. Yearly above monthly means moving from monthly to
     yearly is an upgrade (immediate, Apple prorates) and yearly to monthly a downgrade (from the next renewal).
   - **Introductory offer on the yearly plan:** type Free, duration **2 weeks**, all territories, start date = launch, no end date.
     No offer on the monthly plan.
   - Family Sharing **off** on both.
   - **Billing grace period: on** (App Store Connect → the app → Subscriptions → Billing Grace Period; 16 days is Apple's choice
     for yearly plans, any length works: the app reads the grace end from StoreKit and keeps access until then).
   - Each subscription needs a localization (display name, description) and a **review screenshot** (the paywall with the plans:
     the screenshot tour's `paywall` stop), and the group's first subscriptions go to review **with the app version** (attach them
     on the version page under "In-App Purchases and Subscriptions").
5. **Terms of Use (EULA):** the app links to Apple's standard EULA
   (`https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`) on the paywall and the trial page. Guideline 3.1.2 also
   wants the link in the App Store metadata: add "Terms of Use: <that URL>" as the last line of the description (section 3), or
   leave App Store Connect's License Agreement on Apple's standard one (the default) and keep the line in the description.
6. **Privacy Policy URL** stays `https://roger1of1.github.io/longroad-privacy/`; copy the updated `docs/privacy-site/` pages
   (purchases section) into `Roger1of1/longroad-privacy` again.
7. **Local testing before App Store Connect:** the Longroad scheme's run action uses `App/StoreKit/Longroad.storekit` (the same
   three products, the yearly plan's 2-week free intro offer, billing grace period on). In Xcode, Debug → StoreKit → Manage
   Transactions shows the trial, lets you expire it, refund it or turn off auto-renew; Editor → Time Rate speeds renewals up.

**Field limits (Apple, "In-App Purchase information", checked 31 October 2026):** display name "at least two characters and no more than 30"; description "no more than 45 characters"; review notes "should not exceed 4000 characters". `App/StoreKit/Longroad.storekit` carries the same display names and descriptions. The paywall takes only the price (`displayPrice`) and, for the yearly plan, the introductory offer's length from the App Store; its plan names come from the app's string catalog.

**owner**：付费开发者账号、付费 app 协议与税务银行、三件商品的审核截图（付费墙那一屏即可）、家庭共享关、订阅的账单宽限期开、the lifetime's price schedule ($59.99 → $99.99 after three months).

## 3. 商店页文案（en-US）

**Apple-Watch-only first release:** the public build hides WHOOP, so its store text names Apple Watch only. Guideline 2.3.1(a): "promoting content or services that it does not actually offer" is grounds for removal from the App Store and termination of the developer account. Checked against the app on 31 October 2026 (section 9.6): Home's picture with the walking watercolor figure, the Notes cards, body age veiled, focus sessions with the Live Activity, the widgets, the alerts, backups, the 14-day trial and the one-time unlock.

| Field | Apple's limit | Text | Length |
|---|---|---|---|
| App name | 30 characters | Longroad: Daily Readiness | 25 |
| Subtitle | 30 characters | Your day, drawn as a hillside | 29 |
| Promotional text | 170 characters | below | 156 |
| Description | 4,000 characters, plain text | below | 2,370 |
| Keywords | 100 bytes, each keyword longer than two characters | below | 74 |

Limits from Apple's "App information" and "Platform version information" pages (checked 31 October 2026); 2.3.7 also says "App names must be limited to 30 characters".

**No price anywhere in the metadata (guideline 2.3.7, 2.3.1(a)).** 2.3.7: "Metadata such as app names, subtitles, screenshots, and previews should not include prices". The description is not named there, but since 31 October it carries no price either: when English is the only store language, Apple shows it "in English in all App Store countries or regions" ("Localize app information"), so "$12.99" would also appear on the EU storefronts, where the price is in euros, and 2.3.1(a) forbids "promoting a false price". The description says "a one-time purchase" and the App Store shows the local price. The price appears only in the review notes and the purchase's review screenshot.

**Public promotional text** (156 characters; can be changed at any time without review):

> A quiet hillside that shows how much your body has in reserve today, built from the data your Apple Watch already collects. Everything stays on your iPhone.

**Public description** (2,370 characters; rewritten 31 October 2026: the walking figure, Home's Notes cards, body age framed as a wellness estimate, the Dynamic Island and the Home and Lock Screen widgets, the focus nudge, the strain alert in the app's own words instead of "often comes before feeling run down", no price):

> Longroad turns your nightly recovery data into one calm picture. Each morning a small watercolor figure walks a hill drawn for your day: a gentle slope when you have plenty in reserve, a steeper climb when your body is asking for an easier day. The sky shows how your energy is likely to move over the next few hours.
>
> HOW IT WORKS
> • Made for Apple Watch. Wear it to sleep and Longroad reads your overnight heart rate, heart rate variability, respiratory rate and wrist temperature from Apple Health, along with your steps and workouts.
> • Builds your own baseline. For the first few weeks the figure is drawn as a sketch while Longroad learns what is normal for you, then the slope follows your own range, not a population average.
> • Keeps Home simple. The picture, one sentence about your day and two actions. Tap Notes for the numbers behind the picture on notebook cards, each opening a plain-language page.
> • Body age, a weekly wellness estimate shown with its likely range, stays hidden until you tap to show it. It starts as an early estimate and firms up as data comes in.
>
> FOCUS SESSIONS
> • Tap Start focus to begin a reading or work session with built-in walk breaks. If Longroad sees you're already exercising, it starts an exercise session instead.
> • A Live Activity keeps the session on your Lock Screen and in the Dynamic Island, and widgets put your hillside on your Home Screen and Lock Screen.
> • A built-in personal experiment varies the length of your walk breaks a little to learn which rhythm suits you, and reports what it finds on the Methods page. You can turn it off in Settings.
>
> ALERTS THAT STAY QUIET
> • A rare heads-up when your nights point to unusual strain.
> • A short weekly summary on Sunday evening.
> • During a focus session, a nudge to get up and walk.
>
> PRIVATE BY DESIGN
> • No account, no server, no ads, no analytics. Everything is calculated and stored on your iPhone.
> • Export an encrypted backup, move it to a new iPhone, or delete all data from Settings at any time.
>
> PRICING
> • Free to download. Every feature is in each plan: a yearly subscription that starts with a 14-day free trial, a monthly subscription, or a one-time Lifetime purchase.
> • The free trial renews automatically into the yearly plan unless you cancel at least 24 hours before it ends. Manage or cancel anytime in your Apple Account settings.
>
> Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
>
> Longroad is a general wellness app. It is not a medical device and does not diagnose, treat or prevent any condition. Talk to a doctor about any health concern.

**Keywords** (74 characters; comma-separated, no spaces after commas; no other company's trademark, guideline 2.3.7, so no WHOOP):

> `recovery,hrv,heart rate variability,resting,sleep,apple watch,focus,widget`

(Changed 22 October 2026. Apple: "Don't repeat any words … included in your app name, subtitle, or category." So "readiness", already in the app name, is gone, and "resting heart rate" became "resting" because "heart rate" is already in the list. 26 characters are free.)

**A later WHOOP release** uses the same text with two changes: the promotional text says "the data your WHOOP or Apple Watch already collects", and the first HOW IT WORKS bullet becomes "Works with WHOOP, or with Apple Watch alone. If you wear Apple Watch to sleep, Longroad reads your overnight heart rate, heart rate variability, respiratory rate and wrist temperature from Apple Health." Attach WHOOP's written permission then (section 8, item 5).

**URLs (owner):**
- **Privacy Policy URL:** `https://roger1of1.github.io/longroad-privacy/`, hosted since 23 October 2026 from `Roger1of1/longroad-privacy` (the page is `docs/privacy-site/index.html`); the same URL is in `AppCoreConstants.Links.privacyPolicy`.
- **Support URL (required):** `https://roger1of1.github.io/longroad-privacy/support.html`. Roger copies `docs/privacy-site/support.html` (31 October 2026) into `Roger1of1/longroad-privacy` next to `index.html` (which now links to it), replaces its two `<support email — Roger fills>` placeholders with the address as a `mailto:` link, and enters the URL in App Store Connect. Apple: the Support URL "must lead to actual contact information (legal address, email address, telephone number), as may be required by local law"; guideline 1.5: "Make sure your app and its Support URL include an easy way to contact you". Whether the page also needs the trader address and phone for the EU storefronts is Roger's call (section 9.7).
- **Marketing URL:** optional; leave empty.

## 4. 截图

**One command, once the illustrator's final art is in the app** (Roger's Mac, on the art build's work branch; about 15–25 minutes):

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && caffeinate -i tools/store-screenshots.sh
```

- **What it produces.** `docs/store-screenshots/en-US/iPhone-17-Pro-Max/` (1320 × 2868) and `docs/store-screenshots/en-US/iPhone-17-Pro/` (1206 × 2622), each holding `01-…png` to `08-…png` in upload order; a contact sheet per size (`docs/store-screenshots/en-US/contact-sheet-<device>.png`) to review the set at a glance; and `docs/store-screenshots/last-run.txt` (commit, Xcode, runtime, stops). `--locales en-US,zh-Hans` adds Simplified Chinese for later; `--push` commits the set and pushes the work branch (never `main`). Options and details: [tools/README.md](../../tools/README.md#app-store-screenshots).
- **How.** The script builds the Debug app and its UI tests once, boots one simulator per size with the status bar at 9:41, full Wi-Fi and cellular bars and a full battery, and runs only `StoreScreenshotTests` (stops in `UITests/Support/StoreScreenshots.swift`; DEBUG harness in the UI-test bundle only, nothing in Release). Every stop is the public build (`-DVPublicBuild`), light, at the default text size, with the UI tests' synthetic data (guideline 2.3.9). The script fails, and leaves `docs/store-screenshots/` unchanged, on a missing stop, a wrong pixel size, anything but a PNG, transparency (an all-opaque alpha channel is removed: "Images can't include alpha channels or transparencies"), two identical shots or a blank one; the test fails a stop whose screen shows WHOOP, trial wording or a price.
- **It waits for the final art.** Screenshots of placeholder art read as an unfinished app (D-UI-2, D-UI-3), so run it on the build that carries the illustrator's painting; the script reminds, it cannot check. Nothing is in `docs/store-screenshots/` until then.
- **Sizes** (Apple's [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/), checked on 31 October 2026; this corrects the earlier note that 6.9-inch was the required size). Apple requires "At least one screenshot for iPhone with Dynamic Island (medium display)": 1206 × 2622 (iPhone 17 Pro) or 1179 × 2556. The 6.9-inch set (Dynamic Island, large display: 1320 × 2868, iPhone 17 Pro Max) is optional, and supplying it removes the 6.5-inch set (Face ID, large display), which is "Required if app runs on iPhone and screenshots for iPhone with Dynamic Island (large display) aren't provided". Other sizes get scaled copies. So the script makes the 6.9-inch and 6.3-inch sets and **no 6.5-inch set**. Up to 10 per size, `.png` or `.jpeg`. Longroad is iPhone-only, so no iPad set.
- **The set** (product-page order; the first three can show in search results): 01 Home on a calm day (gentle slope, sun); 02 a steep, rainy day; 03 Home with Notes open (the numbers behind the picture); 04 the slope page with the usual range and the last 28 nights; 05 body age, shown, with its 12-week chart; 06 a focus session on Home; 07 the first onboarding page ("Your day in one picture"); 08 Methods & disclaimer. Roger can drop or reorder stops: one line each in `StoreScreenshots.stops`, numbered in order.
- **Not in the set: the Live Activity and the Home Screen widget.** The UI-test build draws no Live Activity and keeps its sample data out of the App Group the widget reads, and both live outside the app, where the tests cannot place them reliably. The focus shot shows the session on Home instead. Adding them later needs hand-made shots at the same pixel sizes or a new DEBUG route; neither is part of this pipeline.
- **No paywall and no prices in store screenshots.** Conservative reading of guideline 2.3.7; recommended, no call needed. The guideline says: "Metadata such as app names, subtitles, screenshots, and previews should not include prices, terms, or descriptions that are not specific to the metadata type." The paywall ($12.99) is used only as the in-app purchase review screenshot (section 2). The store stops are unlocked Home screens and pages before any purchase step, and the test checks each screen.
- **Apple-Watch-only first release:** no WHOOP screen or wording in the public screenshots (plan §4). Every store stop runs as the public build. The tour's `public-*` stations stay the review set for the rest of the public build's screens. On a device, use a Release (public) build.
- **Clock.** The status bar always says 9:41, but the times inside the app (the weather, the focus session's start) follow the Mac's clock: run it in the daytime (the script warns outside 08:00–19:00).
- Screenshots are locked once the version is Ready for Review or Waiting for Review, so finish them before submitting.
- **iPhone Duo.** Apple: "Starting in April 2027, screenshots will be required for any app using the iOS 27.1 SDK or later" (outer display 1398 × 2034, inner 2007 × 2853). The art build on the iOS 26 SDK does not need them. When the app moves to the iOS 27.1 SDK, add an iPhone Duo entry to the script's `device_type` and `device_size` (if Xcode has a simulator for it).
- **owner**：最终美术到位前用占位画面截图会被认为「未完成」——上架截图要等画师的画接进来（D-UI-2、D-UI-3）。Once it is in: run the command above, review the two contact sheets, then drag each folder's files, in order, into App Store Connect.

## 5. 审核备注（App Review Information → Notes，英文）

Rewritten on 31 October 2026 against today's app (section 9.6). Roger decided on 23 October 2026: review notes only, **no demo video** (plan §7, item 3). Guideline 2.3.1(a): "All new features, functionality, and product changes must be described with specificity in the Notes for Review section of App Store Connect (generic descriptions will be rejected)"; Apple's review-information page warns that "Incomplete submissions will be rejected", so the notes cover how to review without Apple Watch sleep history, both purchases, every feature, the devices tested, external services and regional differences. "Sign-in required": off. The Notes field "can contain up to 4000 bytes": the text below is 3,869 bytes with the device line still a placeholder (recounted on 20 November 2026 after the three tiers' purchase paragraph; on 1 November 2026, after BG-2's sentence on background export and import, guideline 2.5.4, it was 3,751: the quoted lines with a blank line between paragraphs, as pasted). The optional paragraph below (about 200 bytes) no longer fits once the device line is filled in, unless another paragraph is shortened; keep the whole under 4,000. Plain ASCII quotes and hyphens keep the byte count equal to the character count.

**Public notes** (paste as they are, after filling the device line):

> Longroad is a general wellness app for iPhone. It turns the sleep and overnight readings of an Apple Watch worn to sleep into one picture of the day: a small watercolor figure walking a hillside. The slope is today's resistance, the sky is an energy forecast for the next few hours, and the figure's place on the path follows today's steps. Tap Notes under the picture for the readouts on notebook cards; each opens a plain-language page. Methods & disclaimer (Settings > About) gives the data, formulas and sources. Body age is a weekly wellness estimate with a range, hidden until the user taps to show it.
>
> There is no account or sign-in and no server: everything is calculated and stored on the iPhone. Apple Health access is read-only.
>
> WITHOUT APPLE WATCH SLEEP HISTORY
> The hillside needs one night recorded by an Apple Watch worn to sleep, so a device without an Apple Watch and sleep history shows only the first-run sketch. To see the full app without one, tap "See an example" on the second onboarding page ("Night data") or on Home: it opens Home with sample data, including Notes and the four detail pages with their charts, marked "Example", and the button at the bottom switches between a calm day and a steep, rainy one. The example is read-only (it reads no Health data and saves nothing), and "Back to my data" (or "Close example" during onboarding) returns to the app. The first onboarding page, "Your day in one picture", also shows a painted example.
>
> IN-APP PURCHASES (all three in this submission)
> Group "Longroad": "Longroad Yearly" (com.longroad.app.yearly, $39.99 a year, introductory offer 2 weeks free) and "Longroad Monthly" (com.longroad.app.monthly, $7.99 a month); "Longroad Lifetime" (com.longroad.app.unlock, non-consumable). Onboarding's "Try Longroad free" page starts the yearly trial through Apple's sheet; above the button: the billed price, "14 days free, then $39.99 a year. It renews automatically; cancel at least 24 hours before the trial ends", and below it Restore purchases, Terms of Use, Privacy Policy. The paywall (locked Home, Settings > Longroad plans) lists the three plans, yearly selected, the billed price largest, the selected plan's terms above the button. Settings shows the plan, its renewal date, Manage subscription and Restore purchases. When a plan ends the data stays; export and delete keep working.
>
> OTHER FEATURES
> - Start focus (Home): a reading or work session with walk breaks, in a Live Activity on the Lock Screen and in the Dynamic Island; end and rate it there or in the app. If Longroad sees the user is already exercising, it starts an exercise session instead. A built-in personal experiment varies walk-break lengths slightly (Settings > Personal experiment turns it off); Methods reports the results.
> - How do you feel? (Home): a short check-in kept on the device.
> - Widgets: the hillside on the Home Screen (small, medium) and Lock Screen.
> - Notifications, all local: rare strain alerts, a weekly summary on Sunday evening, a time-sensitive nudge to walk during focus.
> - Settings > Your data: encrypted backup export and import (passphrase), a diagnostics report shown in full before the user shares it, Delete all data. If the user leaves the app, export and import continue with the system's progress display.
>
> Devices and OS versions tested: <iPhone model, iOS version; Apple Watch model, watchOS version>.
>
> External services: none outside Apple. No server, no third-party SDK; the app reads Apple Health on the device and sells through App Store in-app purchases. The privacy policy link opens the hosted policy in Safari.
>
> Regional differences: none.
>
> Longroad makes no medical claims: it does not diagnose, treat or prevent any condition. Onboarding's last page and the Methods page say "For general wellness only. Not a medical device. Talk with your doctor about medical decisions."

**Swapped in on 31 October 2026** (Roger approved the visible "See an example" option; the paragraph above is the wording as built). The draft it replaced, for the record (3,624 bytes in all):

> WITHOUT APPLE WATCH SLEEP HISTORY
> The hillside needs one night recorded by an Apple Watch worn to sleep. Until then Home shows it as an unfinished sketch with "Your first hillside arrives after tomorrow morning's data" and a "See an example" link. It opens a sample day with every card and detail page filled in, marked "Example" throughout, drawn from built-in sample data that is never stored or mixed with the user's own; closing it returns to the first-run Home. The first onboarding page, "Your day in one picture", also shows a painted example. After one night with the watch, the next morning's hillside is drawn; the figure stays a sketch while Longroad calibrates in the first weeks.

The option would be a visible, documented part of the app for every user, not a demo mode for review: guideline 2.5.19 asks for no "hidden, dormant, or undocumented features", and 2.1(a)'s "built-in demo mode in lieu of a demo account with prior approval by Apple" is, in our reading, for apps with a login, which Longroad does not have.

**Optional paragraph (Roger's call, section 9.6).** Add it after the account paragraph if Roger wants the unreachable WHOOP code stated up front (plan §3, open question under 2.5.19):

> The binary also contains code for a second night-data source that our internal test builds use. In this build nothing shows it and none of it runs: Apple Watch, through Apple Health, is the only source.

**owner**: fill in the devices and OS versions, and confirm the regional line. A later WHOOP release adds "WHOOP API (optional night-data source)" to the external services and tells the reviewer how to continue without a WHOOP account (onboarding, "Where your night data comes from" → "Use Apple Watch at night instead").

**owner** (a later release only; not for the first release, plan §7 item 3): record the demo video with a camera, not as a screen recording. Apple asks apps with required hardware for "a video (not a screen recording) that shows your app running on a physical Apple device as it pairs and interacts with the hardware". Whether Apple Watch counts as "required hardware" is our reading; filming with a camera is the safe choice either way. Use a real iPhone with an Apple Watch and an account with several weeks of data. Walk through onboarding → Home → Notes and a readout's detail page (tap "Tap to show" for body age first) → "Start focus", end the session, rate it → Settings → paywall. Upload it as a link-only (unlisted) video and add the link to the notes.

## 6. App 隐私（营养标签）

- **Data Not Collected**：开发者不收集任何数据——没有服务器、没有分析 SDK、没有广告、不跟踪（`PrivacyInfo.xcprivacy`：`NSPrivacyTracking = false`、`NSPrivacyCollectedDataTypes` 为空）。
  不接第三方 SDK 是 owner 的裁定（2026-10-08），由 `ThirdPartyDependencyGuardTests` 守着：加依赖会让测试变红，要先改测试并写明理由。
- 购买由 Apple 处理，app 只在本机核对 Apple 签名的交易记录，不算开发者收集。
- 「分享诊断」是本人在分享面板里自己发出去的脱敏文本，不自动上传，不算收集。
- HealthKit：只读、只在本机用、不用于广告与数据挖掘（指南 5.1.3）；隐私政策里写明。
- Required-reason APIs in the privacy manifests (UserDefaults in the app and the widget, system boot time in the app since 31 October 2026): section 9.1.

## 7. 出口合规（Export Compliance）

- app 用了加密：HTTPS（系统）与加密备份（CryptoKit 的标准算法，数据只在本人手里）。按 Apple 的问卷，这类「只用系统提供的标准加密保护用户自己的数据」通常属于豁免。
- **Decided (Roger, 27 October 2026, "加"):** exempt. `App/Info.plist` declares `ITSAppUsesNonExemptEncryption = NO`, so App Store Connect no longer asks on each upload; `XcodeCatalogTests` keeps the key. For 1.0.0 (872), uploaded before the key, the answer in App Store Connect is "None of the algorithms mentioned above" (the app only uses the operating system's encryption).

## 8. 上架前的人工清单（owner）

1. 画师的画接进来（替换占位渲染器），用成品截图。
2. 托管隐私政策网页，填 Privacy Policy URL 与 `AppCoreConstants.Links.privacyPolicy`。Done on 23 October 2026 (`https://roger1of1.github.io/longroad-privacy/`). **Support page (31 October 2026):** copy `docs/privacy-site/support.html` and the updated `index.html` into `Roger1of1/longroad-privacy`, fill in the support email address (two placeholders), and enter `https://roger1of1.github.io/longroad-privacy/support.html` as the Support URL (section 3).
3. 签付费 app 协议、税务、银行；建两件内购商品。
4. Xcode 自动签名登记 App ID、App Group `group.com.longroad.app`、HealthKit（含后台送达）、时效性通知、App Group 三项能力（没有推送服务）。
5. WHOOP (B4): **written permission obtained** (owner, 7 October 2026); the written reply is on file. **Apple-Watch-only first release:** the public build hides WHOOP, so nothing is attached. If WHOOP is ever in a public build (a later WHOOP release), attach the permission at submission in the App Review Information section, not only when asked: Apple lists "Trademark or rights documentation" and says to "attach everything … before you submit" (guidelines 5.2.1 for the WHOOP name, 5.2.2 for API use). The complete-review page asks for the documents up front, even though 5.2.2 itself says "Authorization must be provided upon request". Check that the permission also covers naming WHOOP on the store page.
6. TestFlight 内测：按 `docs/field-validation.md` 的实机清单走一遍（StoreKit 沙盒试用 → 到期 → 解锁 → 恢复、Live Activity 自评按钮、按 app 设语言、VoiceOver）。
   - The purchase steps need a build with the purchase (scheme `Longroad`, Release); the Beta and Internal builds have none (item 14).
   - In-app purchases in TestFlight are not charged: TestFlight apps "automatically operate in a sandbox environment", and WWDC23 (session 10142) says "you won't be charged for testing in-app purchases… through TestFlight".
7. Fill in the review notes (section 5, public notes; no demo video for the first release, plan §7 item 3): the device line (the "See an example" paragraph is in, approved on 31 October 2026), and the optional paragraph if Roger wants it.
8. Device check 52 (`docs/field-validation.md`): since 2 November 2026 (AgeEngine 3.7.0) the app asks for no blood pressure or hypertension notification type, so the earlier must-pass check (the iOS 26.2 notification type must not crash the authorization sheet) no longer applies; check 52 now confirms that neither type is requested and that no screen mentions blood pressure.
9. Before archiving, run `tools/check-release-harness.sh` (31 October 2026: it builds and checks **Release, Internal and Beta**). In each Longroad.app, widget included, it finds none of the DEBUG harness names (`DVUITest`, `UITestComposition`, `ScriptedPurchaseStore`, `UITestReadouts`, `DVPublicBuild`, `DVFreeBuild`, the other DEBUG launch arguments and the DEBUG-only screens), and each bundle's `PrivacyInfo.xcprivacy` declares every required-reason API category its executable references. Exit status 0 = clean. `tools/mac-close-out.sh --with-app` runs it (`--no-build`) on the three builds of the round and puts its summary and findings in the result commit.
10. Before the first submission, answer the gates App Store Connect asks for (section 1): age rating, regulated medical device status (No), EU DSA trader status, and the account type that sets the seller name.
11. Mac and Apple Vision Pro: turn off availability (the sure route). Adding `UIRequiredDeviceCapabilities` = `healthkit` is an extra guard; Apple does not say it keeps the app off Mac or Vision Pro (section 1).
12. Countries or regions: set the chosen list before release; China mainland only after the ICP question is answered (section 1).
13. SDK deadline: from April 2027, uploads must be built with the iOS 27 SDK (Apple News, 9 September 2026), so any build uploaded from then on needs Xcode 27 ([upgrade steps](xcode27-upgrade-and-energy.md)). Apple does not say whether an approved build made with an older SDK can still be released after that date.
14. **Archive the right variant** (public release scope, plan §3; `project.yml`; `docs/architecture.md` section 2). The version, `1.0.0`, comes from `VERSION` through `tools/generate-project.sh`; the build number is the commit count of a full clone (or `LONGROAD_BUILD_NUMBER`) and must be above the last upload in [builds.md](builds.md). Since 8 November 2026 `tools/testflight-upload.sh [--scheme …]` does the archive, the release harness check on it and, with an App Store Connect API key on the Mac, the upload; without a key it leaves the archive in the Organizer for the steps below.
    - **Public (App Store; the only build that goes to App Review or to external TestFlight testers):** run `tools/generate-project.sh`, then choose the **Longroad** scheme → Product → Archive (Release configuration, no `LONGROAD_WHOOP`) → Distribute App → App Store Connect.
    - **Internal (Roger's WHOOP build):** choose the **Longroad Internal** scheme → Product → Archive (Internal configuration = Release + `LONGROAD_WHOOP` + `LONGROAD_FREE`: WHOOP and no purchase since 27 October 2026; build number `<commit count>.1`, so it never collides with the public build of the same commit) → Distribute App → App Store Connect with **"TestFlight Internal Only"** checked. Apple: for such builds "you can't submit them for external testing or to customers". Never add an Internal build to an App Store version or an external group.
    - **Beta (TestFlight without any purchase; Roger, 27 October 2026):** choose the **Longroad Beta** scheme → Product → Archive (Beta configuration = Release + `LONGROAD_FREE`: the public experience, Apple Watch only, with no trial, price, unlock, restore or StoreKit; build number `<commit count>.2`) → Distribute App → App Store Connect with **"TestFlight Internal Only"** checked, unless Roger later wants external testers (then upload it without that box and add it to an external group, where its first build gets Beta App Review). **Never add a Beta or Internal build to an App Store version.**
    - Before submitting a version, check in App Store Connect that its build has no `.1` or `.2` suffix and is not internal-only. On a device, the public build's onboarding offers no WHOOP and Settings has no WHOOP row; the public build has the trial page in onboarding and "Longroad Unlock" in Settings, the Beta has neither.
    - The Mac close-out builds Debug, Release, Internal and Beta with zero warnings (`tools/mac-close-out.sh --with-app`), and the UI tests cover the public and the purchase-free behaviour (`PublicBuildTests`, `-DVPublicBuild YES`; `FreeBuildTests`, `-DVFreeBuild YES`).
    - Device check (plan §5): install the public build over an internal one. Stored WHOOP data and the WHOOP keychain items stay untouched and hidden (the public build does not open them), and the nights come from Apple Watch from then on (recorded as a source switch, as when switching in Settings).

## 9. Pre-submission self-check, 31 October 2026

Checked against the code at `6156a68` and this branch, and against Apple's pages as fetched on 31 October 2026: the App Review Guidelines ("Last Updated: October 16, 2026"); App Store Connect Help, "App information", "Platform version information", "In-App Purchase information" and "Localize app information"; App Review Help, "5.1.1 purpose strings"; "App privacy details"; Bundle Resources, `NSPrivacyAccessedAPIType` and `NSPrivacyAccessedAPITypeReasons`. support.apple.com could not be reached from this environment. Earlier checks of 22 October 2026 are in the [research note](../research/2026-10-22-app-store-review-and-release.md).

Legend: **Fixed**: changed on this branch. **OK**: checked, nothing to change. **Mac**: answered by the next Mac round. **Roger**: needs Roger's call (a recommendation is given; an unanswered item follows it).

### 9.1 Privacy manifests and required-reason APIs

Apple's five categories and the APIs in each were compared with a search of the shipped code (App, Shared, Widget and every package the app links).

- [x] **Fixed.** System boot time: `ProcessInfo.processInfo.systemUptime` times the store compaction at launch (`Sources/Storage/VitalsStoreCompaction.swift`, since 62c9456), but `App/PrivacyInfo.xcprivacy` said boot time was not used. It now declares `NSPrivacyAccessedAPICategorySystemBootTime` with **35F9.1** ("to measure the amount of time that has elapsed between events that occurred within the app or to perform calculations to enable timers"; nothing derived leaves the device). Apple: apps that use such an API without the reason in the manifest "aren't accepted by App Store Connect".
- [x] **OK.** UserDefaults: the app uses its own standard defaults (**CA92.1**) and the App Group's (**1C8F.1**); the widget only the App Group's (**1C8F.1**, no `UserDefaults.standard` in `Widget/`).
- [x] **OK.** File timestamps, disk space, active keyboards: not used. The compaction's file size (`URLResourceValues.fileSize`) is not among the APIs Apple lists.
- [x] **OK.** `NSPrivacyTracking` false, no tracking domains, no collected data types (`ThirdPartyDependencyGuardTests`). New `PrivacyManifestGuardTests` (Linux too): the app's manifest covers every category the shipped sources use, and every declared reason is one Apple approves for its category.
- [x] **Fixed (1 November 2026).** `tools/check-release-harness.sh` checks the built bundles of Release, Internal and Beta: both manifests are inside, and each declares every category its executable references. Its first Mac run (`b830ecc`) found that `LongroadWidget.appex` references `systemUptime` in all three: the widget links Storage, and the linker keeps the compaction code although the widget opens the store read-only and never compacts. `Widget/PrivacyInfo.xcprivacy` now declares `NSPrivacyAccessedAPICategorySystemBootTime` with 35F9.1, as the app does (`PrivacyManifestGuardTests` holds it). Next Mac round: the harness should report no finding.

### 9.2 Info.plist

- [x] **OK.** `NSHealthShareUsageDescription` (en and zh-Hans, `App/InfoPlist.xcstrings`; `XcodeCatalogTests` keeps them in step) names every type the app reads (`HealthReadRegistryTests`), says the data stays on the device, names no WHOOP and passes the app's wellness word list. `NSHealthUpdateUsageDescription` stays: the upload validator required it (1.0.0 (871)), and it says nothing is written. Guideline 5.1.3(ii): the app writes nothing to HealthKit.
- [x] **OK.** No other protected resource: no location, camera, microphone, contacts, photos, motion, Bluetooth or tracking prompt in the code, so no other purpose string is needed; notifications need none. Other keys: `UIBackgroundModes` = fetch with one BGTask identifier, `NSSupportsLiveActivities`, `ITSAppUsesNonExemptEncryption` = NO (section 7).
- [x] **Added (1 November 2026, research BG-2; guideline 2.5.4, background services only for their intended purposes).** `BGTaskSchedulerPermittedIdentifiers` = `com.longroad.app.refresh` (the morning refresh, `BGAppRefreshTask`, background mode `fetch`) and `com.longroad.app.datajob.*` (iOS 26's continued-processing task for "Import backup" and "Export encrypted backup": submitted only when the user taps one of them, in the foreground, with the system's progress display; one identifier per run under the wildcard; no background mode needed). If a job cannot get that task, UIKit's background-task assertion (task completion, about 30 seconds) covers the same job. Since 8 November 2026 (D9) the same assertion also lets a settlement, replay or backfill page that is already running finish when the app leaves the foreground or its refresh time ends (task completion, its intended purpose; `PipelineBackgroundAssertions`), so the store in the App Group container is never written while the app is suspended. Nothing else runs in the background. `BackgroundTaskIdentifierGuardTests` (Linux too) keeps the plist, the constants and the two adapters in step. The review notes (section 5) say it in one sentence under "Settings > Your data".
- [ ] **Roger (low).** The HealthKit purpose string is six sentences, about 150 words. Apple's purpose-string help: "Write one brief, complete sentence in active voice and sentence case, ending with a period" and "Don't fill the request with marketing copy or a full feature list". It lists data types rather than features, and 5.1.1(ii) asks purpose strings to "clearly and completely describe your use of the data". **Recommendation: keep it for 1.0.0**; if App Review comments, shorten both languages to one sentence, such as "Longroad reads your sleep, heart, activity, workout and cycle data from Health to draw your day's hillside, energy forecast and trends on this iPhone.", and relax `HealthReadRegistryTests`, which now requires a word for every read type.
- [ ] **Roger (open since 22 October).** `UIRequiredDeviceCapabilities` = `healthkit` is only an extra guard; turning off Mac and Apple Vision Pro availability in App Store Connect is the sure route (section 1).

### 9.3 Network

- [x] **OK.** Public build (Release, and Beta): the only `URLSession` code is in `WhoopClient`. In `AppEnvironment.production` with `whoopAvailable == false` the WHOOP reader, authorizer, keychain store, traffic governor and revoke transport are `WhoopUnavailable` placeholders that never touch the network. A `WhoopSession` is still built, but with empty credentials it throws `missingCredentials` before any request, and nothing in the public build asks it for a token. The "WHOOP" source link (`app.whoop.com`) appears only for a WHOOP night source, which the public build never has.
- [x] **OK.** Everything else that leaves the app is a system hand-off the person taps: the privacy policy link (opens Safari), the Health and Settings app links, the share sheet for backups and diagnostics. Purchases go through StoreKit. MetricKit payloads arrive on the device and stay in the App Group.
- [x] **OK.** Internal: WHOOP's API only, through an ephemeral `URLSession`.
- Observation, no change: the public build could pass a no-op token transport to `WhoopSession` as a second guard. Not needed for correctness; left out to keep this lane out of `AppEnvironment.swift`.

### 9.4 "Data Not Collected" and the privacy policy

- [x] **OK.** Apple: "'Collect' refers to transmitting data off the device in a way that allows you and/or your third-party partners to access it for a period longer than what is necessary to service the transmitted request in real time", and "Data that is processed only on device is not 'collected'". Longroad has no server, no account and no third-party SDK; health data and everything derived from it stay on the device; the store is excluded from iCloud Backup.
- [x] **OK.** Purchases and Apple's own crash reports: "You are not responsible for disclosing data collected by Apple." The policy already says Apple may share crash reports when the person has turned that on.
- [x] **OK.** The policy (in-app `PrivacyPolicyContent`, `docs/privacy-policy.md`, `docs/privacy-site/index.html`) matches the code: read-only Health, on-device storage, no push service, encrypted export only on request, diagnostics shown in full and shared only by the person, the trial and unlock handled by Apple, deletion. The support page says the same in short.
- [ ] **Roger (low).** A diagnostics report or a backup leaves the device only through the share sheet, sent by the person to wherever they choose; the app transmits nothing itself. Our reading: that is not collection by the app, and a report a person emails to support is a customer-service request. Apple's optional-disclosure rule for data entered in an app's own submission form ("the user's name or account name is prominently displayed in the submission form") does not fit a share sheet either way. Recommendation: keep "Data Not Collected"; add it to the App Review appointment's questions if Roger wants certainty.
- [x] **OK, our reading.** Guideline 5.1.3(ii), "may not store personal health information in iCloud": the app stores nothing in iCloud; an encrypted backup goes only where the person saves it. 5.1.3(iii)–(iv) (human subject research): the personal experiment on walk-break lengths is for the person's own use, on the device, with no researcher receiving data, so it is not research in that sense.

### 9.5 Health claims (guideline 1.4.1)

1.4.1: "Apps must clearly disclose data and methodology to support accuracy claims relating to health measurements", "apps that claim to … measure blood pressure … using only the sensors on the device are not permitted", and "Apps should remind users to check with a doctor in addition to using the app and before making medical decisions."

- [x] **OK.** "For general wellness only. Not a medical device. Talk with your doctor about medical decisions." closes onboarding (the "Wellness reference" note on the last page), the Methods page and the wellness export. The store description ends with the same position.
- [x] **OK.** Methods discloses the data, the formulas, the sources and the ranges, and states its weak points. No accuracy figure appears in the app or the store text. The app's wellness word list (no condition names, no diagnose, treat, cure or prevent) is enforced by tests on every catalogue, the Methods text, the policy and the HealthKit purpose string.
- [x] **OK.** Body age is shown as an estimate with a range, labelled "Early estimate" while calibrating (the confidence mark beside it was removed on 20 November 2026), hidden until tapped, updated weekly. Readiness is the slope's four tiers (Go, Steady, Care, Recover) and the energy forecast, both described as the person's own range, not a measurement.
- [x] **OK.** Blood pressure: Longroad neither reads nor measures it. Since 1 November 2026 (Roger's decision 12, F1 of the [wellness wording audit](../research/2026-11-01-wellness-wording-audit.md)) no push relays Apple Watch's hypertension notifications, and since 2 November 2026 (F6 and the hypertension read, AgeEngine 3.7.0) the app no longer requests or reads cuff readings or those notifications: body age uses four signals, and the purpose string, the policy, Methods and the body age page say nothing about blood pressure.
- [x] **Fixed (store text).** Section 3: body age is called "a weekly wellness estimate shown with its likely range"; the strain alert uses the app's own words, "when your nights point to unusual strain", instead of the predictive "often comes before feeling run down" (research note, section 3.2).
- [ ] **Roger (low).** Methods explains body age as a "risk-equivalent age" built from all-cause mortality hazard ratios, the figure's position uses life expectancy ("microlife", never shown), and Home compares body age with "your peers". That is the methodology disclosure 1.4.1 asks for, not a diagnosis. Recommendation: keep it; it is question 2 for the App Review appointment (research note, section 6.3).

### 9.6 Store text and review notes

- [x] **Fixed.** In-app purchase descriptions: the drafts (about 150 characters) exceeded Apple's 45; new ones of 43 and 42 characters, with the longer text in each purchase's review notes (section 2; `App/StoreKit/Longroad.storekit` matches).
- [x] **Fixed.** The public description had "$12.99"; the English text shows on every storefront without its own localization, so the EU storefronts would show a dollar price (2.3.1(a), "promoting a false price"). It now says "a one-time purchase" (section 3).
- [x] **OK.** Name 25 / 30, subtitle 29 / 30, promotional text 156 / 170, description 2,370 / 4,000, keywords 74 / 100 bytes. No price in the name, subtitle, keywords, promotional text or screenshots (2.3.7; section 4). No WHOOP in any public text. Keywords repeat no word of the name, subtitle or category.
- [x] **Fixed.** Description and review notes now follow today's app: the walking watercolor figure, Home's Notes cards, body age veiled, focus sessions with the Live Activity and Dynamic Island, the Home Screen and Lock Screen widgets, three kinds of local notifications, backups, the trial and the unlock; the notes add the check-in (section 5, 3,617 of 4,000 bytes). Rechecked on 1 November 2026 after decision 12 dropped the blood pressure prompt (F1, F2): the app sends exactly the three kinds that onboarding ("Longroad sends only three kinds."), the Settings footer, the description's ALERTS THAT STAY QUIET and the notes' "Notifications, all local" name (strain alerts, now one per red cluster; the Sunday summary; the walk nudge during focus), so none of them changes.
- [x] **Roger approved (31 October 2026).** A visible "See an example" option, on the onboarding night-data page and on Home until the first settled picture (also under the lock card when the trial was skipped); the review notes (section 5) describe it.
- [ ] **Roger.** The optional notes paragraph that states the unreachable WHOOP code (2.5.19, "Don't include any hidden, dormant, or undocumented features"; plan §3). Recommendation: include it unless the App Review appointment answers the question first; stating it costs one paragraph and leaves nothing undocumented.
- [ ] **owner.** The device line of the notes; the IAP review screenshot (the paywall).

### 9.7 Support URL

- [x] **Fixed.** `docs/privacy-site/support.html`: what Longroad is, contact, a sketch without Apple Watch sleep data, the trial and the one-time unlock, restoring purchases, a new iPhone and backups, deleting data, diagnostics, privacy in short, the wellness note; a short Chinese section. No scripts, tracking or external assets; linked from `index.html`.
- [ ] **owner.** Copy both files into `Roger1of1/longroad-privacy`, replace the two email placeholders, and enter `https://roger1of1.github.io/longroad-privacy/support.html` as the Support URL (section 8, item 2).
- [ ] **Roger.** Apple says the Support URL "must lead to actual contact information (legal address, email address, telephone number), as may be required by local law". For the US an email address is the usual minimum (our reading). For the EU storefronts, a trader's address, phone and email already appear on the product page (section 1); whether to repeat them on the page is Roger's call. Recommendation: email only, unless Roger's trader declaration makes the address public anyway.
- Not linked: Apple's refund page. support.apple.com could not be reached to confirm its current address, so the page says only that Apple handles payments and refunds.

### 9.8 Release harness

- [x] **Fixed.** `tools/check-release-harness.sh` builds and checks Release, Internal and Beta (section 8, item 9); `tools/mac-close-out.sh --with-app` runs it on the round's own builds and reports it in the result commit; `BuildVariantGuardTests` keeps the list equal to project.yml's release-type configurations.
- [ ] **Mac.** The next round with `--with-app` gives the first real result (and settles 9.1's widget point).
