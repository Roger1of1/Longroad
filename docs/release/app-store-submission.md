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

## 2. App 内购买（阶段 5 计划第 5 节，商品号不能改）

| Product ID | 类型 | 价格 | 显示名（en-US） | 说明（en-US，审核也看） |
|---|---|---|---|---|
| `com.longroad.app.unlock` | Non-Consumable | $12.99 | Unlock Longroad | One-time purchase that keeps every feature running: nightly data sync, the daily analysis, hillside and widget updates, alerts, and focus sessions. Not a subscription. |
| `com.longroad.app.trial14` | Non-Consumable | Free | 14-day Trial | Try every feature free for 14 days. No payment information needed and no automatic charge. After the trial, unlock once for $12.99 to keep going. |

The trial's display name follows guideline 3.1.1's naming convention, "XX-day Trial." (proposed instead of "14-Day Free Trial" on 22 October 2026; how strictly reviewers apply it is not public, and the rename costs nothing). Roger confirmed it on 23 October 2026 (plan §7, item 9). The product ID does not change. `App/StoreKit/Longroad.storekit`, `App/Debug/UITest/ScriptedPurchaseStore.swift`, the test fixtures in `Tests/AppCoreTests` and `Tests/AppPresentationTests`, and the comment in `Sources/AppCore/Entitlement/EntitlementProduct.swift` now say "14-day Trial". **owner**: use the same display name in App Store Connect.

**owner**：付费开发者账号、付费 app 协议与税务银行、两件商品的审核截图（付费墙那一屏即可）、家庭共享关。

## 3. 商店页文案（en-US）

**Apple-Watch-only first release:** the public build hides WHOOP, so its promotional text and description must name Apple Watch only. Guideline 2.3.1(a): "promoting content or services that it does not actually offer" is grounds for removal from the App Store and termination of the developer account. Paste the **public** text right below. The "WHOOP or Apple Watch" wording after it applies to a later WHOOP release.

**Public promotional text** (Apple-Watch-only first release; 156 characters):

> A quiet hillside that shows how much your body has in reserve today, built from the data your Apple Watch already collects. Everything stays on your iPhone.

**Public description** (Apple-Watch-only first release; the same as the later description below except the first HOW IT WORKS bullet):

> Longroad turns your nightly recovery data into one calm picture. Each morning the hill you walk on changes: a gentle slope when you have plenty in reserve, a steeper climb when your body is asking for an easier day. The sky shows how your energy is likely to move over the next few hours.
>
> HOW IT WORKS
> • Made for Apple Watch. Wear it to sleep and Longroad reads your overnight heart rate, heart rate variability, respiratory rate and wrist temperature from Apple Health.
> • Builds your own baseline. For the first few weeks the figure is drawn as a sketch while Longroad learns what is normal for you, then the slope follows your own range, not a population average. Body age starts as an early estimate and firms up as data comes in.
> • Shows the numbers behind the picture. The picture itself has no numbers; beside it, each part has a readout that opens into a plain-language page. Your body age stays hidden until you tap to show it.
>
> FOCUS SESSIONS
> • Tap Start focus to begin a reading or work session with built-in walk breaks. If Longroad sees you're already exercising, it starts an exercise session instead.
> • A Live Activity and widgets keep the session on your Lock Screen and Home Screen.
> • An optional personal experiment varies the length of your walk breaks to learn what actually helps you, and reports what it finds on the Methods page.
>
> ALERTS THAT STAY QUIET
> • A rare heads-up when your overnight signals shift together in a way that often comes before feeling run down.
> • A short weekly summary on Sunday evening.
>
> PRIVATE BY DESIGN
> • No account, no server. Everything is calculated and stored on your iPhone.
> • Export an encrypted backup or delete all data from Settings at any time.
>
> PRICING
> • Free to download with a 14-day free trial. No payment information needed to start, and no automatic charge.
> • After the trial, unlock once for $12.99. Not a subscription.
>
> Longroad is a general wellness app. It is not a medical device and does not diagnose, treat or prevent any condition. Talk to a doctor about any health concern.

The rest of this section is the text for a later WHOOP release.

**宣传文本**（170 字以内，可随时改、不需审核）：

> A quiet hillside that shows how much your body has in reserve today, built from the data your WHOOP or Apple Watch already collects. Everything stays on your iPhone.

**描述**（4000 字以内）：

> Longroad turns your nightly recovery data into one calm picture. Each morning the hill you walk on changes: a gentle slope when you have plenty in reserve, a steeper climb when your body is asking for an easier day. The sky shows how your energy is likely to move over the next few hours.
>
> HOW IT WORKS
> • Works with WHOOP, or with Apple Watch alone. If you wear Apple Watch to sleep, Longroad reads your overnight heart rate, heart rate variability, respiratory rate and wrist temperature from Apple Health.
> • Builds your own baseline. For the first few weeks the figure is drawn as a sketch while Longroad learns what is normal for you, then the slope follows your own range, not a population average. Body age starts as an early estimate and firms up as data comes in.
> • Shows the numbers behind the picture. The picture itself has no numbers; beside it, each part has a readout that opens into a plain-language page. Your body age stays hidden until you tap to show it.
>
> FOCUS SESSIONS
> • Tap Start focus to begin a reading or work session with built-in walk breaks. If Longroad sees you're already exercising, it starts an exercise session instead.
> • A Live Activity and widgets keep the session on your Lock Screen and Home Screen.
> • An optional personal experiment varies the length of your walk breaks to learn what actually helps you, and reports what it finds on the Methods page.
>
> ALERTS THAT STAY QUIET
> • A rare heads-up when your overnight signals shift together in a way that often comes before feeling run down.
> • A short weekly summary on Sunday evening.
>
> PRIVATE BY DESIGN
> • No account, no server. Everything is calculated and stored on your iPhone.
> • Export an encrypted backup or delete all data from Settings at any time.
>
> PRICING
> • Free to download with a 14-day free trial. No payment information needed to start, and no automatic charge.
> • After the trial, unlock once for $12.99. Not a subscription.
>
> Longroad is a general wellness app. It is not a medical device and does not diagnose, treat or prevent any condition. Talk to a doctor about any health concern.

**关键词**（100 字符以内，逗号分隔、不加空格；不用别家商标——指南 2.3.7，所以不写 WHOOP）：

> `recovery,hrv,heart rate variability,resting,sleep,apple watch,focus,widget`

(74 characters. Changed 22 October 2026. Apple: "Don't repeat any words … included in your app name, subtitle, or category." So "readiness", already in the app name, is gone, and "resting heart rate" became "resting" because "heart rate" is already in the list. 26 characters are free.)

**owner**：Support URL（可以是一页联系方式）、Marketing URL（可空）、**Privacy Policy URL**——把 `docs/privacy-policy.md` 托管成公开网页，同一网址填进 `AppCoreConstants.Links.privacyPolicy`（T7 定义为 `String?`，填了 app 内隐私政策页底部就多一个外链）。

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

**Apple-Watch-only first release:** the public notes drop the WHOOP sentences of the second paragraph and say that night data comes from Apple Watch. Apple warns that "Incomplete submissions will be rejected", so the notes also cover the devices tested, external services and regional differences. Roger decided on 23 October 2026: review notes only, **no demo video** (plan §7, item 3). Paste these **public notes**:

> Longroad has no account or sign-in. All analysis runs on the device; there is no server.
>
> Night data comes from Apple Watch, read from Apple Health on the iPhone. Apple Health access is required for the analysis; on a device without Apple Watch sleep history the app shows its example scenes during onboarding and then a first-run message on Home ("Your first hillside arrives after tomorrow morning's data"). Settings, the Methods page and the paywall can be reviewed without that history.
>
> In-app purchases: a free 14-day trial (non-consumable, $0, "14-day Trial") and a one-time unlock ($12.99, non-consumable). Before the trial starts, the paywall shows the trial length, what stops when it ends, the one-time price from the App Store, and that no payment information is needed and nothing is charged automatically. Restore purchases is on the paywall, on the locked screen and in Settings.
>
> Devices and OS versions tested: <iPhone model, iOS version; Apple Watch model, watchOS version>.
>
> External services and platforms: none outside Apple. There is no server and no third-party SDK; the app reads Apple Health on the device and sells through App Store in-app purchases.
>
> Regional differences: none. The app works the same in every region.
>
> Longroad is a general wellness app and makes no medical claims.

The notes below are for a later WHOOP release (its demo-video line is not planned for the first release):

> Longroad has no account or sign-in. All analysis runs on the device; there is no server.
>
> Night data can come from WHOOP or from Apple Watch alone. WHOOP is optional: on the onboarding page "Where your night data comes from", tap "Use Apple Watch at night instead" to continue without a WHOOP account. Apple Health access is required for the analysis; on a device without Apple Watch history the app shows its example scenes and then a first-run message ("Your first hillside arrives after tomorrow morning's data").
>
> In-app purchases: a free 14-day trial (non-consumable, $0) and a one-time unlock ($12.99, non-consumable). Before the trial starts, the paywall shows the trial length, what stops when it ends, the one-time price from the App Store, and that no payment information is needed and nothing is charged automatically. Restore purchases is on the paywall, on the locked screen and in Settings.
>
> A short demo video showing a full day with real data: <link>
>
> Devices and OS versions tested: <iPhone model, iOS version; Apple Watch model, watchOS version>.
>
> External services and platforms: none outside Apple. There is no server and no third-party SDK; the app reads Apple Health on the device and sells through App Store in-app purchases.
>
> Regional differences: none. The app works the same in every region.
>
> Longroad is a general wellness app and makes no medical claims.

**owner**: fill in the devices and OS versions, and confirm the regional line. A later WHOOP release adds "WHOOP API (optional night-data source)" to the external services.

**owner** (a later release only; not for the first release, plan §7 item 3): record the demo video with a camera, not as a screen recording. Apple asks apps with required hardware for "a video (not a screen recording) that shows your app running on a physical Apple device as it pairs and interacts with the hardware". Whether Apple Watch counts as "required hardware" is our reading; filming with a camera is the safe choice either way. Use a real iPhone with an Apple Watch and an account with several weeks of data. Walk through onboarding → Home → a readout's detail page (tap "Tap to show" for body age first) → "Start focus", end the session, rate it → Settings → paywall. Upload it as a link-only (unlisted) video and put the link in `<link>` above.

## 6. App 隐私（营养标签）

- **Data Not Collected**：开发者不收集任何数据——没有服务器、没有分析 SDK、没有广告、不跟踪（`PrivacyInfo.xcprivacy`：`NSPrivacyTracking = false`、`NSPrivacyCollectedDataTypes` 为空）。
  不接第三方 SDK 是 owner 的裁定（2026-10-08），由 `ThirdPartyDependencyGuardTests` 守着：加依赖会让测试变红，要先改测试并写明理由。
- 购买由 Apple 处理，app 只在本机核对 Apple 签名的交易记录，不算开发者收集。
- 「分享诊断」是本人在分享面板里自己发出去的脱敏文本，不自动上传，不算收集。
- HealthKit：只读、只在本机用、不用于广告与数据挖掘（指南 5.1.3）；隐私政策里写明。

## 7. 出口合规（Export Compliance）

- app 用了加密：HTTPS（系统）与加密备份（CryptoKit 的标准算法，数据只在本人手里）。按 Apple 的问卷，这类「只用系统提供的标准加密保护用户自己的数据」通常属于豁免。
- **Decided (Roger, 27 October 2026, "加"):** exempt. `App/Info.plist` declares `ITSAppUsesNonExemptEncryption = NO`, so App Store Connect no longer asks on each upload; `XcodeCatalogTests` keeps the key. For 1.0.0 (872), uploaded before the key, the answer in App Store Connect is "None of the algorithms mentioned above" (the app only uses the operating system's encryption).

## 8. 上架前的人工清单（owner）

1. 画师的画接进来（替换占位渲染器），用成品截图。
2. 托管隐私政策网页，填 Privacy Policy URL 与 `AppCoreConstants.Links.privacyPolicy`。
3. 签付费 app 协议、税务、银行；建两件内购商品。
4. Xcode 自动签名登记 App ID、App Group `group.com.longroad.app`、HealthKit（含后台送达）、时效性通知、App Group 三项能力（没有推送服务）。
5. WHOOP (B4): **written permission obtained** (owner, 7 October 2026); the written reply is on file. **Apple-Watch-only first release:** the public build hides WHOOP, so nothing is attached. If WHOOP is ever in a public build (a later WHOOP release), attach the permission at submission in the App Review Information section, not only when asked: Apple lists "Trademark or rights documentation" and says to "attach everything … before you submit" (guidelines 5.2.1 for the WHOOP name, 5.2.2 for API use). The complete-review page asks for the documents up front, even though 5.2.2 itself says "Authorization must be provided upon request". Check that the permission also covers naming WHOOP on the store page.
6. TestFlight 内测：按 `docs/field-validation.md` 的实机清单走一遍（StoreKit 沙盒试用 → 到期 → 解锁 → 恢复、Live Activity 自评按钮、按 app 设语言、VoiceOver）。
   - The purchase steps need a build with the purchase (scheme `Longroad`, Release); the Beta and Internal builds have none (item 14).
   - In-app purchases in TestFlight are not charged: TestFlight apps "automatically operate in a sandbox environment", and WWDC23 (session 10142) says "you won't be charged for testing in-app purchases… through TestFlight".
7. Fill in the review notes (section 5, public notes; no demo video for the first release, plan §7 item 3).
8. 实机第 52 项（血压与血压提示的授权页）在 iOS 26.2 以上真机上首装、从上一版升级各走一遍不崩——上架前必过（`docs/field-validation.md` 第 52 项）。
9. 归档前跑 `tools/check-release-harness.sh`：Release 构建里找不到 `DVUITest` / `UITestComposition` / `ScriptedPurchaseStore` / `UITestReadouts` / `DVPublicBuild` / `DVFreeBuild`。
10. Before the first submission, answer the gates App Store Connect asks for (section 1): age rating, regulated medical device status (No), EU DSA trader status, and the account type that sets the seller name.
11. Mac and Apple Vision Pro: turn off availability (the sure route). Adding `UIRequiredDeviceCapabilities` = `healthkit` is an extra guard; Apple does not say it keeps the app off Mac or Vision Pro (section 1).
12. Countries or regions: set the chosen list before release; China mainland only after the ICP question is answered (section 1).
13. SDK deadline: from April 2027, uploads must be built with the iOS 27 SDK (Apple News, 9 September 2026), so any build uploaded from then on needs Xcode 27 ([upgrade steps](xcode27-upgrade-and-energy.md)). Apple does not say whether an approved build made with an older SDK can still be released after that date.
14. **Archive the right variant** (public release scope, plan §3; `project.yml`; `docs/architecture.md` section 2). The version, `1.0.0`, comes from `VERSION` through `tools/generate-project.sh`; the build number is the commit count.
    - **Public (App Store; the only build that goes to App Review or to external TestFlight testers):** run `tools/generate-project.sh`, then choose the **Longroad** scheme → Product → Archive (Release configuration, no `LONGROAD_WHOOP`) → Distribute App → App Store Connect.
    - **Internal (Roger's WHOOP build):** choose the **Longroad Internal** scheme → Product → Archive (Internal configuration = Release + `LONGROAD_WHOOP` + `LONGROAD_FREE`: WHOOP and no purchase since 27 October 2026; build number `<commit count>.1`, so it never collides with the public build of the same commit) → Distribute App → App Store Connect with **"TestFlight Internal Only"** checked. Apple: for such builds "you can't submit them for external testing or to customers". Never add an Internal build to an App Store version or an external group.
    - **Beta (TestFlight without any purchase; Roger, 27 October 2026):** choose the **Longroad Beta** scheme → Product → Archive (Beta configuration = Release + `LONGROAD_FREE`: the public experience, Apple Watch only, with no trial, price, unlock, restore or StoreKit; build number `<commit count>.2`) → Distribute App → App Store Connect with **"TestFlight Internal Only"** checked, unless Roger later wants external testers (then upload it without that box and add it to an external group, where its first build gets Beta App Review). **Never add a Beta or Internal build to an App Store version.**
    - Before submitting a version, check in App Store Connect that its build has no `.1` or `.2` suffix and is not internal-only. On a device, the public build's onboarding offers no WHOOP and Settings has no WHOOP row; the public build has the trial page in onboarding and "Longroad Unlock" in Settings, the Beta has neither.
    - The Mac close-out builds Debug, Release, Internal and Beta with zero warnings (`tools/mac-close-out.sh --with-app`), and the UI tests cover the public and the purchase-free behaviour (`PublicBuildTests`, `-DVPublicBuild YES`; `FreeBuildTests`, `-DVFreeBuild YES`).
    - Device check (plan §5): install the public build over an internal one. Stored WHOOP data and the WHOOP keychain items stay untouched and hidden (the public build does not open them), and the nights come from Apple Watch from then on (recorded as a source switch, as when switching in Settings).
