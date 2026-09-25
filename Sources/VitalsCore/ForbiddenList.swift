import Foundation

/// 文案禁用表（阶段 5 copy-en，裁定 R-P5-A7；规格 8.5 与其英文部分）。三张表的适用范围不同，由调用方（各区域的目录测试）选：
///
/// | 表 | 用在 |
/// |---|---|
/// | `wellness` | 全部文案，含方法页；唯一例外是免责句（它必须说「非医疗器械」） |
/// | `tone` | 动作、巩固句、字幕系统状态句、通知、组件与会话句（规格 8.5、7.4） |
/// | `statistics` | 方法页以外的全部（规格 7.4、10.6：统计术语只在方法页出现） |
public enum ForbiddenList: String, Sendable, CaseIterable {
    /// FDA 一般健康（general wellness）口径：不出现疾病或病症名，不出现诊断 / 治疗 / 治愈 / 预防类动词。
    case wellness
    /// 规格 8.5 的语气禁用词（应该 / 必须 / 风险 / 死亡 / 疾病 / 你的年龄增加了）与英文对应。
    case tone
    /// 统计术语与「微生命」（规格 7.4、10.6）。
    case statistics

    /// 这张表在 `language` 下的词。英文按整词（含词组）不分大小写匹配，中文按子串匹配（`CopyRules.forbiddenHits`）。
    public func terms(_ language: CopyLanguage) -> [String] {
        switch (self, language) {
        case (.wellness, .en):
            [
                "infection", "infections", "infectious", "illness", "illnesses", "ill", "sick", "sickness", "disease", "diseases",
                "flu", "influenza", "cold", "colds", "covid", "coronavirus", "fever", "feverish", "hypertension", "afib",
                "atrial fibrillation", "arrhythmia", "apnea", "diabetes", "cancer", "depression", "insomnia", "disorder",
                "syndrome", "symptom", "symptoms", "diagnose", "diagnoses", "diagnosed", "diagnosis", "diagnostic", "medical",
                "medicine", "medication", "clinical", "patient", "treat", "treats", "treated", "treating", "treatment", "cure",
                "cures", "cured", "curing", "prevent", "prevents", "prevented", "preventing", "prevention", "acute",
            ]
        case (.wellness, .zhHans):
            [
                "疾病", "生病", "病症", "感染", "流感", "感冒", "新冠", "发烧", "发热", "高血压", "房颤", "心律失常", "呼吸暂停",
                "糖尿病", "癌", "抑郁", "失眠", "症状", "诊断", "医疗", "医学", "治疗", "治愈", "预防", "患者",
            ]
        case (.tone, .en):
            [
                "should", "must", "risk", "risks", "risky", "death", "die", "dies", "dying", "mortality", "deadly", "disease",
                "your age increased", "your age went up", "you aged",
            ]
        case (.tone, .zhHans):
            ["应该", "必须", "风险", "死亡", "疾病", "你的年龄增加了"]
        case (.statistics, .en):
            ["arl", "posterior", "confidence sequence", "microlife", "microlives"]
        case (.statistics, .zhHans):
            ["ARL", "后验", "置信序列", "微生命"]
        }
    }
}
