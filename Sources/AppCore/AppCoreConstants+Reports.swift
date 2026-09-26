import Foundation
import ModelEngine

extension AppCoreConstants {

    // MARK: - 阶段 7 数据产品（`InsightsService`，Task 19 起）

    public enum Reports {
        /// 报告一步（补齐当天的报告、升版后重算历史）最多等多久，秒（`TriggerHub`，与动作一步同一模式）。
        // 裁定值，规格未给：与 `Action.stepTimeout` 同一理由——它排在场景刷新之前，挂住时不能让画面跟着挂住；日常只是读几条事件、
        // 补一条，毫秒级；升版那天的历史重算可能超时，超时即往下走，在飞的那次由通行证持有、跑完为止（报告照样落）。（2026-09-25）
        public static let stepTimeout: TimeInterval = 5

        /// 数据说明「换了设备」：报告日之前多少天内登记过 WHOOP 更换就在报告里说一句。取 SWC 带的建立窗（28，引用不复制）：带在更换
        /// 那一行重置、至少 14 个有效夜才重新建立，过了这个窗带已整段按新设备的夜算。
        public static let deviceChangeNoteDays = EngineParameters.SWC.establishmentWindowCycles

        /// 「查过历史报告的版本」记号在 App Group defaults 里的键（`InsightsService` 升版重算：内容是 ModelEngine / AgeEngine / Insights
        /// 三个版本，与当前相同就不再整表读历史；风险名单审查第 7 条）。导入备份时清掉（备份可能带进旧版本的报告，`BackupImport.run`），
        /// 删除全部数据时随整个域清掉。
        public static let historyCheckedDefaultsKey = "insights.historyCheckedVersions"
    }
}
