import Foundation
import SceneEngine
import SceneRendering
import VitalsCore

/// 锁屏 accessoryInline 的一行（规格 10.6 家族表：「天气 SF Symbol + 坡度词」; since 2 December 2026, D-UI-24: 下坡 / 平地 / 上坡 /
/// 很陡的坡, "Downhill / Flat / Uphill / Very steep"）。
///
/// - 坡面虚线（今晨未打分、临时结算、TRAVEL）时坡度词换成「坡还没定」：虚线在画里是形状，一行字里只能直说，
///   否则 the dashed ground's word (Steady's "Flat", 平地) 会冒充今日值（规格 10.6「绝不用旧值冒充今日值」）。
/// - 天空空白时不给天气符号（规格 10.1「天空平时是空的」）。
/// - 占位时只有「打开 Longroad」；锁定时只有锁定句（「Unlock in Longroad」，阶段 6 Task 11），不给天气符号也不给锁——
///   这一行在锁屏上紧贴系统的日期，多一个符号就挤掉字。
/// - 字按 widget 进程的语言（阶段 5 copy-en）。
public struct SceneWidgetInline: Sendable, Equatable {
    /// SF Symbol；nil = 只有字。
    public let symbol: String?
    public let text: String

    public init(entry: SceneWidgetEntry, language: CopyLanguage) {
        if let placeholder = entry.placeholder {
            symbol = nil
            text = placeholder.message(language: language)
            return
        }
        let parameters = entry.parameters
        text = parameters.sketch.contains(.dashedGround)
            ? SceneVocabulary.slopeNotSet(language: language)
            : SceneVocabulary.slopeWord(parameters.slopeTier, language: language)
        if parameters.sketch.contains(.emptySky) {
            symbol = nil
        } else {
            symbol = parameters.weather.map(SceneSymbols.weather)
        }
    }
}
