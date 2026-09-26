阶段 5（上架前后端补齐，2026-09-24，基于 main d9866b9 之后的 HEAD）：美国市场、英文为主、8.99 美元一次性买断 + 0 元 14 天试用
三条线并行：A 英文文案与本地化（copy-en）；B 购买与数据权利（purchase-rights）；C 假日规则化、诊断包、事件去重、WHOOP 限流稳健（ops-hardening）
被挡住、本阶段不做：WHOOP 无密钥登录与数据保留（等 WHOOP 回信）；Apple Watch 夜间 RMSSD 后备（Xcode 26.3 / SDK 26.2 没有 iOS 27 的 heartRateVariabilityRMSSD）；真实数据校准（等连 WHOOP）

## C 线（ops-hardening，分支 p5-ops-hardening，基于 cc1adbf）
- 开工：基线 2,237 测试全绿。设计 docs/superpowers/plans/2026-09-24-phase5-ops-hardening.md（US 假日规则化 R-P5-C1、诊断包 R-P5-C2、finding 去重 R-P5-C3、WHOOP 轮询节制 R-P5-C4、确定性抖动 R-P5-C5）。
- C1 US 假日规则化 bbb480d；C3 finding 去重 14c3223；C4 WHOOP 限流 / 轮询节制 22a2aaa（2,290 测试全绿；变异：Sat→Fri 两种、去重两种、Retry-After / 服务端等待 / 越预算重试均被抓）。下一步：C2 诊断包。
## B 线（purchase-rights，分支 p5-purchase-rights，基于 cc1adbf）
- 完成：d758b0c。测试 2,237 → 2,305 全绿；xcodebuild DualVitals 模拟器 0 warning。裁定 R-P5-B1…B14 见 docs/superpowers/plans/2026-09-24-phase5-purchase-rights.md。
- 变异 a/b/c 均红；补齐窗口不扩到 93 天时 N=90 等价测试红。
- 共享文件：PipelineGate、TriggerHub、AppEnvironment、BackfillService/Progress、SceneWidgetEntry/Loader、FocusSessionService、HealthReadinessGate、README、规格 11.1。设置页「删除数据」文案待 A 线本地化。
- owner 待办：ASC 两件非消耗型商品（unlock $8.99、trial14 Free，家庭共享都不开）、付费账号与协议；隐私政策补句（计划第 4 节，未发布）。
## A 线（copy-en，分支 p5-copy-en，基于 cc1adbf）
- 设计 docs/superpowers/plans/2026-09-24-phase5-copy-en.md（机制验证、清单、裁定 R-P5-A1…A9、测试清单）。
- 机制：实测 swift build/test 不编包内 .xcstrings（原样拷进资源包、无 .lproj），SE-0278 的 .lproj 目录名被 SwiftPM 命令行小写成 zh-hans.lproj → 后端文案改用 Swift 源码里的双语目录 VitalsCore.LocalizedCopy，语言（CopyLanguage）在 app / widget 边界读一次 Bundle.main.preferredLocalizations；系统读的字符串走 Xcode 目录（App/InfoPlist.xcstrings、App/AppShortcuts.xcstrings、Shared/Localizable.xcstrings），开发语言 en。
- ActionEngine 1.1.0：决定与时窗不存文字（ActionLine），旧事件 legacyText 回退；NotificationFacts.actionVariant 取代 R-A21；年龄行存储形不变、显示按语言渲染；急性通知与方法页按 FDA 一般健康口径改写（两种语言）。
- 测试 2,237 → 2,277 全绿；swift build --build-tests 0 warning；xcodebuild DualVitals 模拟器（clean build）0 warning。变异 6 种均红（清空中文、占位符没翻、删 Siri 短语 zh-Hans、英文加 flu、中文通知加「感染」、方法页加 diagnosis）。
- 共享文件（合并时留意）：AppEnvironment（4 处构造加 language）、FocusSessionService（init 加 language、reduce 带 language）、SceneService（init 加 language）、NotificationCoordinator（init 加 language）、SceneWidgetEntry.caption（加 language）、Package.swift（AppCoreTests 加 TestSupport）、project.yml（developmentLanguage en）、App/Info.plist 与 Widget/Info.plist（CFBundleLocalizations）、README、规格 6.4 / 7.4 / 8.5 / 8.6（新）/ 10.5 / 10.6 / 11.8（新）。B 线新增的后端文案（若有）合并后改成 LocalizedCopy；设置页 SwiftUI 布局字属 UI 阶段。
- 待实机：field-validation 第 18 项（英文字幕宽度、按 app 设语言时扩展是否跟随）。
合并：B 线 a0b0489（2305 全绿）；A 线 e206bb2（冲突两处：FocusIntentHandler 锁定守卫 + 语言参数合并、README 取 A 文字；2345 全绿，xcodebuild 0 warning）。B 线新增中文只在 App/Settings 界面与日志，归 UI 阶段，后端无需转换。
- C2 诊断包 f0f81f7。C 线完成：bbb480d..f0f81f7（4 个提交，未合并）。测试 2,237 → 2,300（默认 2,294 + 6 慢）；默认与 DV_SLOW_TESTS=1 全绿；xcodebuild 模拟器 0 warning；EngineReplayCLI --null-only 空跑各数与回放报告第 12 节逐项相同（ModelEngine / EngineReplayLab 未改）。
  变异全部被抓：Sat→Fri（两种）、finding 去重（删去重 / 只比键）、Retry-After（忽略 Retry-After / 忽略服务端等待 / 越预算重试）、脱敏扫描（报告带出详情与周期号 / 删 UUID 规则 / 删令牌规则）。
  留给 B 线：删除全部数据要删 DiagnosticsArchive 与 whoop.traffic、diagnostics.backgroundRefresh；AppEnvironment 改了 init 参数 whoopTraffic（默认 nil）与 BackgroundRefreshRunner 构造。上架前向 WHOOP 申请提高 10,000 / 天限额（需 Roger 账号）。
合并 C 线（冲突：PipelineGate 准入 + 交接计数合并、README 取 HEAD 并补 B 线一句）。控制者补两处：删除全部数据连诊断存档目录一起删（DataErasureService 加 diagnostics 参数；测试 + 变异红）；R-P5-C6 细化过的发现读侧只留最后一版（LatestFindings，周报与 W 共用；测试 5 条 + 变异红）。
## 收口闸（分支 p5-closing，基于 main 0437405）
- 提交 bd010fe（0437405..bd010fe，未合并）。测试 2,413 → 2,424，默认与 DV_SLOW_TESTS=1 全绿；xcodebuild DualVitals 模拟器 0 warning；Release 的 SWIFT_ACTIVE_COMPILATION_CONDITIONS 只有 DUALVITALS_APP（DEBUG 覆盖 R-P5-B14 编不进）；EngineReplayCLI --preset full --null-only 全部数值行与回放报告第 12 节逐字相同。
- 复现并修掉 6 个缺陷（各有回归测试，变异均红）：(1) PipelineGate.admit 准入判定挂起期间删除写墓碑+排空、判定回来照发通行证 → 拿到通行证后总再问一次准入；(2) 步数/心率/锻炼观察者不拿通行证、删除排空不等，删库后写回场景快照 → 拿通行证；(3) WhoopTrafficGovernor 内存状态在删除全部数据后整份写回（旧轮询时刻/429 日子/计数，旧轮询记号挡重连后首次结算）→ DataErasureService 先 forgetAfterErasure（只在内存留还关着的闸）；(4) 诊断目录被 removeAll 删后 store 重建不排除 iCloud 备份 → 重建时设排除；(5) 删除全部数据清掉 install.marker，同进程重走引导连 WHOOP、引导完成前被杀，下次启动把新凭据当残留删 → 删完写回标记；(6) 闸截止与回填 pausedUntil 在时钟拨回后停上拨回的天数 → 超过 maximumGateClosure（24 h+15 min）即按此刻重锚。
- 备份裁定补齐：entitlement.access/highWaterMark/lockedSince、install.marker 进「不进备份」+ 键表测试。
- 核过无缺陷：锁定时轮询/探针/5xx 原地重试/退避全经闸；补齐回填守页数上限、闸与 Retry-After、断点续做；诊断报告不读 B 线任何东西（无交易号/账号令牌/WHOOP 用户号/细于日的时刻）；纯包无 Locale.current/首选项读取，B/C 用户可见句（组件锁定条目、FocusIntentError）两种语言齐；US 假日身份在锁定期间不跑引擎、解锁后恰好一次。
- 余量（未修）：ImportReplay 在闸外跑引擎（阶段 4 已有，R-A27 同类，导入在锁定时也重放）；断开并删 WHOOP 数据时与用户手动结束会话并发可写回一张场景快照（删全部有 forgetFocusSession，断开没有）；锁定启动时 scheduleDeferredStartupWork 仍可能提交一次 BG（唤醒后不续链）。
## 收尾（分支 p5-tail，基于 main f16cf88）
- 提交 20fa638（f16cf88..20fa638，未合并）。测试 2,424 → 2,440（默认 2,434 + 6 慢）全绿；swift build --build-tests 0 warning；generate-project + xcodebuild DualVitals 模拟器 0 warning。
- R-P5-B15 备份导入经闸：BackupImport.run / .journal 持有 PipelineGate.performLocalMaintenance 的独占维护通行证（与每一代流水线串行、删除排空等它、墓碑在拒绝 erasurePending、在飞上限内不交还拒绝 pipelinesBusy、权益锁定不拦——维护准入 installLocalMaintenanceAdmission 只装 !erasure.isPending）。PipelineAdmission 多 .maintenance；设置页两句拒绝文案。锁定时导入与未锁定导入的引擎状态逐字节相同（测试）。
- R-P5-B16 场景写入栅栏：先复现（结束会话的场景写入读过结算，WHOOP 删数据的断开整个做完后才写 → 快照写回；HR_base 缓存同样写回）。ErasureWriteFence：取票、快照在 VitalsStore actor 上 saveSceneSnapshot(_:admittedBy:) 判定、HR_base 在栅栏锁里写；删数据的删除 begin/end 各推进纪元，墓碑有删数据请求时拒绝；保留历史的断开不推进。
- 顺带修：DataErasureService 做完只清自己那个墓碑（原先断开进行中点删除全部数据，合并墓碑被第一次清掉，删除全部数据落空）。
- R-P5-B17 日志：交易号、WHOOP 周期 / 外部 id、acute.<周期号> 通知 id → private(mask: .hash)；HR_base、运动结束时刻、周更 Δ、θ₂/m₃、降级原因 → private；权益转换只公开种类。WHOOP 用户号 / 令牌代码里从不进日志。
- 变异 10 组全红（维护不等排空、进入不理会维护、维护不问删除、维护认权益、排空不等维护、快照不经栅栏=复现、HR_base 不经栅栏、end 不推进、begin 不推进、无条件清墓碑）。只去掉 takePass 那一处维护判定不红（admit 复查兜住，冗余防线）。
- 余量：调试页手动结算（DEBUG）仍不经闸（场景写入受栅栏）；不经闸的会话在删除后可能落一条 focusSession / sceneReload 事件（此刻的事实，非删掉内容的写回）；锁定启动时 scheduleDeferredStartupWork 仍可能提交一次 BG（未动）。

## 实地核对 1（分支 field-fixes-1，基于 main 92accfa）
- 提交 579b194（92accfa..579b194，未合并）。测试 2,440 → 2,464（默认 2,458 + 6 慢），默认与 DV_SLOW_TESTS=1 全绿；swift build --build-tests 0 warning；generate-project + xcodebuild 模拟器 0 warning。变异 12 组全红（分类全判手表、去掉 Apple 来源条件、RHR 不按当地日、RHR 按窗终点、重读不记断点、重读版本不查、未观测水平进年龄、步速周数门、睡眠 RHR 过期、SWC 每 28 天、SWC 60 行、SWC 窗含当夜）。
- 1 来源分类：真机 iPhone 与手表都是 com.apple.health.<UUID>（步速 0 / 88）。SourceAllowlist 两步：bundle 前缀判 Apple 设备记录，设备取样本的 productType / HKDevice.model（HealthKitQuerying 探一条、按 bundle 缓存）；认不出与健康 app 手动数据不进任何量 + notice。来源诊断 sourceReport 进 DEBUG 日志与脱敏诊断报告（计数、无 UUID / 第三方名）。
- 2 日间 RHR 10 / 88：不是查询问题——正是手表心率桶 > 0 的 10 天（78 天桶数 0，原报告「心率桶数 88」数的是字段非空，dv-inspect 已改写法）。补 Apple 时间戳形态测试；field-validation 5c 待实机确认时间戳与省电模式。
- 3 回填 appleSourceRevision = 1：全部日聚合按原窗口重读、断点续做（BackfillDailyCursor）、有变化全量重放；同趟涵盖 RHR 补拉。BackfillRunResult.revisedDailies 加 appleSources。
- 4 AgeEngine 3.3.0：DLM 水平要有观测才进年龄；步速 < 4 周 / 睡眠 RHR 近 28 行无观测 → isStale。真机：步速 14 / 14 周标灰（原先 0）。
- 5 ModelEngine 2.10.0（R-F1 取代 R-1-4）：SWC 建立后每天以最近 28 行重算。指纹换 2.10.0 值 + 不收带的指纹 = 2.9.0。回放第 13 节（新增 P 坡度档表、Q HRV 缓慢下降注入）：除 P、Q 外逐字同 2.9.0；Care 16%→13%、Go 17%→13%、Steady 53%→60%；D·带下 67.3→54.3 天/年。真机带下 60%→16%、最长段 10→3 天。
- **待裁定**：HRV 缓慢下降（−0.12 ln / 8 周）两版都没被长期层或周报接住（37/120 = 背景 37/120）；R-F1 后带在保持期只多 1 个点的 Care。长期层没有 ln rMSSD 通道——要么给长期层加 ln rMSSD（规格 7.2 对象 + MCID/MDC + 回放），要么接受。
- 6 观测方差在线学习（δ_v 0.98、n0 = 1），不改初值；SpO2 ×2.3、RR ×0.17 进校准清单第 42 条。
- 待实机：field-validation 5b（productType / model 形态、步速是否进来）、5c（RHR 时间戳、省电模式下心率桶）、19（R-F1 后档位与体感）。
## 长期层 ln rMSSD（分支 hrv-longterm，基于 main 6e12f17；裁定 R-F2）
- 提交 6dfc22a；ModelEngine 2.11.0；日常输出与 2.10.0 逐位相同；长期层专用趋势滤波器，MDC95 0.23/√n、MCID 0.075。
- 回放第 14 节：ln rMSSD 空跑 0.21/人年，长期层 0.26→0.47（预算 ≤2），推送 5.29→5.42（≤6）；检出 −0.12 20%（背景 3%，78 夜）、−0.24 59%、+0.12 18%。
- 合并 main（README 冲突取 HEAD）；2514 全绿。待裁定：放宽检验以提高 −0.12 检出（推送预算余量约 0.58）。
