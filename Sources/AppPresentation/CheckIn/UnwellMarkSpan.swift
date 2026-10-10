import Foundation
import VitalsCore

/// 打卡页「身体不适」那一行的结束日（Field Notebook 样稿 focus-and-feeling p6「on since Oct 9 · ends by itself Oct 23」）。纯函数，
/// 只 import 纯包（云端探测包编译、跑测试）。
///
/// 进行中的标签自己结束在开始那天起的第 `UserStateTag.maximumOpenDays` 天（含开始那天；与 `UserStateTag.effectiveLastDay` 的上限
/// 同一个算法——样稿的 10 月 9 日 → 23 日多算了一天，是示例数据）。已填了结束日的取结束日（不早于开始日）。
public enum UnwellMarkSpan {

    /// 这段「身体不适」最后覆盖的那一天（当地日零点）。日子按 `calendar` 加（与标签的开始日同一个时区）。
    public static func endsBy(_ tag: UserStateTag, calendar: Calendar) -> Date {
        tag.effectiveLastDay(today: .distantFuture, calendar: calendar)
    }
}
