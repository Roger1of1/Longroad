import Foundation
import ModelEngine
import VitalsCore

/// 检测器通知的**占位**文案（规格 7.4 四要素；阶段 4 Task 12 规则 C）。定稿在 UI 阶段；这里只保证四要素都落进文字，且不出现
/// 规格 7.4 / 8.5 的禁用词（疾病、风险、死亡、ARL、后验等统计术语、应该、必须）。急性按规格 7.1「文案」列良性原因、明示非医疗判断。
public enum NotificationCopy {

    public static func render(_ facts: NotificationFacts) -> (title: String, body: String) {
        switch facts.layer {
        case .acute: acute(facts)
        case .longTerm, .behavior: weekly(facts)
        }
    }

    // MARK: - 私有

    /// 规格 7.1「文案：按 Apple 做法列出良性原因」。
    private static let benignCauses = "饮酒、旅行、大强度训练、疫苗、月经周期、卧室过热"

    private static func acute(_ facts: NotificationFacts) -> (title: String, body: String) {
        let nights = facts.consecutiveNights ?? EngineParameters.CUSUM.redConfirmationNights
        var body = "睡眠静息心率连续 \(nights) 晚高于你平常的范围。"
        switch facts.cause {
        case .label(let label):
            body += "最可能的原因：\(labelName(label))。其它常见的良性原因：\(benignCauses)。"
        case .covariate(let key):
            body += "可能与\(featureName(key))有关。常见的良性原因：\(benignCauses)。"
        case .commonExternal, nil:
            body += "常见的良性原因：\(benignCauses)。"
        }
        body += "这不是医疗判断。"
        return ("夜间静息心率连续偏高", body)
    }

    private static func weekly(_ facts: NotificationFacts) -> (title: String, body: String) {
        guard let key = facts.featureKey else {
            return ("本周的一件事", facts.action ?? "这周照旧就好。")
        }
        let weeks = facts.windowWeeks ?? AppCoreConstants.Weekly.windowWeeks
        let direction = facts.worsening == false ? "变好" : "变差"
        var body = "\(featureName(key)) \(weeks) 周累计\(direction)，幅度超过了有意义的门槛。"
        if case .covariate(let covariate) = facts.cause {
            body += "同期\(featureName(covariate))也在下降，可能有关。"
        }
        if let action = facts.action {
            body += "这周的一件事：\(action)"
        }
        return ("本周变化", body)
    }

    private static func labelName(_ rawValue: String) -> String {
        switch ContextLabel(rawValue: rawValue) {
        case .training: "前一两天的大强度训练"
        case .late: "昨晚比平常晚睡"
        case .weekend: "周末作息"
        case .travel: "旅行与时差"
        case .luteal: "月经周期的黄体期"
        case .exogenous: "单夜外因（如饮酒）"
        case .transientImmune: "短暂的免疫反应（如疫苗）"
        case nil: "作息变化"
        }
    }

    private static func featureName(_ rawValue: String) -> String {
        switch FeatureKey(rawValue: rawValue) {
        case .lnRMSSD: "夜间心率变异性"
        case .sleepRHR: "睡眠静息心率"
        case .respiratoryRate: "夜间呼吸率"
        case .skinTemp: "皮温"
        case .spo2: "血氧"
        case .vo2Max: "最大摄氧量"
        case .walkingSpeed: "步速"
        case .steps: "步数"
        case .standHours: "站立时长"
        case .sleepOnsetShift: "作息的规律程度"
        case .totalSleepTime: "睡眠时长"
        case nil: "这项指标"
        }
    }
}
