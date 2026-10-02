import Foundation

/// 规格 11.7 只映射的五个 WHOOP Journal 问题：饮酒、晚间咖啡因、旅行、生病、疫苗。
///
/// 按问题原文的关键词认（不区分大小写）：WHOOP 的问题措辞会改版（「Have any alcoholic drinks?」之类），
/// 精确匹配一个版本的原文在下一次改版就会全部丢掉。**关键词是社区导出样本的回忆值，未经实机核实**
///（`docs/field-validation.md` 第 7 项）；核实后只改这里。
public enum JournalQuestion: String, Sendable, Equatable, CaseIterable {
    case alcohol
    case caffeineLate
    case travel
    case sick
    case vaccine

    /// 问题原文 → 五问之一；都不像返回 nil（不导入）。先认疫苗与晚间咖啡因这类更具体的，免得「sick」之类的宽词抢先。
    public static func classify(_ questionText: String) -> JournalQuestion? {
        let text = questionText.lowercased()
        if text.contains("vaccin") { return .vaccine }
        if text.contains("caffeine") && text.contains("late") { return .caffeineLate }
        if text.contains("alcohol") { return .alcohol }
        if text.contains("travel") { return .travel }
        if text.contains("sick") || text.contains(" ill") || text.hasPrefix("ill") { return .sick }
        return nil
    }
}
