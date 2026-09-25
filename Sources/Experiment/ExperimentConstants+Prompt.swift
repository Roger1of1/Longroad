import Foundation
import FocusSession

extension ExperimentConstants {

    /// 走动段开始的一键自评提示与主分析集（规格 9.2；阶段 7 计划 Task 8，裁定 R-P7-9、R-P7-10；审计第 6 项、缺陷 2；核对日期 2026-09-25）。
    ///
    /// 设计：读段 k 的计划终点 = 走动段 k 的开始 = 现有「起身走走」通知的时刻；在那一刻按与臂无关的固定概率 π 提示一键自评
    ///（通知的五个自评动作、app 内走动段的自评条、Live Activity 的按钮，阶段 6 裁定 R-P6-11）。提示与否只取决于会话号、读段号与
    /// 装机种子派生的独立随机流（`ArmRandomizer.promptUniform`），所以「是否被提示」在设计上与臂、与状态都独立（MCAR，Silvia 2014
    /// 计划缺失设计）；主结局只用被提示且在窗内应答的单元（μEMA，Intille 2016）。
    ///
    /// 规格没给数值的标 `// 裁定值，规格未给：<理由>（裁定 R-P7-<n>）`，并列入阶段 7 计划第 9 节校准清单第 50 条。
    public enum Prompt {
        /// 提示概率 π：每个走动段开始都提示（固定、与臂无关）。可降到 0.5，仍是 MCAR（设计上只少一半单元）。
        // 裁定值，规格未给：走动通知本来每段都发，π = 1 零额外打扰（裁定 R-P7-9，owner 采纳原文）。应答率 < 50% 持续 4 周 → 可降到 0.5
        //（校准清单第 50 条；降之前重跑 Task 9 的零假设模拟）。
        public static let probability: Double = 1.0

        /// 应答窗：走动段开始后这么久之内、来源为 `.segmentPrompt` 的自评才算对这次提示的应答；之后到的自评照记，只进敏感性分析。
        // 裁定值，规格未给：走动段 5–10 分钟，通知在通知中心里还会停留；30 分钟 = 最长的走动段 × 3，盖住「走完回来再点」，又不至于把
        // 下一读段读到一半时的回忆当成当下的感受（裁定 R-P7-10；延迟中位 > 15 分 → 窗改 45 分，校准清单第 50 条）。
        public static let responseWindow: TimeInterval = 30 * 60

        /// 有效性门的容差：某因子按臂的完成率之差或应答率之差，置信序列不含 0 且 |差| 超过它 → 该因子停在「还在观察」（原因 attrition）。
        // 裁定值，规格未给：0.10 = 十个百分点；零假设模拟（Task 9）在「停止依赖臂 × 状态」下用它挡住选择偏倚（裁定 R-P7-10）。
        public static let attritionTolerance: Double = 0.10

        /// 能被提示的走动段：只有真正发通知的那些（`FocusConstants.notificationCap`，按时间序取前 8）。实验节奏下一场最多 6 个走动段，
        /// 这条只对不在实验里的长节奏会话起作用（裁定 R-P7-B1）。
        public static let maximumPromptedWalks: Int = FocusConstants.notificationCap
    }
}
