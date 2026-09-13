# 实机验证记录

规格第 18 节的清单。每项做完后把结果写在这里 —— 这些数字会回头改动规格里的
参数（重试间隔、CUSUM 的 AR(1) 系数、后台交付频率），所以必须留痕。

## 0. `/v2/cycle?limit=2` 在清晨实际返回什么

**最该先验的一项。这项的结果直接决定 `CycleSelection.latestClosed` 的挑选逻辑对不对。**

WHOOP 的周期是「醒来开始、下次入睡结束」，所以清晨结算要算的是**刚闭合**的那个
周期（昨早 → 今早），而不是今早刚开的进行中周期。当前实现取 `limit=2`，在返回的
记录里挑 `end != nil` 之中 `start` 最大的那条，不依赖数组顺序。若实机发现
「进行中周期根本不存在」或「limit=2 不足以覆盖到已闭合周期」，这段逻辑就得改。

命令（起床后 10 分钟内、且在触发结算之前跑）：

    python3 tools/whoop_probe.py raw "/v2/cycle?limit=2"

（`raw` 子命令复用 `WHOOP_TOKEN_JSON` 里的令牌，必要时自动刷新。）

- 日期与本地时刻：
- 返回条数：___
- 第 1 条：`id` ___　`start` ___　`end` ___（是否为 null：□ 是　□ 否）
- 第 2 条：`id` ___　`start` ___　`end` ___（是否为 null：□ 是　□ 否）
- 排列顺序：□ 按 start 降序（新的在前）　□ 按 start 升序　□ 其它 ___
- 「进行中周期」（`end` 为 null）是否真的存在：□ 是　□ 否
- 若不存在：清晨这一刻最新的一条是否就是昨夜那个已闭合周期：□ 是　□ 否
- 连续观察 ≥3 个清晨，排列顺序是否稳定：□ 稳定　□ 不稳定
- 结论：
  - □ 现有挑选逻辑正确，无需改动
  - □ 需要改 `limit`（实际需要 ___ 条才能覆盖到已闭合周期）
  - □ 需要改挑选条件（说明：___）

## 1. WHOOP 令牌端点是否接受纯 PKCE

命令：

    export WHOOP_CLIENT_ID=...
    export WHOOP_REDIRECT_URI="dualvitals://whoop/callback"
    python3 tools/whoop_probe.py pkce-test

- 日期：
- (a) 无 secret 的授权码交换：状态码 ___，响应体 ___
- (b) 无 secret 的 refresh：状态码 ___，响应体 ___
- (c) 同一 refresh_token 连用两次：第二次状态码 ___
- 结论：□ 可以去掉 secret　□ 必须保留 secret

## 2. Developer Dashboard 的公共客户端申请

- 提交日期：
- 回复日期：
- 结果：

## 3. 起床到 SCORED 的延迟分布

命令：

    python3 tools/whoop_probe.py poll 5    # 连续 ≥10 天
    python3 tools/whoop_probe.py summarize

- 观察天数：
- 中位延迟：___ 分钟
- p90 延迟：___ 分钟
- 是否观察到 PENDING_SCORE 阶段：□ 是　□ 否（直接从 404 跳到 SCORED）
- 手动编辑睡眠的那 2 到 3 天，`updated_at` 变化延迟：___
- 据此修订 `RetrySchedule` 的三档间隔：

## 3b. 编辑睡眠时 `score_state` 是否回退到 PENDING_SCORE

规格第 18 节。修正分支现在已经**先行**加了 `scoreState.hasScore` 检查：重算后若
`score_state` 回退到 `PENDING_SCORE`，编排器不作废派生状态、也不写正式结算，而是
落到「尚未打分」分支等重试。这项实机验证仍要做 —— 它决定这个分支平时是不是死路，
也决定重试间隔是否够用。第 3 项手动编辑睡眠的那两三天里，记录 `score_state` 的完整变化序列。

- 编辑发生时刻：
- 编辑后第一次轮询读到的 `score_state`：
- 完整变化序列（时刻 → state → updated_at）：
- 是否观察到回退到 `PENDING_SCORE`：□ 是　□ 否
- 若是，回退到重新 SCORED 花了多久：___（用来核对 `RetrySchedule` 的间隔够不够）
- 若否，修正分支的 `hasScore` 检查是纯保险，保留即可

## 4. 夜间静息心率残差的 AR(1) 系数

- 样本夜数：
- 估计的 φ：
- 用于阶段 2 的 CUSUM 阈值模拟校准。

## 5. Apple HRV 类型的采样时段与含义

真机读 `heartRateVariabilityRMSSD` 与 `heartRateVariabilitySDNN` 各 7 天。

- RMSSD 样本数/天：
- 样本时间分布（日间/夜间）：
- 与心率 app 显示值的对照：
- 结论：RMSSD 是否等于 Recovery HRV：

## 5b. Apple Watch 与 iPhone 的 `HKSource.bundleIdentifier` 实际形态

**这一项判错会让整条步速通道无声消失。** `SourceAllowlist` 把 `com.apple.Health`
判成 iPhone、`com.apple.health.` 前缀判成手表；真机上两者可能都是
`com.apple.health.<UUID>` 形式。若判错，白名单只允许 iPhone 的 `walkingSpeed`
会拿到空来源 → 谓词恒假 → 日聚合静默返回空、最新步速静默返回 nil，
**没有任何错误、没有任何日志**。

真机跑 `HKSourceQuery`，把每个量的来源原样打印出来。

- `stepCount` 的全部来源 bundleIdentifier：
- `walkingSpeed` 的全部来源 bundleIdentifier：
- `restingHeartRate` 的全部来源 bundleIdentifier：
- iPhone 自身写入的来源标识形态：
- Apple Watch 写入的来源标识形态：
- WHOOP 写入的来源标识形态（规格假设 `com.whoop.iphone`）：
- `SourceAllowlist` 的判别规则是否需要修改：□ 否　□ 是，改成 ___

## 6. HealthKit 后台交付

带 background-delivery entitlement 的测试 app 跑 ≥7 天。

- WHOOP 写入 Health 睡眠的时刻（相对起床）：
- 观察者被唤醒的时刻：
- 锁定状态下能否读到：□ 能　□ 不能
- `sleepAnalysis` 的 `.immediate` 是否生效：□ 是　□ 否（实际频率 ___）

## 7. WHOOP 数据导出的 CSV 列头

- `journal_entries.csv` 实际列头：
- 与规格假设（Cycle start time / Cycle end time / Cycle timezone / Question text / Answered yes / Notes）是否一致：

## 8. 皮温的夜间个体内标准差

- 观察夜数：
- 个体内 SD：___ °C
- 对卧室温度的敏感度（若可观察）：

## 9. `transferCurrentComplicationUserInfo` 的当日预算

v1.1 的 Watch 复杂功能之前要摸清。

- 实测当日可用次数：
- 用尽后的降级行为：
- 对"每天早上一次推送"的够用性结论：

## 10. Keychain 原语的真机行为

单测环境没有 Keychain 权限，状态映射虽已抽成纯函数锁住，但真机路径从未跑过。

- 首次写入（`SecItemAdd`）：状态码 ___
- 覆盖写入（`SecItemUpdate` 路径）：状态码 ___
- 设备锁定状态下读取（`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`）：能否读到 ___
- 重装 app 后是否仍能读到：□ 能　□ 不能
- 后台刷新任务里读取是否遇到 `errSecInteractionNotAllowed`：□ 是　□ 否
