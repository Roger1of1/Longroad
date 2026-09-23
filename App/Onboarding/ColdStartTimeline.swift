import SwiftUI

/// 冷启动时间线（规格 14 的通俗版）。
struct ColdStartTimeline: View {
    private static let rows: [(when: String, what: String)] = [
        ("第 1–4 周", "小人是线稿（校准中）；位置从第一天起就跟着你的步数走。"),
        ("第 4 周起", "坡度开始按你自己的常态画。"),
        ("第 6 周起", "28 天的滚动平均开始可用。"),
        ("夜间数据满 21 晚、VO2 max 满 3 次、睡眠规律性与步速各满 4 周", "点小人才会显示年龄差值，之前显示「校准中」。"),
        ("第 27 周起", "开始判断长期变化。"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Self.rows, id: \.when) { row in
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.when).font(.subheadline.bold())
                    Text(row.what).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }
}
