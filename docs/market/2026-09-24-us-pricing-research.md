# 美国市场与同类 app 定价调研（2026-09-24）

> **2026-09-25 注**：产品改名 **Longroad**，App Store 名「Longroad: Daily Readiness」（阶段 6 计划裁定 R-P6-33，已过商标与 App Store 重名筛查）；应用内购买商品号改为 `com.longroad.app.unlock` / `com.longroad.app.trial14`。本调研的结论不受影响。

目的：给「美国 App Store、一次性买断 5.99 美元、免费下载 + 一次性解锁 + 14 天试用」的定价与上架路线提供依据。
方法：同类价格一律读美区 App Store 页面（2026-09-24 当天核对）；市场数字标明来源与可信度（H 一手 / M 可靠二手 / L 推算或假设）。

## 1. 结论

1. **价格**：同类以订阅为主。恢复 / 准备度类年费中位 **$39.99**；订阅 app 里的终身版中位 **$59.99**；纯买断 app 中位 **$8.99**（AutoSleep $8.99 为美区健康健身榜第 1）。$5.99 与 Streaks 同价，处在买断价的低端。数据支持 $7.99–$9.99；但总收入主要受触达与 WHOOP 审批限制，几美元的差别影响小。
2. **空位**：没有任何美区 app 在「无账号、无服务器、数据只在本机」的前提下直接读 WHOOP 的 HRV / Recovery。直接读 WHOOP 的（Vora、Lifestack、Miora、Gyroscope、Guava）都要账号和服务器；其余只经苹果健康，拿不到 HRV。
3. **苹果健康路线走不通**：WHOOP 官方支持页说不向苹果健康导出 HRV（理由是 SDNN 与 RMSSD 口径不同），Recovery、Strain、睡眠表现也不导出。iOS 27 起 HealthKit 已有 `heartRateVariabilityRMSSD`，但没有证据表明 WHOOP 开始写它。**待装机后在真机上核对。**
4. **WHOOP 审批是最大瓶颈**：超过 10 名成员需审批，无公开时限；2026 年官方论坛多条独立开发者帖子提交后数周到两个多月无回音；获批的公开例子都是大公司（TrainingPeaks、Cronometer、Peloton、聚合平台）。WHOOP 2026 年 3 月起诉 Bevel。新版 API 条款 2026-10-06 生效。
5. **平台挤压**：Apple Watch Series 12 / Ultra 4 自带 Readiness（0–10 分）；Health Age 2026 年内上线、覆盖所有 Apple Watch（需 Apple Intelligence iPhone）。WHOOP Peak 有 WHOOP Age、Stress Monitor、Journal 行为影响（与个人实验重叠最大）。差异化要落在：两表融合、老款手表也可用、严谨的个人随机化实验、一眼看懂的小组件。

## 2. 同类 app 美区价格

### 2.1 Apple Watch 恢复 / 准备度类

| App | 模式 | 价格 | 评分 | WHOOP 数据 |
|---|---|---|---|---|
| Athlytic | 免费 + 订阅 | $4.99/月，$29.99/年；7 天试用 | 4.8（11K） | 只经苹果健康 |
| Bevel | 免费 + 订阅 + AI 点数包 | $14.99/月，$99.99/年 | 4.8（16K） | 无；WHOOP 2026-03 起诉 Bevel |
| Training Today | 免费 + 订阅 + 终身 | $2.95/月，$29.99/年，终身 $59.99 | 4.6（2.6K） | 无 |
| Gentler Streak | 免费 + 订阅 + 终身 | $8.99/月，$39.99/年，终身 $59.99 起 | 4.7（8.8K） | 未提及 |
| HRV4Training | 付费下载 | $9.99 | 3.6（287） | 无 |
| Elite HRV | 免费 + 一次性 | $4.99 | 4.7（6.9K） | 未提及 |
| Welltory | 免费 + 订阅 + 终身 | $99.99–$119.99/年，终身 $299.99 | 4.7（133K） | 苹果健康或 WHOOP 蓝牙心率广播 |
| Heart Analyzer | 免费 + 订阅 + 终身 | $3.99/月，$19.99/年，终身 $49.99 | 4.7（22K） | 无 |
| SleepWatch | 免费 + 订阅 | $4.99/月或 $39.99/年 | 4.7（328K） | 无 |
| RISE | 免费 + 订阅 | $69.99/年 | 4.7（70K） | 无 |
| Stress Monitor for Watch | 免费 + 订阅 | $14.99/月，$79.99/年 | 4.5（9.1K） | 无 |
| **Body Vitals**（最像我们） | 免费档 + 订阅 + 终身 | $69.99/年，终身 $99.99；小组件与准备度免费 | 3.7（9） | 只经苹果健康 |
| Ready | 订阅 + 终身 | $19.99/年，终身 $29.99 | — | 苹果健康 |
| Woah | 订阅 | $49.99/年 | 5.0（1） | 苹果健康 |
| Apple Readiness | 系统自带 | 免费，仅 Series 12 / Ultra 4 | — | — |

### 2.2 WHOOP 伴侣与多设备聚合

| App | 怎么拿 WHOOP 数据 | 价格 |
|---|---|---|
| WHOOP 官方 | 原生 | 免费（会员在 App Store 外购买） |
| Vora | 直连（测试版，限量）或苹果健康 | $12.99/月，$89.99/年 |
| Lifestack | 直连 | $35–$50/年，需订阅 |
| Miora | 直连 | $14/月，$99/年 |
| Gyroscope | 直连 | 多档，$9–$299 |
| Guava | 直连 | 免费 |
| Exist | 无 WHOOP 集成 | $8.49/月 |

美区没有专门的「WHOOP 小组件」类 app。

### 2.3 生物年龄 / 长寿类

HUMANITY（多档订阅）、SuperAge（$49.99/年）、Nuvo（$24.99/年）、Health Hive（$19.99/年）、LongevLab（一次性 $3.99–$17.99）；Bevel、Vora、StressWatch 也带生物年龄。免费重叠：Apple Health Age（年内上线）、WHOOP Peak 的 WHOOP Age。

### 2.4 一次性买断基准

| App | 价格 | 评分 / 榜单 |
|---|---|---|
| AutoSleep | $8.99，无订阅 | 4.7（62K），健康健身榜 #1 |
| HeartWatch | $8.99 | 4.7（14K），#3 |
| Streaks | $5.99 | 4.8（27K），#2 |
| WorkOutDoors | $8.99 | 4.7（1.7K），#4 |
| HealthFit | $6.99 | 4.6（902），#7 |
| Zones PRO | 解锁 $7.99 | 4.8（19K） |

### 2.5 硬件会员参照

WHOOP One $199/年、Peak $239/年、Life $359/年；Oura $5.99/月或 $69.99/年；Apple Fitness+ $9.99/月或 $79.99/年；Ultrahuman 无订阅。

## 3. 市场规模（假设为主，逐步标注）

| 步骤 | 低 | 基准 | 高 | 依据 |
|---|---|---|---|---|
| 美国 WHOOP 会员 | 125 万 | 130 万 | 140 万 | 全球 300 万+（2026-07 公司口径）× 美国约 42%（「58% 在美国以外」）；推算，L–M |
| 其中也戴 Apple Watch | 15% | 30% | 45% | **无公开数据，纯假设**；参照 Pew：37% 美国成年人有智能手表 |
| 双持人数 | 约 19 万 | 约 39 万 | 约 63 万 | 相乘 |
| 终身购买渗透率 | 0.5% | 2% | 5% | 假设；参照 RevenueCat 健康健身下载转付费中位 2.9% |
| 买家 | 约 950 | 约 7,800 | 约 31,500 | 相乘 |
| $5.99 累计到手（每份约 $5.09） | 约 $4.8K | 约 $40K | 约 $160K | 累计，不是每年 |

其他基准（RevenueCat 2026，健康健身）：下载转试用 6.9%；下载转付费 2.9%（前四分位 > 6.2%）；试用转付费 37.7%；年订阅首次续订中位 25%；退款率 4.71% 为各类最高。硬付费墙 35 天转付费 10.7%，免费增值 2.1%（全类别）。

## 4. WHOOP API 条款要点（页面标注生效日 2026-10-06）

- 禁止用 API 材料「直接或间接与 WHOOP 竞争」；禁止「功能与任何 API 实质相同」的 app。
- 缓存不得超过 cache header 允许的时长；终止时删除全部缓存与存储内容。**我们本地长期保存原始 WHOOP 数据，上线前要改架构或取得书面许可。**
- 可以对「WHOOP 平台不提供的功能」收费；不得转售访问。
- 不得用 WHOOP 数据训练 LLM；不得作医疗器械用途；商标须书面许可，遵守品牌与设计规范。
- WHOOP 可随时终止；API「目前」免费；默认限额 100 次/分钟、10,000 次/天，可申请提高。
- 审批：测试过至少一名成员、隐私政策 URL、品牌合规后在后台提交；无公开时限。

## 5. 待真机核对

1. WHOOP 写进苹果健康的项目（HRV 是否仍不导出；睡眠是否带分期；iOS 27 的 RMSSD 类型）。
2. 2026-10-06 新条款与旧版的差异。

## 来源

- 美区 App Store 页面：各 app 的 `apps.apple.com/us/app/...`，2026-09-24 核对。
- WHOOP：[会员定价](https://support.whoop.com/s/article/Membership-Pricing?language=en_US)、[苹果健康集成](https://support.whoop.com/s/article/Apple-Health-Integration?language=en_US)、[API 条款](https://developer.whoop.com/api-terms-of-use/)、[App 审批](https://developer.whoop.com/docs/developing/app-approval/)、[限额](https://developer.whoop.com/docs/developing/rate-limiting/)、[API 更新日志](https://developer.whoop.com/docs/api-changelog/)、[300 万会员新闻稿](https://www.businesswire.com/news/home/20260708877245/en/WHOOP-Names-Dirk-Jan-DJ-van-Hameren-Chief-Marketing-Officer-as-Member-Base-Surpasses-3-Million)、[Series G（TechCrunch）](https://techcrunch.com/2026/03/31/whoop-valuation-10b-series-g-fundraise/)。
- WHOOP 不导出 HRV：[Sensai 汇总，2026-08-11](https://www.sensai.fit/blog/wearable-apple-health-integration-what-syncs-oura-whoop-garmin)（引 WHOOP 支持页）；HealthKit RMSSD 类型：[Apple 文档](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/heartratevariabilityrmssd)。
- 审批积压：WHOOP 官方论坛帖（[6 周无更新](https://www.community.whoop.com/t/6weeks-and-no-update-for-whoop-api-app-s-approval-request/14588)、[64 天无回音](https://www.community.whoop.com/t/app-approval-10-user-limit-submitted-jun-22-and-again-jul-29-no-response-in-64-days-soluno/16008)、[Vita](https://www.community.whoop.com/t/app-approval-to-raise-the-10-user-limit-submitted-jul-20-resubmitted-today-vita-ios-we-funnel-apple-watch-users-toward-whoop/15626)）；[WHOOP 诉 Bevel（Athletech News）](https://athletechnews.com/does-whoops-lawsuit-against-bevel-hint-at-ipo-plans/)。
- 苹果：[Series 12 与 Readiness](https://www.apple.com/newsroom/2026/09/introducing-apple-watch-series-12-with-the-all-new-health-sensing-system/)、[Health Age](https://www.apple.com/newsroom/2026/09/apple-advances-health-and-fitness-capabilities-using-apple-intelligence/)、[小企业计划](https://developer.apple.com/app-store/small-business-program/)。
- 基准：[RevenueCat State of Subscription Apps 2026](https://www.revenuecat.com/state-of-subscription-apps)、[RevenueCat 续订率](https://www.revenuecat.com/blog/growth/average-subscription-renewal-rates-by-app-category)、[Pew 智能手表](https://www.pewresearch.org/chart/about-4-in-10-u-s-adults-have-a-smartwatch/)、[FDA 对 WHOOP 警告信](https://www.fda.gov/inspections-compliance-enforcement-and-criminal-investigations/warning-letters/whoop-inc-709755-07142025)。
