import Foundation
import VitalsCore

/// The methods page of the public build (public release scope, docs/plans/2026-10-22-public-release-apple-watch-only.md, section 4):
/// Apple Watch is the only night-data source and no screen names WHOOP. Same topics, same order and same numbers as `sections`;
/// only the paragraphs that name WHOOP are rewritten for Apple Watch nights or dropped (the WHOOP Journal import is not in that
/// build). `MethodsContentTests` checks that no public paragraph names WHOOP in either language and that every replaced paragraph
/// still exists in `sections` (so an edit there cannot silently bring WHOOP back).
extension MethodsContent {

    /// The sections for this build: `sections` with WHOOP, `publicSections` without.
    public static func buildSections(whoopAvailable: Bool) -> [MethodsSection] {
        whoopAvailable ? sections : publicSections
    }

    /// `sections` with `publicReplacements` applied.
    public static let publicSections: [MethodsSection] = sections.map { section in
        let paragraphs: [LocalizedCopy] = section.paragraphs.compactMap { paragraph in
            guard let replacement = publicReplacements[paragraph.en] else { return paragraph }
            return replacement
        }
        return MethodsSection(topic: section.topic, title: section.title, paragraphs: paragraphs)
    }

    /// Paragraphs of `sections` that name WHOOP, keyed by their English text: the public wording, or nil to drop the paragraph.
    public static let publicReplacements: [String: LocalizedCopy?] = [
        // Where the numbers come from: the night data is Apple Watch's.
        "WHOOP: daily recovery (overnight HRV, sleeping resting heart rate, respiratory rate, skin temperature), sleep, and cycle records, pulled to this iPhone through WHOOP's official API.":
            LocalizedCopy(
                en: "Apple Watch at night: overnight HRV, sleeping resting heart rate, respiratory rate, wrist temperature, and sleep, read from Apple Health on this iPhone. Wear the watch to bed; a night without it counts as missing.",
                zhHans: "夜里的 Apple Watch：夜间 HRV、睡眠静息心率、呼吸率、手腕温度与睡眠，从这台手机上的 Apple 健康读取。睡觉时戴着手表；没戴的那一夜按缺失算。"
            ),
        // Where each coefficient comes from: the Gompertz slope comparison.
        "Gompertz slope b = 0.09 per year: adult mortality rises about 8–10% per year, so a hazard difference of about 9% ≈ 1 year (sensitivity range 8.5–10%). Spiegelhalter and WHOOP use 0.10, PhenoAge uses 0.0917, and historical Gompertz fits give about 0.08; this app takes the middle value.":
            LocalizedCopy(
                en: "Gompertz slope b = 0.09 per year: adult mortality rises about 8–10% per year, so a hazard difference of about 9% ≈ 1 year (sensitivity range 8.5–10%). Spiegelhalter uses 0.10, PhenoAge uses 0.0917, and historical Gompertz fits give about 0.08; this app takes the middle value.",
                zhHans: "Gompertz 斜率 b = 0.09 / 年：成人死亡率每年上升约 8–10%，所以约 9% 的风险差 ≈ 1 岁（敏感性范围 8.5–10%）。Spiegelhalter 取 0.10，PhenoAge 取 0.0917，历史 Gompertz 拟合约 0.08，这里取中值。"
            ),
        // Reference population: where the sleeping resting heart rate reference points come from.
        "The sleeping resting heart rate reference points (60 bpm for men, 64 for women) come from WHOOP's healthspan thresholds, not population medians; you can change them in Settings.":
            LocalizedCopy(
                en: "The sleeping resting heart rate reference points (60 bpm for men, 64 for women) come from a wearable maker's published healthspan thresholds, not population medians; you can change them in Settings.",
                zhHans: "睡眠静息心率的参照点（男 60、女 64 bpm）来自一家可穿戴设备厂商公布的 healthspan 阈值，不是人群中位数；设置页可以改。"
            ),
        // Alcohol isn't recorded: no Journal, and no Journal import in the public build.
        "Alcohol is one of the largest unobserved influences on overnight HRV and resting heart rate, but WHOOP's API doesn't provide Journal entries. So the coefficients in the model can only be called associations.":
            LocalizedCopy(
                en: "Alcohol is one of the largest unobserved influences on overnight HRV and resting heart rate, and the app has no record of it. So the coefficients in the model can only be called associations.",
                zhHans: "饮酒是影响夜间 HRV 与静息心率最大的未观测因素之一，app 里没有它的记录。所以模型里的系数只能称为「关联」。"
            ),
        "You can import journal_entries.csv from a WHOOP data export in Settings for after-the-fact analysis; it doesn't change the passive daily flow.":
            nil,
        // Moving to a new phone.
        "If you don't import, your baselines, daily results, and focus history start over on the new phone; the original data in WHOOP and the Health app isn't affected.":
            LocalizedCopy(
                en: "If you don't import, your baselines, daily results, and focus history start over on the new phone; the original data in the Health app isn't affected.",
                zhHans: "不导入的话，新手机上的基线、结算与专注记录从头开始；健康 app 里的原始数据不受影响。"
            ),
        // Sleep regularity is slightly overestimated: the same limitation holds for Apple Watch nights.
        "The Sleep Regularity Index (SRI) is based on whether you're asleep or awake at the same minute on consecutive days. WHOOP's API only gives the start and end of each sleep, not the times you woke during the night, so those awake minutes are counted as sleep and SRI comes out slightly high.":
            LocalizedCopy(
                en: "The Sleep Regularity Index (SRI) is based on whether you're asleep or awake at the same minute on consecutive days. The app uses only the start and end of each sleep, not the times you woke during the night, so those awake minutes are counted as sleep and SRI comes out slightly high.",
                zhHans: "睡眠规律性指数（SRI）按「相邻两天同一分钟是否同为睡着或醒着」计算。app 只用整段睡眠的起止，不用夜里醒来的片段，所以夜间醒着的那些分钟被当成睡着，SRI 会略高估。"
            ),
    ]
}
