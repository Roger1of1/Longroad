import AppPresentation
import SwiftUI

/// 专注结束弹层的事实行（Field Notebook 样稿 focus-and-feeling p5 的 `dl.facts`、`.facts.three`）：上下各一条印刷横线（the one above
/// left out with `ruleAbove: false`, where the facts open the sheet's card: its edge is above them, 28 November 2026），两到三格并排、
/// 格间一条竖线；每格是小型大写的项名、Reddit Mono 的数 + 单位、一句次要墨的说明。数由 `SessionEndFacts` 给（D-UI-10 第 23 条：
/// 事实行是读数，可以出数字），这里只排版与挑键。
///
/// - 缺省字号下格子等宽并排，最高的那格定行高（竖线从上到下）；无障碍字号下一格一行竖排，不挤、不截断。说明可折行。
/// - 每格读屏连成一句（「Seated, 95 min, 3 stretches」）；「—」不读（说明已经说了为什么没有数）。
struct SessionFactsRow: View {
    let items: [SessionEndFacts.Item]
    /// The printed rule over the row; false where the row is the first thing on its card.
    var ruleAbove: Bool = true

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Columns at the default sizes, one cell per line at accessibility sizes: one set of cells in an `AnyLayout`, not an
    /// `if`/`else` that swaps every cell for a new one when the text size crosses into the accessibility sizes. The audit steps
    /// the text size while it checks for clipped text and reported unnamed clipped texts on this sheet in every round (Mac
    /// close-outs up to 23 October 2026); other projects report such findings from views a size step replaced (see
    /// `RowOrColumnLayout`). Same look in both arrangements as before.
    var body: some View {
        let stacked: Bool = dynamicTypeSize.isAccessibilitySize
        let layout: AnyLayout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        return layout {
            ForEach(items.indices, id: \.self) { index in
                cell(index, stacked: stacked)
            }
        }
        .fixedSize(horizontal: false, vertical: !stacked)
        .overlay(alignment: .top) {
            if ruleAbove {
                FactRule(axis: .horizontal)
            }
        }
        .overlay(alignment: .bottom) {
            // Stacked, every cell draws the rule under it, the last one included.
            if !stacked {
                FactRule(axis: .horizontal)
            }
        }
    }

    /// 样稿：格内上 11、下 12、右 10；第二格起左 12（三格时 10），左边一条竖线。无障碍字号：上下各 11，下面一条横线。
    private func cell(_ index: Int, stacked: Bool) -> some View {
        SessionFactCell(item: items[index])
            .padding(.leading, stacked || index == 0 ? 0 : columnGap)
            .padding(.trailing, stacked ? 0 : 10)
            .padding(.top, 11)
            .padding(.bottom, stacked ? 11 : 12)
            .frame(maxWidth: .infinity, maxHeight: stacked ? nil : .infinity, alignment: .topLeading)
            .overlay(alignment: .leading) {
                if !stacked, index > 0 {
                    FactRule(axis: .vertical)
                }
            }
            .overlay(alignment: .bottom) {
                if stacked {
                    FactRule(axis: .horizontal)
                }
            }
    }

    private var columnGap: CGFloat {
        items.count > 2 ? 10 : 12
    }
}

/// 事实行里的一条印刷细线（横或竖，`--rule`）。
private struct FactRule: View {
    let axis: Axis

    var body: some View {
        Rectangle()
            .fill(NotebookColor.rule.color)
            .frame(
                width: axis == .vertical ? NotebookMetrics.hairline : nil,
                height: axis == .horizontal ? NotebookMetrics.hairline : nil
            )
            .accessibilityHidden(true)
    }
}

/// 事实行的一格：项名、数 + 单位、说明。
private struct SessionFactCell: View {
    let item: SessionEndFacts.Item

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            label
                .notebookText(.factLabel)
                .fixedSize(horizontal: false, vertical: true)
            SessionFactValue(number: number, unit: unit)
                .padding(.top, 5)
            if let note {
                note
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var label: Text {
        switch item {
        case .seated: Text("focus.endSheet.fact.seated")
        case .heartRate: Text("focus.endSheet.fact.heartRate")
        case .afterWalks: Text("focus.endSheet.fact.afterWalks")
        case .session: Text("focus.endSheet.fact.session")
        }
    }

    private var number: SessionFactNumber {
        switch item {
        case .seated(let minutes, _): .plain(minutes)
        case .heartRate(let delta, _): .signed(delta)
        case .afterWalks(.recovered(let minutes, let isAtMost)):
            isAtMost ? SessionFactNumber.atMost(minutes) : SessionFactNumber.plain(minutes)
        case .afterWalks(.slow(let minutes)): .atLeast(minutes)
        case .afterWalks: .dash
        case .session(let minutes, _): .plain(minutes)
        }
    }

    private var unit: Text? {
        switch item {
        case .seated, .session, .afterWalks(.recovered), .afterWalks(.slow): Text("focus.endSheet.unit.minutes")
        case .heartRate: Text("focus.endSheet.unit.bpm")
        case .afterWalks: nil
        }
    }

    private var note: Text? {
        switch item {
        case .seated(_, let stretches):
            stretches == 1 ? Text("focus.endSheet.oneStretch") : Text("focus.endSheet.stretches \(stretches)")
        case .heartRate(_, let relation):
            Self.note(for: relation)
        case .afterWalks(let status):
            Self.note(for: status)
        case .session(_, let ending):
            Self.note(for: ending)
        }
    }

    private static func note(for relation: SessionEndFacts.HeartRateRelation) -> Text {
        switch relation {
        case .above: Text("focus.endSheet.overUsual")
        case .about: Text("focus.endSheet.aboutUsual")
        }
    }

    private static func note(for status: SessionEndFacts.AfterWalks) -> Text {
        switch status {
        case .recovered: Text("focus.endSheet.backToUsual")
        case .slow: Text("focus.endSheet.slowToSettle")
        case .noWalkYet: Text("focus.endSheet.noWalkYet")
        case .walkNotFinished: Text("focus.endSheet.walkNotFinished")
        case .tooSoonToTell: Text("focus.endSheet.tooSoon")
        }
    }

    private static func note(for ending: SessionEndFacts.SessionEnding) -> Text {
        switch ending {
        case .onItsOwn: Text("focus.endSheet.wrappedUp")
        case .timeLimit: Text("focus.endSheet.timeLimit")
        case .byYou: Text("focus.endSheet.endedByYou")
        }
    }
}

/// 一格里的数：整数、带正负号的整数（心率比平常）、「≤ n」（回落的快档上限）、「≥ n」（回落的慢档，可能是下界）或「—」（没有数）。
private enum SessionFactNumber {
    case plain(Int)
    case signed(Int)
    case atMost(Int)
    case atLeast(Int)
    case dash
}

/// 数 + 单位（样稿 `.facts dd b` Reddit Mono 19、`.facts dd` 的单位 Mono 12 次要墨）。数按 app 的语言格式化。
///
/// Laid out by `LabelStampLayout` instead of a fixed-size `HStack`: on one line it looks the same (the unit 3 pt after the
/// number, on its baseline), but the number is offered the whole column, and where the column is too narrow for both (three
/// columns at a larger text size) the unit moves under the number instead of the pair running past the column's edge, which the
/// fixed size allowed (see `LabelStampLayout` for what the audit lab measured about squeezed texts).
private struct SessionFactValue: View {
    let number: SessionFactNumber
    let unit: Text?

    var body: some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 3) {
            numberText
                .notebookText(.factValue)
            if let unit {
                unit
                    .notebookText(.unit)
            }
        }
    }

    @ViewBuilder
    private var numberText: some View {
        switch number {
        case .plain(let value):
            Text(value, format: .number)
        case .signed(let value):
            Text(value, format: .number.sign(strategy: .always(includingZero: false)))
        case .atMost(let value):
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(verbatim: "\u{2264}")
                Text(value, format: .number)
            }
        case .atLeast(let value):
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(verbatim: "\u{2265}")
                Text(value, format: .number)
            }
        case .dash:
            Text(verbatim: "\u{2013}")
                .accessibilityHidden(true)
        }
    }
}

#if DEBUG
/// 预览：读书三格、运动两格、回落还没有走动段与落得慢的两种；浅色与深色各一份。
private struct SessionFactsRowPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SessionFactsRow(items: [
                .seated(minutes: 95, stretches: 3),
                .heartRate(deltaBPM: 8, relation: .above),
                .afterWalks(.recovered(minutes: 5, isAtMost: true)),
            ])
            SessionFactsRow(items: [
                .heartRate(deltaBPM: 22, relation: .above),
                .session(minutes: 48, ending: .onItsOwn),
            ])
            SessionFactsRow(items: [
                .seated(minutes: 22, stretches: 1),
                .heartRate(deltaBPM: 2, relation: .about),
                .afterWalks(.noWalkYet),
            ])
            SessionFactsRow(items: [
                .seated(minutes: 50, stretches: 2),
                .heartRate(deltaBPM: 14, relation: .above),
                .afterWalks(.slow(atLeastMinutes: 20)),
            ])
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, 24)
        .notebookPage(.sheet)
    }
}

#Preview("Session facts, light") {
    SessionFactsRowPreview()
}

#Preview("Session facts, dark") {
    SessionFactsRowPreview()
        .preferredColorScheme(.dark)
}
#endif
