# 实机验证记录

规格第 18 节的清单。每项做完后把结果写在这里 —— 这些数字会回头改动规格里的
参数（重试间隔、CUSUM 的 AR(1) 系数、后台交付频率），所以必须留痕。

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

规格第 18 节。**结算编排器的修正分支假定重算是 SCORED → SCORED 变值。**
若实际会先回退到 `PENDING_SCORE` 并带一个更新的 `updated_at`，该分支会把未打分的
中间态错标成正式结算。第 3 项手动编辑睡眠的那两三天里，记录 `score_state` 的完整变化序列。

- 编辑发生时刻：
- 编辑后第一次轮询读到的 `score_state`：
- 完整变化序列（时刻 → state → updated_at）：
- 是否观察到回退到 `PENDING_SCORE`：□ 是　□ 否
- 若是，`SettlementCoordinator` 的修正分支需补 `scoreState.hasScore` 检查：□ 需要　□ 不需要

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
