# App Store 提交材料（草稿，2026-10-09）

> 给 owner 填 App Store Connect 用。英文是商店页正文（美区，en-US），中文是说明。
> 凡是写着 **owner** 的是人工项（要你的账号、你的判断或你的手）；其余照抄即可，改了文案只改这里。
> 依据：规格（第 2、3、10、11 节）、阶段 5 计划第 5 节（内购商品）、阶段 6 计划附录 C（Apple Watch 单持，Q4 作废）、`App/Info.plist`、`App/PrivacyInfo.xcprivacy`、
> `docs/privacy-policy.md`（与 app 内隐私政策页同一份正文）。

## 1. 基本信息

| 项 | 值 | 备注 |
|---|---|---|
| App 名称（30 字以内） | Longroad: Daily Readiness | 已过商标与重名筛查（R-P6-33） |
| 副标题（30 字以内） | Your day, drawn as a hillside | 29 个字符 |
| Bundle ID | `com.longroad.app` | widget `com.longroad.app.widget` |
| SKU | `longroad-ios` | 自定，只给你自己看 |
| 主类别 / 次类别 | Health & Fitness / Productivity | 次类别可选 |
| 年龄分级问卷 | 全部「None / No」→ 4+ | 没有医疗或治疗信息（第 1.4.1 条口径：一般健康用途，不诊断） |
| 内容版权 | 自有；美术由画师交付、署名在「关于」（D-UI-3） | **owner**：画师的版权转让或授权书要先签 |
| 语言 | English（主）、简体中文 | 与 app 内一致 |
| 价格 | 免费下载 + App 内购买 | 见第 2 节 |

## 2. App 内购买（阶段 5 计划第 5 节，商品号不能改）

| Product ID | 类型 | 价格 | 显示名（en-US） | 说明（en-US，审核也看） |
|---|---|---|---|---|
| `com.longroad.app.unlock` | Non-Consumable | $8.99 | Unlock Longroad | One-time purchase that keeps every feature running: nightly data sync, the daily analysis, hillside and widget updates, alerts, and focus sessions. Not a subscription. |
| `com.longroad.app.trial14` | Non-Consumable | Free | 14-Day Free Trial | Try every feature free for 14 days. No payment information needed and no automatic charge. After the trial, unlock once for $8.99 to keep going. |

**owner**：付费开发者账号、付费 app 协议与税务银行、两件商品的审核截图（付费墙那一屏即可）、家庭共享关。

## 3. 商店页文案（en-US）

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
> • After the trial, unlock once for $8.99. Not a subscription.
>
> Longroad is a general wellness app. It is not a medical device and does not diagnose, treat or prevent any condition. Talk to a doctor about any health concern.

**关键词**（100 字符以内，逗号分隔、不加空格；不用别家商标——指南 2.3.7，所以不写 WHOOP）：

> `readiness,recovery,hrv,heart rate variability,sleep,apple watch,focus,widget,resting heart rate`

（95 个字符。）

**owner**：Support URL（可以是一页联系方式）、Marketing URL（可空）、**Privacy Policy URL**——把 `docs/privacy-policy.md` 托管成公开网页，同一网址填进 `AppCoreConstants.Links.privacyPolicy`（T7 定义为 `String?`，填了 app 内隐私政策页底部就多一个外链）。

## 4. 截图

- 必交：6.9 英寸（1320 × 2868，iPhone 17 Pro Max 模拟器），最多 10 张；6.5 英寸可由系统按 6.9 缩放。
- 素材：阶段 6 T13 的截图巡览（`ScreenshotTourTests`）在模拟器上跑出每一屏 × 中英文 × 深浅色；挑引导第一页、首页（缓坡晴 / 陡坡雨）、一个详情页、专注 Live Activity、组件、方法页、付费墙（Field Notebook 起巡览的站名是 `home`、`home-steepRain`、`detail-*`）。
- **owner**：最终美术到位前用占位画面截图会被认为「未完成」——上架截图要等画师的画接进来（D-UI-2、D-UI-3）。

## 5. 审核备注（App Review Information → Notes，英文）

> Longroad has no account or sign-in. All analysis runs on the device; there is no server.
>
> Night data can come from WHOOP or from Apple Watch alone. WHOOP is optional: on the onboarding page "Where your night data comes from", tap "Use Apple Watch at night instead" to continue without a WHOOP account. Apple Health access is required for the analysis; on a device without Apple Watch history the app shows its example scenes and then a first-run message ("Your first hillside arrives after tomorrow morning's data").
>
> In-app purchases: a free 14-day trial (non-consumable, $0) and a one-time unlock ($8.99, non-consumable). Before the trial starts, the paywall shows the trial length, what stops when it ends, the one-time price from the App Store, and that no payment information is needed and nothing is charged automatically. Restore purchases is on the paywall, on the locked screen and in Settings.
>
> A short demo video showing a full day with real data: <link>
>
> Longroad is a general wellness app and makes no medical claims.

**owner**：录一段演示视频（真机、有几周数据的账号，走一遍：引导 → 首页 → 点开一条读数的详情页（身体年龄先点「Tap to show」）→ 按「Start focus」开一次专注、结束、自评 → 设置 → 付费墙），上传成不公开链接填进上面的 `<link>`。

## 6. App 隐私（营养标签）

- **Data Not Collected**：开发者不收集任何数据——没有服务器、没有分析 SDK、没有广告、不跟踪（`PrivacyInfo.xcprivacy`：`NSPrivacyTracking = false`、`NSPrivacyCollectedDataTypes` 为空）。
  不接第三方 SDK 是 owner 的裁定（2026-10-08），由 `ThirdPartyDependencyGuardTests` 守着：加依赖会让测试变红，要先改测试并写明理由。
- 购买由 Apple 处理，app 只在本机核对 Apple 签名的交易记录，不算开发者收集。
- 「分享诊断」是本人在分享面板里自己发出去的脱敏文本，不自动上传，不算收集。
- HealthKit：只读、只在本机用、不用于广告与数据挖掘（指南 5.1.3）；隐私政策里写明。

## 7. 出口合规（Export Compliance）

- app 用了加密：HTTPS（系统）与加密备份（CryptoKit 的标准算法，数据只在本人手里）。按 Apple 的问卷，这类「只用系统提供的标准加密保护用户自己的数据」通常属于豁免。
- **owner 定**：若同意豁免，在 `App/Info.plist` 加 `ITSAppUsesNonExemptEncryption = NO`（之后每次上传不再问）；拿不准就按问卷逐题答，必要时咨询。

## 8. 上架前的人工清单（owner）

1. 画师的画接进来（替换占位渲染器），用成品截图。
2. 托管隐私政策网页，填 Privacy Policy URL 与 `AppCoreConstants.Links.privacyPolicy`。
3. 签付费 app 协议、税务、银行；建两件内购商品。
4. Xcode 自动签名登记 App ID、App Group `group.com.longroad.app`、HealthKit（含后台送达）、时效性通知、App Group 三项能力（没有推送服务）。
5. WHOOP（B4）：**已取得书面许可**（owner 2026-10-07）。书面答复存档；审核若问到 WHOOP API 的使用授权（指南 5.1.2 / 5.2.2），在审核备注或回复里附上。
6. TestFlight 内测：按 `docs/field-validation.md` 的实机清单走一遍（StoreKit 沙盒试用 → 到期 → 解锁 → 恢复、Live Activity 自评按钮、按 app 设语言、VoiceOver）。
7. 录演示视频，填审核备注。
8. 实机第 52 项（血压与血压提示的授权页）在 iOS 26.2 以上真机上首装、从上一版升级各走一遍不崩——上架前必过（`docs/field-validation.md` 第 52 项）。
9. 归档前跑 `tools/check-release-harness.sh`：Release 构建里找不到 `DVUITest` / `UITestComposition` / `ScriptedPurchaseStore` / `UITestReadouts`。
