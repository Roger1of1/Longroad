Task 13: complete (branch action-13, d13e839..a585a91, 2058/2058 on base；三条变异通过)
Task 13: 裁定: 今天无引擎输出但 7 天内有未被 R3 撤销的红色夜 → 急性按激活（安全方向），采纳
Task 13 收口做: README 的 target/库数量
Task 14: complete (branch action-14, a585a91..bfc1df3, 2081 on base；重放==逐日路径 120 天逐位，窗口 [t−60, t−1] 乱序)
Task 14 传递给 Task 16: SceneInputsBuilder.eveningEntry 用「零点 + 20 h」，夏令时切换日与动作引擎的本地 20:00 差一小时——改为本地钟面 20:00
Task 15: complete (branch action-15, bfc1df3..9c54e4e, 2096 on base)
Task 15 传递给 Task 16: easyDay/weeklyAerobic 的锻炼输入是可选——「还没拉到」必须传 nil，不许传 []（否则 D 被误判为已采纳）；补 ActionAdoption.evidence；weeklySports 与 HealthKit 活动名对拍测试
Task 16: complete (branch action-16, f09aa2e..e813f9a, 默认套件 2162 → 2199 全过；计划两条变异通过（actions 挪到场景刷新后 → 「决定先于场景刷新」红；任何不同的重算都追加 → 「修正后动作变了但不是安全降级」红），另测两条：20:00 退回「零点 + 20 h」→ DST 测试红；D 读失败当 [] → 「读不到绝不产生已采纳的 D」红；xcodebuild 全量零 warning)
Task 16: 裁定 R-A19 采纳顺延：窗口已关但输入取不到（HealthKit / 读库失败、次夜临时结算而 C 的 TST 未打分）不落事件、下次结算再判；名义关闭时刻（A/D/W closesAt，B/C 决定当地日次日零点）+ 72 h 仍取不到才落 unassessable（证据 readFailed / inputPending + deferralExpired）。常量 AppCoreConstants.Action.adoptionDeferralLimit，校准清单第 38 条
Task 16: 裁定 R-A20 D 冷启动的 HRV 有效夜在近 74 天读库窗里数（首个打分日后 74 天内 = 累计，之后为下界）；校准清单第 39 条
Task 16: 裁定 R-A21 W 措辞序号按送出的文案对回模板（NotificationFacts 只有 action / actionID），对不上按 0
Task 16: 裁定 R-A22 ActionLineReader 只在决定的晚窗延伸过今天 20:00 时给晚间行，否则 ""（昨天的 B/C 不挂到今天 20:00）
Task 16: 裁定 R-A23 粘性的「结果相同」= 动作、参数、措辞、巩固对象、文案相同（时窗不比）
Task 16: 裁定 R-A24 「周期 N−1」= 引擎的上一行（FeatureRowBuilder 同一套行）；上一行是占位行 → 昨日步数 / 前一白天 strain 为 nil；dayIndex 用最新 engineRun 对齐，投放记录按周期号对回当前下标
Task 16: 已知缺口：WHOOP 锻炼没有拉取水位（只在当日预算有余量时拉），「当天的 WHOOP 锻炼还没拉到」判不出、D / W 采纳不会为它顺延（次日 48 h 回看窗通常补上）；按指示不另建基础设施
Task 16: 已知成本：校准那次结算读「最早已打分周期以来」的 engineRun（老用户升级当天已过第 60 天时一次性整段解码）；每次结算读全部周期与 recovery（累计打分夜数）
Task 16: WHOOP sport_name 词表：夹具只见 running / walking（与 weeklySports 同名），徒步写法未知 → field-validation 第 17 节加一项，行为不变
Task 16 计划外文件：ActionEngine/AdoptionJudge+Evidence.swift、AppCore/ActionSources.swift、ActionEventLog.swift、ActionAdoptionAttempt.swift、Ingestion/MergedWorkoutReader.swift、AppCore/SceneInputsBuilder.swift（DST）、WeeklyActionCandidate.swift（注释）、docs/field-validation.md
Task 16 传给收口：README 的测试数（2199）与 SceneEngine 3.3.0；收口闸第 3 条（真机旧快照展开）
收口闸: complete (branch closing-fixes, 195d4ed..7154649, 未合并；默认套件 2212 → 2225 全过，swift build --build-tests 与 xcodebuild 全量均 0 warning)
收口闸 缺陷 1 裁定 R-A25 校准用窗内每一天触发输入齐的日子：没有结算、有引擎输出的行也出 ActionDay（ActionInputsBuilder.calibrationDays，只在校准路径）；触发 3 的微生命按结算同一纯函数 DailyMicrolifeSettler 重建（寿命表经 ActionWiring 传入，缺表时没有）；同一首个打分日已有作数的校准事件→照事件恢复、不重算不再落；旧口径两个触发都 insufficientData 的那一次不作数、按新口径重跑一次（isBinding / countsUnsettledRows）。变异：校准路径退回只用结算日 → 「回填窗」测试红；isDue 不看 isBinding → 「旧口径空跑重跑一次」与时机测试红
收口闸 缺陷 2 裁定 R-A26（修订规则 B）粘性只保护上得了屏的决定：决定时字幕被系统状态句占着（SubtitleComposer.systemState：临时结算 / 需要重连）记 maskedBySystemState，下一次上得了屏的结算的重算替代它（内容相同也替代）、记 supersedesDecidedAt；安全降级不变。变异：去掉替代分支 → 粘性规则、临时结算、需要重连三条测试红。已知余项：一整天都没被替代的上不了屏决定照旧计投放与采纳
收口闸 缺陷 3 跨实例重复落事件：VitalsStore.appendEvent(cycleID:kind:at:sameCycleOnly:decide:) 在库 actor 内一次完成查重与追加；决定（按本周期此刻最后一条重判粘性）、采纳（周期号 / 周序号）、校准（首个打分日）都走它；同一重建路径上 NotificationCoordinator 的周报送达确认与 R3 改写也改用它（急性推送由共享 AcuteNotificationGate 每日 1 条兜住）。AppEnvironment 重建时不拆旧 TriggerHub（直接换引用），另有 SettlementCoordinator / EngineService 两实例并发的旧问题不在本闸范围。变异：决定 / 采纳 / 校准 / 周报确认 / R3 改写的查重各自去掉 → 对应的两实例测试红
收口闸 2a：TriggerHub 的动作一步限时 AppCoreConstants.Action.stepTimeout = 5 s（校准清单第 40 条），weeklyCandidate 同一时限、超时回退本周缓存（否则挂住的 afterSettlement 会经串行队列拖住通知协调器）。变异：去掉限时 → 测试 10 s 内判红
收口闸 2b 周报链：未发现缺陷；补了真实接线的端到端测试（W 候选 → 预约 → notificationSent 带 actionID → 下周措辞轮换、连续两周后挡 → 7 天后恰好一条 W 采纳）
收口闸 2c：SceneSnapshot 3.3.0↔3.2.0 两个方向都能解（读侧无版本闸，新键 decodeIfPresent、旧解码器忽略未知键）；NotificationFacts.actionID 兼容；AnalysisInputs 不是 Codable、alcoholCycles 无持久化形式。备份：规格 11.1 的裁定是「App Group 里重放不出来的状态」逐键裁定，不是全部；action.triggerCalibration 照导出的校准事件恢复（本闸的事件优先恢复）、action.weeklyCache 是缓存，二者裁定为不进备份，写进 AppStateBackup 注释、规格与 AppStateBackupTests 的设备本地键表；黄金向量不动
收口闸 2d：ActionEngine 内无 Date() / Calendar.current / TimeZone.current / 随机 / Task / Hasher，字典遍历都先排序，事件 detail 全走 CanonicalJSON
收口闸 2e：PlaceholderTravel 与序列器在取数窗起点有一处不等价——没戴 WHOOP 的空洞跨过「最早单元 − 14 天」时窗内第一个周期的偏移差看不到参照周期。修：ExperimentAnalysisJob.contextCycles 多取窗前最后一个周期（VitalsStore.latestCycle(before:)），变异验证红。换设备降级事件的补落去重没问题（R-17-2 的前一行重记是既有设计，只影响诊断计数，未改）；饮酒调节只用有答案的单元、n ≥ 150 按过滤后的拟合判，正确（测试缺口：过滤后 149 / 150 的边界没钉住，未补）
收口闸 传给后续：README 已更新到 2,225 个测试与阶段 4b；收口闸第 3 条（真机旧快照展开）仍待实机
收口尾项: complete (branch closing-tail, b8919ce..544f105, 未合并；默认套件 2225 → 2237 全过（快速套件 2231 + 6 条慢测试门控），swift build --build-tests 与 xcodebuild 全量均 0 warning)
收口尾项 1 裁定 R-A27 代际闸：TriggerHub 本身没有串行队列（串行在编排器的在飞合并、EngineService 的运行队列、ActionService / NotificationCoordinator 的队列，都只管本实例）。组合根只建一个 PipelineGate（AppCore），每代中枢构造时 issueGeneration；触发 2、3、睡眠观察者的结算、触发 4、首次回填先拿本代通行证。同一代并发放行（不改代内合并，不多打 WHOOP）；新一代等更早各代交还；旧一代在新一代签发后被拒（入口直接返回、BG false、回填 nil，组合根不再闸外另跑回填）；BG 结算与回填、动作一步限时后的在飞任务由通行证持有（TriggerHub.bounded）。挂住的旧一代最多等 AppCoreConstants.Pipeline.handoverTimeout = 30 s（校准清单第 41 条），到时 notice、不再等那些代。不用单一串行队列：代内并发本来安全，全串行会多打 WHOOP、让一步挂住拖住之后每个触发。未覆盖：周报经通知协调器调的 W 候选限时后仍在跑的那次（只读库、写本周缓存）
收口尾项 1 变异：闸不等 → 6 条红；bounded 不持有 → 「BG 限时返回后结算仍在跑」红；交接超时不触发 → 两条挂住测试 5 s 内判红；旧一代不拒 → 3 条红
收口尾项 2 R-A26 修订：DailyActionDecision.isIssued 在 isMasked 时为 false → 整天没被替代的上不了屏决定不进冷却与措辞轮换、不判采纳（AdoptionJudge.window nil，与 E 同）、昨天的它不出巩固句；只看决定自身标志，确定性不变；replay 注释写明逐位相同只对没有这种决定的历史成立（ActionReplayTests 照过）。判不清的一种（需重连标志在两次结算之间解除、字幕换回后可能上过屏）按没投放算。规格 8.3、计划 R-A26 行已改。变异：isIssued 不看 isMasked → 纯函数测试与端到端测试（第 44 天整天要重连）红
收口尾项 3 裁定 R-A28：确有影响——dv-inspect 第 7 节降级直方图、覆盖表「其中 degraded N」、调试页最近 20 条都按条数算；R-17-2 集合里上次的最后一行与同日重跑的目标每次重记。EngineService 写每日降级（输出的与 R-17-4 配对不一致）前按 (周期, key) 查这几个周期已记过的（新 VitalsStore.events(kind:cycleIDs:)，> 200 个周期时整种读出再筛），记过的不落；重算新出现的 key 照落；读失败照落。EngineServiceHardwareChangeTests 的计数断言改为「目标那天上次没记过的 key」。已有库里的旧重复不清。finding 同样被重记，不在范围（周报按候选挑一条，重复不改结果）——未改。变异：去掉去重 → 新测试红
收口尾项 4：ExperimentAnalyzerTests 加 149/150 边界（子集和凑出有答案的行里间隔因子恰 150 / 149，主拟合 n > 200）。变异：门槛改按主拟合的 n → 红
收口尾项 传给后续：README 测试数 2,237；收口闸第 3 条（真机旧快照展开）仍待实机
