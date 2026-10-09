# 阶段 5 A 线：英文为主的文案与本地化（copy-en）

**目标**：美国 App Store 首发，英文为主、简体中文为完整的第二语言。后端产生的每一句面向用户的话都有两种语言；动作引擎的输出与语言无关，渲染时才代入语言；英文文案守 FDA 一般健康（general wellness）口径。

**基线**：main `cc1adbf`，2237 个测试全过，`xcodebuild` 零 warning。分支 `p5-copy-en`。

---

## 1. 机制（先验证、后选择）

| 验证 | 结果 |
|---|---|
| `swift build` / `swift test` 编 `.xcstrings` 包资源（scratchpad 最小包，`defaultLocalization: "en"`，`resources: [.process("Resources")]`） | **不编**：`Copy.xcstrings` 原样拷进 `Xcs_Loc.bundle`，没有任何 `.lproj`；`Bundle.module.localizations == ["en"]`，按 `zh-Hans.lproj` 子包查全是 nil。Xcode 构建会把它编成 `.lproj`——测试与 app 走的是两条路 |
| 改用 SE-0278 的 `Resources/<lang>.lproj/*.strings` | SwiftPM 命令行把目录名**小写**成 `zh-hans.lproj`，`Bundle.module.path(forResource: "zh-Hans", ofType: "lproj")` 查不到（Bundle 的资源查找区分大小写）；Xcode 构建是 `zh-Hans.lproj`。又是两条路 |
| `String(localized:locale:)` | `locale` 只管格式与复数，查哪种语言由 bundle 的首选本地化决定——不能在测试里指定语言 |

**选择（裁定 R-P5-A2）**：后端文案用 **Swift 源码里的双语目录**——`VitalsCore.LocalizedCopy(en:zhHans:)`，放在各自的所有者包里（动作模板在 ActionEngine、年龄行在 AgeEngine、成本句在 FocusSession、词汇在 SceneRendering、组件句在 WidgetCore、通知 / 系统状态句 / 方法页在 AppCore），渲染函数显式收 `CopyLanguage`。理由：`swift test` 与 app 是同一份字节、同一条代码路径；纯包不读任何资源与首选项；两种语言由类型保证都在（`LocalizedCopy` 没有单语言的构造），空串与占位符不配对由测试兜。**只有系统自己读的字符串**走 Xcode 目录（app target 编译，Xcode 26.3 处理）：`App/InfoPlist.xcstrings`（HealthKit 用途说明、显示名）、`App/AppShortcuts.xcstrings`（Siri 短语）、`Shared/Localizable.xcstrings`（App Intents 标题、描述、参数名、快捷指令短标题、intent 错误句；app 与 widget 两个 target 都编进）。这三份目录由 `VitalsCoreTests` 直接解析 JSON 核对两种语言齐全。

`Package.swift` 不加 `defaultLocalization`：包里没有本地化资源（VitalsCore 与 AgeEngine 的资源是 JSON 数据）。

## 2. 语言的决定（裁定 R-P5-A3）

- `VitalsCore.CopyLanguage`：`.en`（`"en"`）、`.zhHans`（`"zh-Hans"`）。`CopyLanguage.resolve(preferredLocalizations:)` 纯函数：按序取第一个认得的（`en`、`en-*` → en；`zh-Hans`、`zh-Hans-*`、`zh-CN`、`zh-SG` → zhHans，大小写与 `_` 不敏感），都不认得 → en。
- 每个进程在边界上决定一次：app 的 `AppLanguage.current`、widget 的 `WidgetLanguage.current`，都是 `CopyLanguage.resolve(preferredLocalizations: Bundle.main.preferredLocalizations)`。两个 bundle 都声明 `CFBundleLocalizations = [en, zh-Hans]` 且都编进 `Shared/Localizable.xcstrings`（两种语言的 `.lproj` 都在），系统的「按 app 设语言」对 app 与它的扩展是同一个选择。
- 纯包（ActionEngine、AgeEngine、SceneEngine、FocusSession、ModelEngine…）从不读 `Locale.current`、bundle 首选项；语言一律是参数。服务（`SceneService`、`NotificationCoordinator`、`FocusSessionService`、`ActionLineReader`）构造时收 `language`，**没有缺省值**（漏传是编译错误）。
- 快照里存的是 app 渲染好的字（字幕、晚间行、年龄行）：widget 显示 app 那一刻的语言。换语言时系统会结束 app 进程，下次运行的第一次场景刷新重写快照；之前的一段时间组件仍是旧语言的字（可接受：组件本来就只显示快照）。
- SwiftUI 侧（`SceneView` 的旁白）经 `EnvironmentValues.copyLanguage`（SceneRendering，缺省 en），app 与 widget 在根视图注入。

## 3. 动作引擎的语言中立（裁定 R-P5-A4）

- 选择器输出语言中立的一行：`ActionLine` = `.action(ActionID, variant, ActionParameters)` 或 `.consolidation(after: ActionID, variant)`，由 `DailyActionDecision.line` 从已有字段（动作、参数、措辞序号、巩固对象）算出。决定与时窗**不再存文字**：`DailyActionDecision.text`、`SubtitleWindow.text` 删除；时窗有无按「有没有一行」判（与原先「有没有文案」同一条件——两种语言的每个模板都非空，测试钉住）。
- 渲染：`DailyActionDecision.text(_ language)`。库标签等于当前 `ActionEngine.libraryTag` → 按（动作、措辞序号、参数、语言）重新渲染；不等（将来换了动作库）→ 显示事件里存的旧文字（`legacyText`，解码自旧事件的 `"text"` 键），没有就 nil。现有事件全是 `actions-v1`，中文重渲染与当时存的字逐字相同（中文模板一字未改，测试用旧事件的 JSON 钉住）。
- 编码：新决定没有 `"text"` 键、时窗没有 `"text"` 键；旧事件照常解码（多出的键忽略、`text` 进 `legacyText`）。`ActionEngine.version` 1.0.0 → **1.1.0**（detail 形状变了）；`libraryTag` 不变（动作集合、候选条件、参数公式都没变）。
- 不变的：措辞轮换按历史里的 `variant` 计数（与文字无关）；`replay` 与逐日生产路径逐位相同；粘性比较去掉「文案」一项（文案是被比较的四项的函数，R-A23 的口径不变）。
- 周动作：`WeeklyActionDecision.text` 删除（渲染用 `text(_:)`）；`WeeklyActionCandidate` 带 `variant` 而不是文字；`NotificationFacts` 加 `actionVariant`（新记录写它、`action` 文字为 nil）。旧记录的措辞序号按旧文字对回模板（中英文都试），对不上按 0——这取代 R-A21 的「按送出的文案对回模板」。
- 钟点（裁定 R-P5-A8）：`ClockText.text(minuteOfDay:language:)`，参数本身已是当地钟面分钟（参数计算按当地日历算出），渲染不需要时区；英文按美式 12 小时制（`11 PM`、`10:30 PM`、`12 AM`），中文 24 小时两位（`23:00`）。手写而不用 `Date.FormatStyle`：ICU 72 起把 AM/PM 前的空格换成 U+202F，逐字节结果随系统版本变，字幕宽度与测试都会跟着漂。

## 4. 年龄行（裁定 R-P5-A6）

结算表的 `ageLine` 列存的是冻结的「存储形」（阶段 3 起不变的中文格式「比实际 −3 岁 (35–39)」「校准中」），不改 schema。`AgeLine`（`.calibrating` / `.estimate(delta:lower:upper:)`）能从存储形无损解析回来，显示时按语言渲染：英文 `Your age −3 yrs (35–39)`、`Your age ±0 yrs (36–40)`、`Calibrating`；解析不了（将来的格式）→ 原样显示存储形。读屏：英文 `Your age minus 3 years, range 35 to 39`，中文保持原读法。

## 5. 英文文案标准（写进规格 8.5 英文部分）

- 美式英语，平静，第二人称，无感叹号、无 emoji；句子大写开头、字幕行不加句号。
- 数字只来自占位符（裁定 R-P5-A9）：动作参数（分钟、钟点）；通知的「有多确定」（连续 N 晚、N 周，规格 7.4）；规格 10.6 的两处一次性度量（年龄行、成本句）。模板去掉占位符后不含数字（测试）。
- **长度（裁定 R-P5-A1）**：12 个汉字在字幕字体（SF Pro Bold 11 pt，`caption2` + `.bold()`）下宽 131.2 pt、20 个 218.8 pt（macOS CoreText 实测）；英文句子式文本实测 5.3–6.3 pt / 字符（中位约 5.9）。英文字幕小号 **≤ 22 字符**、中号 **≤ 36 字符**（含空格，同中文的「字」按字素数）；另加宽度测试：每个字幕模板（最坏参数）在该字体下 ≤ 12 个汉字的宽度。成本句：中文 ≤ 20「字」（字母与数字），英文 **≤ 40**（同一数法，拉丁字母约半个汉字宽）。W 不上字幕行，两种语言都按中号。实机核对进 `docs/field-validation.md`。
- **FDA 一般健康口径（裁定 R-P5-A7）**：不出现疾病或病症名、不出现诊断 / 治疗 / 治愈 / 预防类动词。三张禁用表（`CopyRules`），英文按整词（含词组）不分大小写匹配、中文按子串：

| 表 | 用在 | 英文 | 中文 |
|---|---|---|---|
| wellness | 全部文案（含方法页；免责句除外，它必须说「非医疗器械」） | infection, infectious, illness, ill, sick, sickness, disease, flu, influenza, cold, covid, coronavirus, fever, feverish, hypertension, afib, atrial fibrillation, arrhythmia, apnea, diabetes, cancer, depression, insomnia, disorder, syndrome, symptom(s), diagnose(s/d), diagnosis, diagnostic, medical, medicine, medication, clinical, patient, treat(s/ed/ing/ment), cure(s/d), curing, prevent(s/ed/ing/ion), acute | 疾病, 生病, 病症, 感染, 流感, 感冒, 新冠, 发烧, 发热, 高血压, 房颤, 心律失常, 呼吸暂停, 糖尿病, 癌, 抑郁, 失眠, 症状, 诊断, 医疗, 医学, 治疗, 治愈, 预防, 患者 |
| tone（规格 8.5） | 动作、巩固句、字幕系统状态句、通知、组件与会话句 | should, must, risk(s/y), death, die(s), dying, mortality, deadly, disease, your age increased, your age went up, you aged | 应该, 必须, 风险, 死亡, 疾病, 你的年龄增加了 |
| statistics（规格 7.4、10.6） | 方法页以外的全部 | arl, posterior, confidence sequence, microlife, microlives | ARL, 后验, 置信序列, 微生命 |

- 语义等价：英文与中文是同一个动作、同一组参数（测试逐模板比对占位符集合）。急性通知两种语言一起改成健康框架（规格 7.4 同步）：标题「Your body is showing signs of strain / 身体出现了负荷信号」；「良性原因」改「常见的日常原因」；删去「这不是医疗判断」；补上规格 7.4 四要素的第四项「一件事」：「Take it easy today and rest well. / 今天放轻松，好好休息。」。方法页把「轻症感染」「医疗判断」两处改成负荷 / 日常因素的说法。

## 6. 清单（inventory）

| 区域 | 文件 | 双语条目 | 处理 |
|---|---|---|---|
| 动作模板与巩固句 | `ActionConstants+Copy`、`ActionCopy`（`ActionCopy.catalog`） | 18（A–D、W 各 2 句，E 巩固句 4 × 2） | 双语目录 + 语言中立决定（第 3 节） |
| 年龄行 | `AgeLineText`（AgeEngine）、`AgeLineSpeech`（AppCore） | 2 + 7 | 第 4 节 |
| 成本句 | `FocusConstants.Cost.Wording`、`FocusCostCalculator`、`LiveActivityContentBuilder`、`FocusSessionMachine.reduce` | 9 | 双语 + 各自上限；归约收语言（Live Activity 内容由 app 合成） |
| 字幕系统状态句 | `AppCoreConstants.Subtitle`、`SubtitleComposer` | 2 | 双语；「上不了屏」的判定改用与语言无关的 `hasSystemState` |
| 通知 | `NotificationCopy`（急性、周报、7 个标签 + 未知、11 个特征 + 未知）、`NotificationPlan`（起身走走） | 34 + 2 | 双语 + 健康框架（第 5 节） |
| 会话 / 快捷指令回话 | `SessionProgress`、`FocusIntentReply`、`SessionEndSummary` | 3 + 6 | 双语；`FocusIntentReply.ended` 改带成本（语言中立） |
| 方法页 | `MethodsContent`（19 节 + 免责） | 83（19 标题、63 段、1 免责） | 全文英文版（第 7 节） |
| 场景词汇与旁白 | `SceneVocabulary`（坡度 4、天气 3、姿态 5、自评 5、旁白 5） | 22 | 双语；`SceneView` 从 `EnvironmentValues.copyLanguage` 取 |
| 组件与 Live Activity | `WidgetCopy`（名字、描述、按钮、旁白、进度、说明行、占位、天气）；`SceneWidgetPlaceholder`、`SceneWidgetInline`、`FocusActivityPresentation`、`FocusActivityWeather`、`SceneWidgetEntry.caption` 改用它 | 18 | 双语；天气句的词序按语言 |
| App Intents 与快捷指令 | `App/Intents/*`、`Shared/Intents/*`、`Widget/Intents/*` | `Shared/Localizable.xcstrings` 14 + `App/AppShortcuts.xcstrings` 6 | 英文源串，中文在目录里（中文短语沿用阶段 3） |
| Info.plist | `NSHealthShareUsageDescription`、`CFBundleDisplayName` | `App/InfoPlist.xcstrings` 2 | app 只读 HealthKit（`toShare: []`），不需要 Update 描述 |

合计：Swift 双语目录 206 条，Xcode 目录 22 条。

**不在本线（UI 阶段重做）**：`App/Screens`、`App/Settings`、`App/Onboarding` 里 SwiftUI 布局自己的字（导航标题、按钮、说明段、`SessionEndSheet` 的「这一段结束了」、`SessionPanel` 的「结束」与进度条旁白、`ColdStartTimeline`、`RatingFaces`、`BottomLinks`、`FigureHitArea` 等）。这些屏调用后端的地方（方法页正文、免责句、会话条的段名、成本句、年龄行读法与公告、节奏设置里的坡度词）已改为传 `AppLanguage.current`。**不算用户文案**：Logger、precondition、`Degradation.reason`、调试页（`DebugDigest`、`CycleModelCheck`、`App/Debug`）、Mac 工具（`InspectCore`、`EngineReplayLab`）、测试名、`#Preview` 的标题。

## 7. 方法页英文版

逐节对照中文，只说实现里有的东西（数字与各常量表同源；改常量同时改两种语言）。文献与中文同一组：Kodama 2009、Zhang 2016、Johansen 2013、Windred 2024、Studenski 2011、Lewington 2002、Paluch 2022、Pang & Hanley 2021、Loe 2013（HUNT）、van der Bles 2020、Spiegelhalter 2012、Borbély 两过程模型。英文把「急性」称作 short-term（acute 在英文里是临床用语）。免责：`For general wellness only. Not a medical device. Talk with your doctor about medical decisions.`

## 8. 测试清单

- VitalsCore：`CopyLanguage.resolve` 各种标识符与回退；`LocalizedCopy`；`ClockText` 48 个半点两种语言；`CopyRules`（整词匹配：treatment 命中、retreat 不中、confidence sequence 词组、中文子串；占位符提取；空串 / 占位符不配对报缺）；三份 Xcode 目录每个键两种语言非空、短语带 `${applicationName}`。
- ActionEngine：目录齐全；每个模板两种语言 × 最坏参数（N 15…45、X 全部 48 个半点、M 30…90）的长度、宽度（CoreText）、禁用词（三表）、数字只来自参数；决定不再编码文字；旧事件 JSON（带中文 `text` 与时窗 `text`）解码、中文重渲染逐字等于旧文字、英文重渲染；外来库标签回退旧文字；轮换与回放逐位相同（原有测试照跑）。
- AgeEngine：存储形逐位不变；解析往返（Δ −10…+10、各种区间）；英文渲染；解析不了原样。
- FocusSession：成本句两种语言、全组合都 ≤ 各自上限（不截尾，两种语言说同样多的事）。
- SceneEngine / SceneRendering / WidgetCore：按语言的截断上限；词汇与旁白两种语言、无数字、禁用词；组件句与呈现句两种语言。
- AppCore：通知（急性全部原因、周报全部特征与方向）两种语言、禁用词、数字只来自晚数与周数；W 的措辞序号从 `actionVariant` 取、旧文字对回（中英）；系统状态句、回话、会话条、年龄行读法；方法页两种语言主题齐全、每节段数相同、wellness 表（免责句除外）。
- 变异验证：把一条中文翻译清空 → 目录测试红；给一条英文模板加 “flu” → 禁用词测试红；删掉 `AppShortcuts.xcstrings` 一条 zh-Hans → 目录文件测试红。

## 9. 结果（2026-09-24）

- **提交**：分支 `p5-copy-en`（基于 main `cc1adbf`），一次提交。
- **测试**：2237 → 2277（+40），`swift test --no-parallel` 全过；`swift build --build-tests` 零 warning；`xcodebuild -scheme DualVitals
  -destination 'generic/platform=iOS Simulator' build` 零 `warning:`（重新生成工程后）。构建产物里 app 与 widget 都有 `en.lproj`、
  `zh-Hans.lproj`（`InfoPlist.strings`、`AppShortcuts.strings`、`Localizable.strings`，app 另有两种语言的 `nlu.appintents`）；
  `xcodebuild` 不改仓库里的 `.xcstrings`。
- **变异验证**（逐个改坏、跑对应测试、还原）：清空一条中文翻译 → `ActionCopyTests` 红；占位符没翻过去 → `NotificationCopyTests` 红；
  删掉一条 Siri 短语的 zh-Hans → `XcodeCatalogTests` 红；英文模板加 "flu" → `ActionCopyTests` 红；中文通知加「感染」→ `NotificationCopyTests` 红；
  方法页英文加 "diagnosis" → `MethodsContentTests` 红。
- **版本**：`ActionEngine` 1.0.0 → 1.1.0（detail 不再有 `"text"`）；库标签、`SceneEngine`、`AgeEngine`、`FocusSession`、Storage schema 不变。
  `Package.swift` 只给 `AppCoreTests` 加了 `TestSupport` 依赖（字幕宽度量尺 `SubtitleWidth`）；`project.yml` 开发语言 zh-Hans → en。
- **留给 UI 阶段**：第 6 节「不在本线」所列屏幕上的布局字；UI 阶段接手时 Xcode IDE 会把这些 SwiftUI 字面量自动抽进
  `Shared/Localizable.xcstrings`（命令行构建不会），`XcodeCatalogTests` 会把没翻译的逐条列出来——那正是 UI 阶段的待译清单。
  文案本身仍是占位（规格 8.5、7.4），定稿时只换 `LocalizedCopy` 的字符串。
- **没做 / 待实机**：`docs/field-validation.md` 第 18 项（英文字幕在 iPhone SE 与 17 Pro 小号组件里的实际宽度、按 app 设语言时扩展是否跟随）。
