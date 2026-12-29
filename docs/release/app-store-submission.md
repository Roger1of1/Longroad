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
> again (done on 25 December 2026, with that day's text); device check 52 is no longer a must-pass item (section 8, item 8; section 9.5).
>
> **Update, 25 December 2026** (UTC; the evening of 24 December in Seattle). The clear first minute (D-UI-25,
> [plan](../plans/2026-12-24-clear-first-minute.md)): every reading has one plain name, body age opens at once as one number without a range, and the
> page called Notebook is Details. The promotional text, the description, the keywords, the screenshot list, the review notes and the self-check
> (sections 3, 4, 5 and 9) say so. They describe the App Store build (Release) **after** `claude/clear-first-minute` is merged: do not paste them for an
> older build. That build keeps its classic Home and its painted widget, so these texts promise no touchable picture, no sample day as the first
> screen and no moving widget; those are in the Beta ([public-test.md](public-test.md), agreed on 25 December 2026).
>
> **Update, 28 December 2026** (Seattle). The App Store build is the Beta plus the purchase (Roger; D-UI-34): it has the scene Home, the sample day,
> the coast and the living widget. The texts and the screenshot set below were written for the build before that: **section 10 lists what must be
> redone** before anything is pasted or taken.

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
| 内容版权 | 自有；美术由画师交付（D-UI-3）。The person's moving drawings (D-UI-21) and the coast behind (D-UI-27) were made with AI tools; both are in the App Store build since 28 December 2026 (section 10, "Rights"). 25 December 2026: About names no illustrator today, though D-UI-3 planned it | 画师的授权已于 2026-12-05 了结（`docs/progress.md`, "Owner to-dos", item 3），不再问 owner |
| 语言 | English（主）、简体中文 | 与 app 内一致 |
| 价格 | 免费下载 + App 内购买 | 见第 2 节 |

## 2. App 内购买（阶段 5 计划第 5 节，商品号不能改）

| Product ID | Type | Price | Display name (en-US) | Description (en-US, shown to customers) | Review notes (for App Review only) |
|---|---|---|---|---|---|
| `com.longroad.app.unlock` | Non-Consumable | $12.99 | Unlock Longroad | One-time purchase. Every feature, for good. | One-time purchase that keeps every feature running after the free trial: nightly data sync, the daily analysis, hillside and widget updates, alerts and focus sessions. Not a subscription. Bought on the paywall ("Unlock for <price>"), reached from onboarding's trial page, Settings > Longroad Unlock or the locked Home. |
| `com.longroad.app.trial14` | Non-Consumable | Free ($0) | 14-day Trial | Every feature free for 14 days. No charge. | The free trial of guideline 3.1.1 ("XX-day Trial"). Started from onboarding's "Try Longroad free" page or the paywall ("Start free trial"); no payment information is needed and nothing is charged automatically. When it ends, nightly data sync and hillside updates pause until the one-time unlock; the data stays and can be exported or deleted. |

**Field limits (Apple, "In-App Purchase information", checked 31 October 2026):** display name "at least two characters and no more than 30"; description "no more than 45 characters" ("A description of the In-App Purchase that potentially displays to users"; on the App Store under the purchase's name when it is promoted); review notes "should not exceed 4000 characters". The descriptions drafted before 31 October were about 150 characters each, which App Store Connect would not accept; their text moved to the review notes column (43 and 42 characters now). `App/StoreKit/Longroad.storekit` carries the same display names and descriptions. The paywall takes only the price from the App Store (`displayPrice`), never the description.

The trial's display name follows guideline 3.1.1's naming convention, "XX-day Trial." (proposed instead of "14-Day Free Trial" on 22 October 2026; how strictly reviewers apply it is not public, and the rename costs nothing). Roger confirmed it on 23 October 2026 (plan §7, item 9). The product ID does not change. `App/StoreKit/Longroad.storekit`, `App/Debug/UITest/ScriptedPurchaseStore.swift`, the test fixtures in `Tests/AppCoreTests` and `Tests/AppPresentationTests`, and the comment in `Sources/AppCore/Entitlement/EntitlementProduct.swift` now say "14-day Trial". **owner**: use the same display name in App Store Connect.

**owner**：付费开发者账号、付费 app 协议与税务银行、两件商品的审核截图（付费墙那一屏即可）、家庭共享关。

## 3. 商店页文案（en-US）

**Apple-Watch-only first release:** the public build hides WHOOP, so its store text names Apple Watch only. Guideline 2.3.1(a): "promoting content or services that it does not actually offer" is grounds for removal from the App Store and termination of the developer account. Rewritten on 25 December 2026 (UTC) for the app after the clear first minute (D-UI-25), checked against its plan and the code of the App Store build: Home's picture and what its hill, sky and person mean, Notes with a page for each reading, body age open as one number, focus sessions with the Live Activity, the widgets, the alerts, backups, the 14-day trial and the one-time unlock (first checked on 31 October 2026, section 9.6).

**Before pasting:** read the text once beside the build that is submitted. The PRICING lines describe the purchase that is in the code today; when the pricing baseline of 20 November 2026 (CLAUDE.md: a yearly and a monthly subscription and a lifetime purchase) is merged, they change with it, here and in the review notes.

| Field | Apple's limit | Text | Length |
|---|---|---|---|
| App name | 30 characters | Longroad: Daily Readiness | 25 |
| Subtitle | 30 characters | Your day, drawn as a hillside (still true; proposed instead: "Your body today in one picture", 30, which says what the app is about; **owner**) | 29 |
| Promotional text | 170 characters | below | 163 |
| Description | 4,000 characters, plain text | below | 2,817 |
| Keywords | 100 bytes, each keyword longer than two characters | below | 90 |

Limits from Apple's "App information" and "Platform version information" pages (checked 31 October 2026); 2.3.7 also says "App names must be limited to 30 characters".

**No price anywhere in the metadata (guideline 2.3.7, 2.3.1(a)).** 2.3.7: "Metadata such as app names, subtitles, screenshots, and previews should not include prices". The description is not named there, but since 31 October it carries no price either: when English is the only store language, Apple shows it "in English in all App Store countries or regions" ("Localize app information"), so "$12.99" would also appear on the EU storefronts, where the price is in euros, and 2.3.1(a) forbids "promoting a false price". The description says "a one-time purchase" and the App Store shows the local price. The price appears only in the review notes and the purchase's review screenshot.

**Public promotional text** (163 characters; can be changed at any time without review):

> One picture of how your body is doing today: the hill is your recovery, the sky is your energy, the person is you. Drawn on your iPhone from your Apple Watch data.

**Public description** (2,817 characters; rewritten 25 December 2026, UTC, in the app's plain names: what the hill, the sky and the person mean and the time each covers, what a person needs, body age as one number with what it does not say; no price; no button is quoted that may still change its words):

> Longroad turns what your Apple Watch records at night into one picture of how your body is doing today. It is worked out on your iPhone and stays there.
>
> WHAT THE PICTURE SAYS
> • The hill is your recovery over the last 7 nights. Good runs downhill, normal is flat, low is a climb.
> • The sky is your energy now, an estimate from your sleep and the time of day. Clear is high, clouds are medium, rain is low.
> • The person is you after last night. A better night than your usual draws a kid, a rougher one an old person.
> • The three cover different times, so they can disagree. A short night and high energy this morning can both be true.
> • One sentence says what to do with the day, such as "Take a 25-min walk" or "Take it easy today". Tap Notes for the numbers behind it, each with a plain-language page.
>
> WHAT IT NEEDS
> • An Apple Watch worn to sleep. Longroad reads your sleep and your overnight heart rate, heart rate variability, breathing rate and wrist temperature from Apple Health, along with your steps and workouts.
> • A few weeks to learn your usual. Nights your watch recorded in the last 90 days already count. Until Longroad knows your usual, the hill is a dashed line.
>
> BODY AGE
> • One number, updated weekly, from our own formula. It compares your cardio fitness, your sleeping heart rate, how regular your sleep is and, from age 50, your walking speed with reference values.
> • It is a wellness estimate. It doesn't say whether you have a health condition, and it doesn't predict how long you will live.
>
> FOCUS SESSIONS
> • Start a reading or work session from Home, with built-in walk breaks. If Longroad sees you're already exercising, it starts an exercise session instead.
> • A Live Activity keeps the session on your Lock Screen and in the Dynamic Island, and widgets put your picture on your Home Screen and Lock Screen.
> • A built-in personal experiment varies your walk breaks and the stretches after the first a little to learn which rhythm suits you, and reports what it finds on the Methods page. You can turn it off in Settings.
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
> • Free to download, with a 14-day free trial. No payment information needed to start, and no automatic charge.
> • After the trial, a one-time purchase unlocks Longroad for good. Not a subscription.
>
> Longroad is a general wellness app. It is not a medical device and does not diagnose, treat or prevent any condition. Talk to a doctor about any health concern.

**Keywords** (90 characters; comma-separated, no spaces after commas; no other company's trademark, guideline 2.3.7, so no WHOOP):

> `recovery,hrv,heart rate variability,resting,sleep,apple watch,focus,widget,energy,body age`

(Changed 22 October 2026. Apple: "Don't repeat any words … included in your app name, subtitle, or category." So "readiness", already in the app name, is gone, and "resting heart rate" became "resting" because "heart rate" is already in the list. "energy" and "body age", the app's own names for two readings, were added on 25 December 2026, UTC; 10 bytes are free. If the subtitle changes to "Your body today in one picture", drop "body age" to "age", since a word of the subtitle is not repeated.)

**A later WHOOP release** uses the same text with two changes: the promotional text ends "Drawn on your iPhone from your WHOOP or Apple Watch data.", and the first WHAT IT NEEDS bullet becomes "WHOOP, or an Apple Watch worn to sleep. With the watch, Longroad reads your sleep and your overnight heart rate, heart rate variability, breathing rate and wrist temperature from Apple Health." Attach WHOOP's written permission then (section 8, item 5).

**URLs (owner):**
- **Privacy Policy URL:** `https://roger1of1.github.io/longroad-privacy/`, hosted since 23 October 2026 from `Roger1of1/longroad-privacy` (the page is `docs/privacy-site/index.html`; replaced on 25 December 2026 with that day's text, `aa8b602`, without the link to the support page until that one is there); the same URL is in `AppCoreConstants.Links.privacyPolicy`.
- **Support URL (required):** `https://roger1of1.github.io/longroad-privacy/support.html`. Roger copies `docs/privacy-site/support.html` (31 October 2026) into `Roger1of1/longroad-privacy` next to `index.html` (which now links to it), replaces its two `<support email — Roger fills>` placeholders with the address as a `mailto:` link, and enters the URL in App Store Connect. Apple: the Support URL "must lead to actual contact information (legal address, email address, telephone number), as may be required by local law"; guideline 1.5: "Make sure your app and its Support URL include an easy way to contact you". Whether the page also needs the trader address and phone for the EU storefronts is Roger's call (section 9.7).
- **Marketing URL:** optional; leave empty.

## 4. 截图

**One command, once the illustrator's final art is in the app** (Roger's Mac, on the art build's work branch; about 15–25 minutes):

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && caffeinate -i tools/store-screenshots.sh
```

- **What it produces.** `docs/store-screenshots/en-US/iPhone-17-Pro-Max/` (1320 × 2868) and `docs/store-screenshots/en-US/iPhone-17-Pro/` (1206 × 2622), each holding `01-…png` to `08-…png` in upload order; a contact sheet per size (`docs/store-screenshots/en-US/contact-sheet-<device>.png`) to review the set at a glance; and `docs/store-screenshots/last-run.txt` (commit, Xcode, runtime, stops). `--locales en-US,zh-Hans` adds Simplified Chinese for later; `--push` commits the set and pushes the work branch (never `main`). Options and details: [tools/README.md](../../tools/README.md#app-store-screenshots).
- **How.** The script builds the Debug app and its UI tests once, boots one simulator per size with the status bar at 9:41, full Wi-Fi and cellular bars and a full battery, and runs only `StoreScreenshotTests` (stops in `UITests/Support/StoreScreenshots.swift`; DEBUG harness in the UI-test bundle only, nothing in Release). Every stop is the public build (`-DVPublicBuild`), light, at the default text size, with the UI tests' synthetic data (guideline 2.3.9). The script fails, and leaves `docs/store-screenshots/` unchanged, on a missing stop, a wrong pixel size, anything but a PNG, transparency (an all-opaque alpha channel is removed: "Images can't include alpha channels or transparencies"), two identical shots or a blank one; the test fails a stop whose screen shows WHOOP, trial wording or a price.
- **It waits for the final art.** Screenshots of placeholder art read as an unfinished app (D-UI-2, D-UI-3), so run it on the build that carries the illustrator's painting; the script reminds, it cannot check. Nothing is in `docs/store-screenshots/` until then. The sun, the clouds, the rain and the moon are painted again since 26 December 2026, in the public build too (D-UI-32): a set taken from an earlier build shows the old sky.
- **Sizes** (Apple's [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/), checked on 31 October 2026; this corrects the earlier note that 6.9-inch was the required size). Apple requires "At least one screenshot for iPhone with Dynamic Island (medium display)": 1206 × 2622 (iPhone 17 Pro) or 1179 × 2556. The 6.9-inch set (Dynamic Island, large display: 1320 × 2868, iPhone 17 Pro Max) is optional, and supplying it removes the 6.5-inch set (Face ID, large display), which is "Required if app runs on iPhone and screenshots for iPhone with Dynamic Island (large display) aren't provided". Other sizes get scaled copies. So the script makes the 6.9-inch and 6.3-inch sets and **no 6.5-inch set**. Up to 10 per size, `.png` or `.jpeg`. Longroad is iPhone-only, so no iPad set.
- **The set** (product-page order; the first three can show in search results): 01 Home on a calm day (gentle slope, sun); 02 a steep, rainy day; 03 Home with Notes open (the numbers behind the picture); 04 the Recovery page with your usual range and the last 28 nights; 05 the Body age page, one number and its 12-week chart; 06 a focus session on Home; 07 the first onboarding page ("Your day in one picture"); 08 Methods & disclaimer. The file names keep their old words (`03-notes`, `04-slope`). The stops still launch the classic Home, which the App Store build no longer has (section 10): turn them to the scene Home before the set is taken, and it matches the videos ([launch-shot-list.md](launch-shot-list.md)). Roger can drop or reorder stops: one line each in `StoreScreenshots.stops`, numbered in order.
- **Not in the set: the Live Activity and the Home Screen widget.** The UI-test build draws no Live Activity and keeps its sample data out of the App Group the widget reads, and both live outside the app, where the tests cannot place them reliably. The focus shot shows the session on Home instead. Adding them later needs hand-made shots at the same pixel sizes or a new DEBUG route; neither is part of this pipeline.
- **No paywall and no prices in store screenshots.** Conservative reading of guideline 2.3.7; recommended, no call needed. The guideline says: "Metadata such as app names, subtitles, screenshots, and previews should not include prices, terms, or descriptions that are not specific to the metadata type." The paywall ($12.99) is used only as the in-app purchase review screenshot (section 2). The store stops are unlocked Home screens and pages before any purchase step, and the test checks each screen.
- **Apple-Watch-only first release:** no WHOOP screen or wording in the public screenshots (plan §4). Every store stop runs as the public build. The tour's `public-*` stations stay the review set for the rest of the public build's screens. On a device, use a Release (public) build.
- **Clock.** The status bar always says 9:41, but the times inside the app (the weather, the focus session's start) follow the Mac's clock: run it in the daytime (the script warns outside 08:00–19:00).
- Screenshots are locked once the version is Ready for Review or Waiting for Review, so finish them before submitting.
- **iPhone Duo.** Apple: "Starting in April 2027, screenshots will be required for any app using the iOS 27.1 SDK or later" (outer display 1398 × 2034, inner 2007 × 2853). The art build on the iOS 26 SDK does not need them. When the app moves to the iOS 27.1 SDK, add an iPhone Duo entry to the script's `device_type` and `device_size` (if Xcode has a simulator for it).
- **owner**：最终美术到位前用占位画面截图会被认为「未完成」——上架截图要等画师的画接进来（D-UI-2、D-UI-3）。Once it is in: run the command above, review the two contact sheets, then drag each folder's files, in order, into App Store Connect.

## 5. 审核备注（App Review Information → Notes，英文）

Rewritten on 31 October 2026, and on 25 December 2026 (UTC) for the clear first minute (D-UI-25): the plain names of the readings, body age open, no quoted label that may still change (section 9.6). Roger decided on 23 October 2026: review notes only, **no demo video** (plan §7, item 3). Guideline 2.3.1(a): "All new features, functionality, and product changes must be described with specificity in the Notes for Review section of App Store Connect (generic descriptions will be rejected)"; Apple's review-information page warns that "Incomplete submissions will be rejected", so the notes cover how to review without Apple Watch sleep history, both purchases, every feature, the devices tested, external services and regional differences. "Sign-in required": off. The Notes field "can contain up to 4000 bytes": the text below is 3,625 bytes with the device line still a placeholder (counted on 25 December 2026, UTC: the quoted lines with a blank line between paragraphs, as pasted; it was 3,751 before), 3,829 with the optional paragraph below; keep it under 4,000 with the device line filled in and any optional paragraph added. Plain ASCII quotes and hyphens keep the byte count equal to the character count.

**Public notes** (paste as they are, after filling the device line):

> Longroad is a general wellness app for iPhone. It turns the sleep and overnight readings of an Apple Watch worn to sleep into one picture of the day. The hill is recovery over the last 7 nights (downhill is good, uphill is low). The sky is an energy estimate for now (clear, clouds, rain). The person is the user after last night: a kid after a better night than usual, an old person after a rougher one. Tap Notes under the picture for the readings; each opens a plain-language page. Body age is a weekly wellness estimate, one number from our own formula; its page shows what makes it up and says that it doesn't show whether someone has a health condition. Methods & disclaimer (Settings > About) gives the data, formulas, sources and uncertainty.
>
> There is no account or sign-in and no server: everything is calculated and stored on the iPhone. Apple Health access is read-only.
>
> WITHOUT APPLE WATCH SLEEP HISTORY
> The picture needs one night recorded by an Apple Watch worn to sleep. To see the full app without one, tap "See an example" on the second onboarding page ("Night data") or on Home. It opens Home with sample data, including Notes and the detail pages with their charts, marked as a sample on every page. The buttons at the bottom show another sample day or return to the app. The sample is read-only: it reads no Health data and saves nothing.
>
> IN-APP PURCHASES (both in this submission)
> "14-day Trial" (com.longroad.app.trial14, non-consumable, $0) and "Unlock Longroad" (com.longroad.app.unlock, non-consumable, $12.99 in the US, one-time, not a subscription). Before the trial starts, onboarding's "Try Longroad free" page and the paywall state the 14 days, what stops when it ends (nightly data sync, the daily analysis, picture and widget updates, alerts, focus sessions), the one-time price from the App Store, and that no payment information is needed and nothing is charged automatically. Start the trial there or in Settings > Longroad Unlock; Unlock is on the same paywall. Restore purchases is on the paywall, the locked Home and Settings. After the trial the data stays, and export and delete keep working.
>
> OTHER FEATURES
> - Focus session (button on Home): reading or work with walk breaks, in a Live Activity on the Lock Screen and in the Dynamic Island; end and rate it there or in the app. If the user is already exercising, it starts an exercise session instead. The first stretch lasts as long as the button says; after it a built-in personal experiment varies the walk breaks (5 or 10 minutes) and the later stretches (25 or 50 minutes) (Settings > Personal experiment turns it off); Methods reports the results.
> - How do you feel? (Home): a short answer kept on the device.
> - Widgets: the picture on the Home Screen (small, medium) and Lock Screen.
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

**Swapped in on 31 October 2026** (Roger approved the visible "See an example" option; the paragraph above describes it as built, reworded on 25 December so that it stays true if the sample's own labels change). The draft it replaced, for the record (3,624 bytes in all):

> WITHOUT APPLE WATCH SLEEP HISTORY
> The hillside needs one night recorded by an Apple Watch worn to sleep. Until then Home shows it as an unfinished sketch with "Your first hillside arrives after tomorrow morning's data" and a "See an example" link. It opens a sample day with every card and detail page filled in, marked "Example" throughout, drawn from built-in sample data that is never stored or mixed with the user's own; closing it returns to the first-run Home. The first onboarding page, "Your day in one picture", also shows a painted example. After one night with the watch, the next morning's hillside is drawn; the figure stays a sketch while Longroad calibrates in the first weeks.

The option would be a visible, documented part of the app for every user, not a demo mode for review: guideline 2.5.19 asks for no "hidden, dormant, or undocumented features", and 2.1(a)'s "built-in demo mode in lieu of a demo account with prior approval by Apple" is, in our reading, for apps with a login, which Longroad does not have.

**Optional paragraph (Roger's call, section 9.6).** Add it after the account paragraph if Roger wants the unreachable WHOOP code stated up front (plan §3, open question under 2.5.19):

> The binary also contains code for a second night-data source that our internal test builds use. In this build nothing shows it and none of it runs: Apple Watch, through Apple Health, is the only source.

**owner**: fill in the devices and OS versions, and confirm the regional line. A later WHOOP release adds "WHOOP API (optional night-data source)" to the external services and tells the reviewer how to continue without a WHOOP account (onboarding, "Where your night data comes from" → "Use Apple Watch at night instead").

**owner** (a later release only; not for the first release, plan §7 item 3): record the demo video with a camera, not as a screen recording. Apple asks apps with required hardware for "a video (not a screen recording) that shows your app running on a physical Apple device as it pairs and interacts with the hardware". Whether Apple Watch counts as "required hardware" is our reading; filming with a camera is the safe choice either way. Use a real iPhone with an Apple Watch and an account with several weeks of data. Walk through onboarding → Home → Notes, the Recovery page and the Body age page → start a focus session, end it, rate it → Settings → paywall. Upload it as a link-only (unlisted) video and add the link to the notes.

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
    - **Internal (Roger's WHOOP build):** choose the **Longroad Internal** scheme → Product → Archive (Internal configuration = Release + `LONGROAD_WHOOP` + `LONGROAD_FREE`: WHOOP and no purchase since 27 October 2026; since 17 December 2026 also `LONGROAD_MOTION_TEST`, the drawn widget's test widget, which the Beta no longer has; build number `<commit count>.1`, so it never collides with the public build of the same commit) → Distribute App → App Store Connect with **"TestFlight Internal Only"** checked. Apple: for such builds "you can't submit them for external testing or to customers". Never add an Internal build to an App Store version or an external group.
    - **Beta (TestFlight without any purchase; Roger, 27 October 2026):** choose the **Longroad Beta** scheme → Product → Archive (Beta configuration = Release + `LONGROAD_FREE`: the public experience, Apple Watch only, with no trial, price, unlock, restore or StoreKit; build number `<commit count>.2`) → Distribute App → App Store Connect with **"TestFlight Internal Only"** checked, unless Roger wants external testers (then upload it without that box, with `tools/testflight-upload.sh --external`, and add it to an external group, where its first build gets Beta App Review; the steps and texts for a public link are in [public-test.md](public-test.md), a proposal of 25 December 2026). **Never add a Beta or Internal build to an App Store version.**
    - Before submitting a version, check in App Store Connect that its build has no `.1` or `.2` suffix and is not internal-only. On a device, the public build's onboarding offers no WHOOP and Settings has no WHOOP row; the public build has the trial page in onboarding and "Longroad Unlock" in Settings, the Beta has neither.
    - The Mac close-out builds Debug, Release, Internal and Beta with zero warnings (`tools/mac-close-out.sh --with-app`), and the UI tests cover the public and the purchase-free behaviour (`PublicBuildTests`, `-DVPublicBuild YES`; `FreeBuildTests`, `-DVFreeBuild YES`).
    - Device check (plan §5): install the public build over an internal one. Stored WHOOP data and the WHOOP keychain items stay untouched and hidden (the public build does not open them), and the nights come from Apple Watch from then on (recorded as a source switch, as when switching in Settings).

## 9. Pre-submission self-check, 31 October 2026

Checked against the code at `6156a68` and this branch, and against Apple's pages as fetched on 31 October 2026: the App Review Guidelines ("Last Updated: October 16, 2026"); App Store Connect Help, "App information", "Platform version information", "In-App Purchase information" and "Localize app information"; App Review Help, "5.1.1 purpose strings"; "App privacy details"; Bundle Resources, `NSPrivacyAccessedAPIType` and `NSPrivacyAccessedAPITypeReasons`. support.apple.com could not be reached from this environment. Earlier checks of 22 October 2026 are in the [research note](../research/2026-10-22-app-store-review-and-release.md).

Legend: **Fixed**: changed on this branch. **OK**: checked, nothing to change. **Mac**: answered by the next Mac round. **Roger**: needs Roger's call (a recommendation is given; an unanswered item follows it).

**Corrected on 25 December 2026** (UTC) for the clear first minute (D-UI-25). Items that stopped being true carry a line that begins with that date; the original check stays readable above it. The rest was not checked again on that day.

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
  - **25 December 2026:** body age opens at once, as one whole number, "By our formula, your body age is …", with the difference from the person's real age, "Early" beside it until enough data is in, and no range on the screen (Roger, D-UI-25). There is no number without a recent cardio fitness reading (28 days with AgeEngine 3.7.1, 90 with 3.8.0) or with fewer than 7 scored nights. What 1.4.1 asks for is one step away: the page's "How it's figured" begins "A wellness estimate. It doesn't say whether you have a health condition.", and Methods gives the data, the formula, the sources and the uncertainty. The slope's reading is called Recovery, with the states Good, Normal, Low and Very low; the sky's is Energy, High, Medium and Low.
- [x] **OK.** Blood pressure: Longroad neither reads nor measures it. Since 1 November 2026 (Roger's decision 12, F1 of the [wellness wording audit](../research/2026-11-01-wellness-wording-audit.md)) no push relays Apple Watch's hypertension notifications, and since 2 November 2026 (F6 and the hypertension read, AgeEngine 3.7.0) the app no longer requests or reads cuff readings or those notifications: body age uses four signals, and the purpose string, the policy, Methods and the body age page say nothing about blood pressure.
- [x] **Fixed (store text).** Section 3: body age is called "a weekly wellness estimate shown with its likely range"; the strain alert uses the app's own words, "when your nights point to unusual strain", instead of the predictive "often comes before feeling run down" (research note, section 3.2).
  - **25 December 2026:** the store text now says "One number, updated weekly, from our own formula", what the formula compares, and "It is a wellness estimate. It doesn't say whether you have a health condition, and it doesn't predict how long you will live." The strain alert's words are unchanged.
- [ ] **Roger (low).** Methods explains body age as a "risk-equivalent age" built from all-cause mortality hazard ratios, the figure's position uses life expectancy ("microlife", never shown), and Home compares body age with "your peers". That is the methodology disclosure 1.4.1 asks for, not a diagnosis. Recommendation: keep it; it is question 2 for the App Review appointment (research note, section 6.3).
  - **25 December 2026:** Home and the page compare the number with the person's real age, no longer with "your peers". One question more for the appointment, if there is one: is a single whole number on the page enough disclosure when the uncertainty stands only in Methods?

### 9.6 Store text and review notes

- [x] **Fixed.** In-app purchase descriptions: the drafts (about 150 characters) exceeded Apple's 45; new ones of 43 and 42 characters, with the longer text in each purchase's review notes (section 2; `App/StoreKit/Longroad.storekit` matches).
- [x] **Fixed.** The public description had "$12.99"; the English text shows on every storefront without its own localization, so the EU storefronts would show a dollar price (2.3.1(a), "promoting a false price"). It now says "a one-time purchase" (section 3).
- [x] **OK.** Name 25 / 30, subtitle 29 / 30, promotional text 156 / 170, description 2,370 / 4,000, keywords 74 / 100 bytes. No price in the name, subtitle, keywords, promotional text or screenshots (2.3.7; section 4). No WHOOP in any public text. Keywords repeat no word of the name, subtitle or category.
  - **25 December 2026:** promotional text 163 / 170, description 2,817 / 4,000, keywords 90 / 100 bytes; name and subtitle unchanged. The rest of the item still holds for the new text.
- [x] **Fixed.** Description and review notes now follow today's app: the walking watercolor figure, Home's Notes cards, body age veiled, focus sessions with the Live Activity and Dynamic Island, the Home Screen and Lock Screen widgets, three kinds of local notifications, backups, the trial and the unlock; the notes add the check-in (section 5, 3,617 of 4,000 bytes). Rechecked on 1 November 2026 after decision 12 dropped the blood pressure prompt (F1, F2): the app sends exactly the three kinds that onboarding ("Longroad sends only three kinds."), the Settings footer, the description's ALERTS THAT STAY QUIET and the notes' "Notifications, all local" name (strain alerts, now one per red cluster; the Sunday summary; the walk nudge during focus), so none of them changes.
  - **25 December 2026:** both texts rewritten for the clear first minute: the plain names of the readings and the time each covers, body age open, no range, no Notebook; the notes are 3,735 of 4,000 bytes. The three kinds of notification are the same.
- [x] **Roger approved (31 October 2026).** A visible "See an example" option, on the onboarding night-data page and on Home until the first settled picture (also under the lock card when the trial was skipped); the review notes (section 5) describe it.
  - **25 December 2026:** unchanged in the App Store build. The Beta and Internal builds open on the sample day itself instead (plan 3.1), so the review notes for a TestFlight build are different ones ([public-test.md](public-test.md)).
- [ ] **Roger.** The optional notes paragraph that states the unreachable WHOOP code (2.5.19, "Don't include any hidden, dormant, or undocumented features"; plan §3). Recommendation: include it unless the App Review appointment answers the question first; stating it costs one paragraph and leaves nothing undocumented.
- [ ] **owner.** The device line of the notes; the IAP review screenshot (the paywall).

### 9.7 Support URL

- [x] **Fixed.** `docs/privacy-site/support.html`: what Longroad is, contact, a sketch without Apple Watch sleep data, the trial and the one-time unlock, restoring purchases, a new iPhone and backups, deleting data, diagnostics, privacy in short, the wellness note; a short Chinese section. No scripts, tracking or external assets; linked from `index.html`.
  - **25 December 2026:** the page explains the hill, the sky and the person in the app's plain names, says when a body age appears and what a missing one needs, and says that the TestFlight version has nothing to buy. It goes to `Roger1of1/longroad-privacy` with the build that shows these words.
- [ ] **owner.** The policy is up to date there since 25 December 2026; the support page has never been put up. Copy both files into `Roger1of1/longroad-privacy` (the policy again for its link to the support page), replace the two email placeholders, and enter `https://roger1of1.github.io/longroad-privacy/support.html` as the Support URL (section 8, item 2).
- [ ] **Roger.** Apple says the Support URL "must lead to actual contact information (legal address, email address, telephone number), as may be required by local law". For the US an email address is the usual minimum (our reading). For the EU storefronts, a trader's address, phone and email already appear on the product page (section 1); whether to repeat them on the page is Roger's call. Recommendation: email only, unless Roger's trader declaration makes the address public anyway.
- Not linked: Apple's refund page. support.apple.com could not be reached to confirm its current address, so the page says only that Apple handles payments and refunds.

### 9.8 Release harness

- [x] **Fixed.** `tools/check-release-harness.sh` builds and checks Release, Internal and Beta (section 8, item 9); `tools/mac-close-out.sh --with-app` runs it on the round's own builds and reports it in the result commit; `BuildVariantGuardTests` keeps the list equal to project.yml's release-type configurations.
- [ ] **Mac.** The next round with `--with-app` gives the first real result (and settles 9.1's widget point).

## 10. The store build since 28 December 2026, and what must be redone (D-UI-34)

The App Store build is the Beta plus the purchase. Read out of the code; nobody has seen it on a phone yet.

**What it shows now that it did not before:**

- The first launch: a sample day over the whole screen ("One picture of how your body is doing", marked "Sample day", with "Use my data" and "Look around first"), then the Health page and the trial page. The six-page tour, the night-data page and the notifications page are gone from it.
- Home: the coast with the drawn person. A touch on the road, the sky or the person opens its page, one mark opens Details, a small one takes a note. No sentence and no focus button stand on it.
- The Home Screen widget (small, medium): the person who lives there, without a word; he moves, and a touch on him is answered. The three Lock Screen sizes as before.
- After the trial with nothing bought: the notebook's locked page with the lock card, as before; on the Home Screen he sits and waits.
- About 94 MB more on the phone (about 75 MB zipped).

**Screenshots to redo** (section 4; `UITests/Support/StoreScreenshots.swift`):

- [ ] Every stop launches DEBUG's classic Home: add `LaunchScenario.sceneHomeArguments` to `StoreScreenshots.scenario(for:language:)` and give 01, 02, 03 and 06 anchors that stand on the scene Home.
- [ ] 01 and 02: Home on the coast. 03: Details in the place of Notes. 04 and 05: the same pages, now with the coast at their head. 06: the session on the scene Home. 07: the first launch's sample day in the place of the tour. 08 stays.
- [ ] One more, by hand on a phone, and it may well be the first: the living widget on a Home Screen.
- [ ] The two purchases' review screenshot: with the three-tier paywall.

**Sentences to redo:**

- [ ] Subtitle, "Your day, drawn as a hillside": he walks along a coast now. Proposed in section 3: "Your body today in one picture". **owner**
- [ ] Description: "Tap Notes for the numbers behind it" (touch the road, the sky or the person; Details has all of them); "One sentence says what to do with the day" (it is Details' title, not on the picture); "Start a reading or work session from Home" (the last row of Details, or Shortcuts); "widgets put your picture on your Home Screen" (the person lives there, moves and answers a touch: this may be said now, and it is the best thing there is to say); "the hill is a dashed line" (the road is pale and dashed).
- [ ] Review notes: "Tap Notes under the picture"; the whole paragraph "WITHOUT APPLE WATCH SLEEP HISTORY" (the first screen is the sample day; "Look around first" keeps it on Home and asks for nothing; Settings > How it works opens it again; "See an example" is gone); "Focus session (button on Home)"; "How do you feel? (Home)" (the small mark on Home, and Details); "Widgets" (the person on the Home Screen moves with the system's own timer text, and a touch on him is an App Intent).
- [ ] In the app, with the three-tier paywall: seven English sentences of the purchase say "hillside" (`locked.message.refunded`, `.trialAvailable`, `.trialEnded`, `paywall.included.scene`, `paywall.terms.afterTrial`, `paywall.terms.stops`, `settings.unlock.paused`; the Chinese says 画面). They are not false, the road is still a hill, but they read as the old picture. The purchase's own review notes (section 2) say it too.

**Rights, before the first submission** (new for this build, because it now carries both):

- [ ] The person's drawings are AI-made: the legal review that `Widget/DrawnFigure/PROVENANCE.md` ("Rights") asks for before they ship in a Release build. It is about the image services' terms; the illustrator's consent is settled. **owner**
- [x] The timer-font technique's MIT notice is in every build (`WidgetAnimation-MIT.txt` in the widget's bundle, asked for by the release harness).
- [ ] The coast: which tool made the bay, under what terms, and how the dunes, the sand and the grass were made are not on record (`tools/coast/source/PROVENANCE.md`). Write them down. **owner**

**If App Review objects to how the widget moves:** a build with `LONGROAD_STILL_WIDGET` on Release's line and on Beta's ([widget-animation.md](../handoffs/widget-animation.md), "A build whose widget does not move").
