import AppCore
import AppPresentation
import FocusSession
import SceneEngine
import SwiftUI
import VitalsCore

/// 走动节奏表（规格 10.5 节奏表「可在设置页改」；样稿 `p-rhy`）：页眉「Settings」、标题「Walk rhythm」、导语（读多久起身、走多久；坡越陡读得越短、
/// 走得越久）；图例（墨线 = 读段、钢笔蓝粗线 = 走动段，按一小时的比例画）；平 → 陡四块，每块页边栏一个坡的记号（今天那一档墨色、套铅笔圈，
/// 其余 `ink-3`）、小型大写的「Flat · Go」+「Today」+ 这一档一轮的小图；两行「Reading」「Walk break」各一个印出来的步进器（Shorter / Longer），
/// 改过的那一行名字后面一个「Default 50」小注，改过的一块多一个「Restore default」；页尾一条页边注：改过的那一档不参加个人实验。
///
/// 分钟数是动作参数，不是度量（规格 10.6「无数字原则」的定义），设置页可以写数字。范围与步长、改了只写那一格、复原删覆盖都在 `RhythmTableModel`；
/// 每一档的默认（规格表，加上个人比较已定案的赢家）是 `RhythmTableModel.standard(for:)`。读屏：每块是一个以档名为标签的容器；每行名字与分钟当一句读，两个步进键各有名字。
///
/// Each tier is one card (D-UI-15 carried to settings, 28 October 2026), 12 pt apart; the legend above them and the page's note
/// below them stay on the pad (they are about the whole table, not one tier).
struct RhythmSettingsScreen: View {
    @State private var model: RhythmTableModel
    let todayTier: StatusTier?

    init(model: RhythmTableModel, todayTier: StatusTier?) {
        _model = State(initialValue: model)
        self.todayTier = todayTier
    }

    var body: some View {
        IndexPage(
            backLabel: Text("common.settings"),
            title: Text("settings.rhythm.title"),
            lead: Text("settings.rhythm.lead"),
            identifier: AccessibilityID.Settings.rhythmScreen
        ) {
            RhythmLegend()
                .padding(.top, 2)
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, 22)
            ForEach(RhythmTableModel.tiers, id: \.self) { tier in
                RhythmTierBlock(model: model, tier: tier, isToday: tier == todayTier)
                    .padding(.top, NotebookMetrics.pieceSpacing)
            }
            MarginNote(mark: .info, text: Text("settings.rhythm.note"))
        }
    }
}

/// 一档的一块：页边栏的坡记号、档名 + today + 一轮的小图，两行步进，改过时「Restore default」。On its own card: the glyph in the
/// card's left column, widened to the text column (16-72 pt, centred at 44) so today's pencil ring keeps clear of the card's edge
/// and of the name.
private struct RhythmTierBlock: View {
    let model: RhythmTableModel
    let tier: StatusTier
    let isToday: Bool

    /// The tier's card: a constant per tier (go 10, steady 8, care 6, recover 4).
    private var cardSeed: Int { 4 + 2 * tier.rawValue }

    var body: some View {
        let rhythm: Rhythm = model.rhythm(for: tier)
        let standard: Rhythm = model.standard(for: tier)
        NotebookCard(seed: cardSeed, top: 10, bottom: 4, endsWithRuledRow: true) {
            HStack(alignment: .center, spacing: 0) {
                TierGlyph(tier: tier, isToday: isToday)
                    .frame(width: NotebookMetrics.textLeading - NotebookMetrics.pieceInset)
                    .padding(.leading, NotebookMetrics.pieceInset)
                head(rhythm)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.bottom, 4)
            NotebookRule()
            RhythmStepperRow(
                title: Text("settings.rhythm.reading"),
                minutes: rhythm.readingMinutes,
                standardMinutes: standard.readingMinutes,
                range: model.readingRange,
                step: model.readingStep
            ) { minutes in
                model.setReadingMinutes(minutes, for: tier)
            }
            RhythmStepperRow(
                title: Text("settings.rhythm.walking"),
                minutes: rhythm.walkingMinutes,
                standardMinutes: standard.walkingMinutes,
                range: model.walkingRange,
                step: 1
            ) { minutes in
                model.setWalkingMinutes(minutes, for: tier)
            }
            if model.isOverridden(tier) {
                RuledActions {
                    Button {
                        model.resetToDefault(tier)
                    } label: {
                        Text("settings.rhythm.reset")
                    }
                    .buttonStyle(.notebookLink(.regular))
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(headText)
    }

    /// The tier name, "Today" right after it, and the cycle mark at the right edge, at least 24 pt after them (the 9 pt spacing
    /// on both sides of the 6 pt `Spacer` it first had): two `LabelStampLayout`s, so neither the mark nor "Today" squeezes the
    /// name; when they do not fit, each goes under the name instead. Beside the fixed-size mark in an `HStack` the name wrapped
    /// in the pseudo-language and the audit flagged it, in English too ("Gentle · Steady"; Mac close-outs of 22 and 23 October
    /// 2026; see `LabelStampLayout` for the audit lab's result).
    private func head(_ rhythm: Rhythm) -> some View {
        LabelStampLayout(alignment: .center, gap: 24, placement: .lineEnd) {
            LabelStampLayout(alignment: .center, gap: 9) {
                headText
                    .notebookText(.sectionCaption)
                    .fixedSize(horizontal: false, vertical: true)
                if isToday {
                    Text("settings.rhythm.today")
                        .notebookText(.stamp)
                }
            }
            CycleMark(reading: rhythm.readingMinutes, walking: rhythm.walkingMinutes)
        }
        .padding(.trailing, NotebookMetrics.trailingGutter)
        .frame(minHeight: 24)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// 档名（样稿 p-rhy「Flat · Go」）：坡名 · 档名，两个词就是 Recovery 那一页的字（`ReadoutText`，只在那里写一次）。
    private var headText: Text {
        let slope = SlopeTier(tier: tier)
        return Text("settings.rhythm.tierHead \(Text(ReadoutText.tierSlopeWord(slope))) \(Text(ReadoutText.recoveryWord(slope)))")
    }
}

/// 页边栏里坡的记号（34 × 21）：今天那一档墨色、套铅笔圈（42 × 28 plus the ring's own 3 / 2, so 48 × 32: 4 pt clear of the
/// card's edge and of the name, D-UI-15），其余 `ink-3`。装饰，读屏不读（档名在旁边）。
private struct TierGlyph: View {
    let tier: StatusTier
    let isToday: Bool

    var body: some View {
        MarkImage(.tier(SlopeTier(tier: tier)))
            .frame(width: 34, height: 21)
            .foregroundStyle(isToday ? NotebookColor.ink.color : NotebookColor.ink3.color)
            .frame(width: 42, height: 28)
            .pencilCircled(isToday)
            .accessibilityHidden(true)
    }
}

/// 一行步进（样稿 `.ln` + `.stp`）：名字（改过时后面「Default 50」）、点线引导、分钟数（Reddit Mono + 小号 min）、印出来的步进器；
/// 名字与分钟读屏当一句读（「Reading, 40 min」），步进的两个键各有名字（Shorter / Longer），到边界不可点。辅助功能字号下与 `RuledRow`
/// 一样上下叠：名字与分钟在上、步进器在下，不画点线（不挤扁名字）。
private struct RhythmStepperRow: View {
    let title: Text
    let minutes: Int
    let standardMinutes: Int
    let range: ClosedRange<Int>
    let step: Int
    let onChange: (Int) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        line
            .padding(.vertical, 5)
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, NotebookMetrics.trailingGutter)
            .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
            .overlay(alignment: .bottom) {
                NotebookRule()
            }
    }

    /// 一行的内容：常规字号名字 · 点线 · 步进器；辅助功能字号上下叠、不画点线。
    ///
    /// The name and minutes rank between the stepper and the leader (`RuledRow`'s rule, `nameLayoutPriority`): the leader, which
    /// stretches without limit, only gets what they leave. At the same rank the leader took an equal share of the line, and the
    /// name was offered so little that "Reading" broke mid-word into "Readin / g" and "走动段" into "走动 / 段" at the default
    /// text size (Mac round of 2 November 2026, `settings-rhythm_en`, `settings-rhythm_zh-Hans`).
    @ViewBuilder
    private var line: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                label
                stepper
            }
            .padding(.vertical, 5)
        } else {
            HStack(alignment: .center, spacing: 6) {
                label
                    .layoutPriority(Self.labelLayoutPriority)
                DottedLeader()
                    .stroke(NotebookColor.ink3.color.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0, 3.5]))
                    .frame(minWidth: 10, maxWidth: .infinity)
                    .frame(height: 1.5)
                    .accessibilityHidden(true)
                stepper
                    .layoutPriority(1)
            }
        }
    }

    /// The name's layout priority on the line: below the stepper's 1, above the leader's 0 (as `RuledRow`'s name).
    private static var labelLayoutPriority: Double { 0.5 }

    private var stepper: NotebookStepper {
        NotebookStepper(
            canDecrease: minutes > range.lowerBound,
            canIncrease: minutes < range.upperBound,
            onDecrease: { onChange(max(minutes - step, range.lowerBound)) },
            onIncrease: { onChange(min(minutes + step, range.upperBound)) }
        )
    }

    /// 名字、「Default 50」、分钟：常规字号一行；辅助功能字号各占一行（不把名字挤扁）。读屏当一句读。The element carries
    /// `settings.rhythm.rowLabel`: the UI tests check that every such label keeps to one line at the default text size
    /// (`LayoutDefectTests`).
    private var label: some View {
        labelStack
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue(Text("settings.rhythm.minutes \(minutes)"))
            .accessibilityIdentifier(AccessibilityID.Settings.rhythmRowLabel)
    }

    @ViewBuilder
    private var labelStack: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                name
                minutesValue
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                name
                    .layoutPriority(1)
                minutesValue
                    .fixedSize()
            }
        }
    }

    /// The name and, when changed, its "Default 50" note: the note follows the name when both fit and goes under it when they
    /// do not (`LabelStampLayout`, as `RuledRow`'s name and note), so neither squeezes the other into a column narrower than a
    /// word ("Walk break" beside "Default 5" left the note 36 pt). A row at its default is the name alone, so the minutes stay
    /// 8 pt after it as before. The minutes never wrap (a number and "min").
    @ViewBuilder
    private var name: some View {
        if minutes != standardMinutes {
            LabelStampLayout(alignment: .firstTextBaseline, gap: 8) {
                titleText
                Text("settings.rhythm.default \(standardMinutes)")
                    .notebookText(.stamp)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            titleText
        }
    }

    private var titleText: some View {
        title
            .notebookFont(NotebookFont.lead)
            .foregroundStyle(NotebookColor.ink.color)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var minutesValue: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(minutes, format: .number)
                .notebookText(.settingValue)
            Text("settings.rhythm.minUnit")
                .notebookText(.unit)
        }
    }
}

/// 印出来的步进器（样稿 `.stp`）：36 高的 `edge` 色外框、圆角 4，里面两个 44 × 44 的钢笔蓝键（`minus` / `plus` 20 pt），中间一道竖线；
/// 不可点时 `ink-3` .45。
private struct NotebookStepper: View {
    let canDecrease: Bool
    let canIncrease: Bool
    let onDecrease: () -> Void
    let onIncrease: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            StepperKey(mark: .minus, label: Text("settings.rhythm.shorter"), action: onDecrease)
                .disabled(!canDecrease)
            Rectangle()
                .fill(NotebookColor.edge.color)
                .frame(width: NotebookMetrics.hairline, height: 28)
                .accessibilityHidden(true)
            StepperKey(mark: .plus, label: Text("settings.rhythm.longer"), action: onIncrease)
                .disabled(!canIncrease)
        }
        .frame(height: 36)
        .overlay {
            RoundedRectangle(cornerRadius: NotebookMetrics.buttonCornerRadius)
                .strokeBorder(NotebookColor.edge.color, lineWidth: NotebookMetrics.hairline)
                .allowsHitTesting(false)
        }
        .padding(.leading, 8)
    }
}

/// 步进器的一个键：44 × 44 的点击区，20 pt 的记号；按下垫 `pen-wash`。
private struct StepperKey: View {
    let mark: NotebookMark
    let label: Text
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 20

    var body: some View {
        Button(action: action) {
            MarkImage(mark)
                .frame(width: iconSize, height: iconSize)
                .frame(width: NotebookMetrics.minimumHitTarget, height: NotebookMetrics.minimumHitTarget)
        }
        .buttonStyle(StepperKeyStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(AccessibilityID.Settings.rhythmStepperKey)
    }
}

private struct StepperKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        StepperKeyBody(configuration: configuration)
    }
}

private struct StepperKeyBody: View {
    let configuration: ButtonStyleConfiguration

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .foregroundStyle(isEnabled ? NotebookColor.pen.color : NotebookColor.ink3.color.opacity(0.45))
            .background {
                Rectangle()
                    .fill(configuration.isPressed ? NotebookColor.penWash.color : Color.clear)
            }
            .contentShape(.rect)
    }
}

/// 一轮的小图（样稿 `markCycle(r, w)`：84 × 12；底线、墨色 2 pt 的读段、空 2、钢笔蓝 3.5 pt 的走动段，一小时 = 80）。装饰，读屏不读。
private struct CycleMark: View {
    let reading: Int
    let walking: Int

    var body: some View {
        ZStack {
            CycleSegment(from: 1, to: 83)
                .stroke(NotebookColor.rule.color, lineWidth: NotebookMetrics.hairline)
            CycleSegment(from: 1, to: readingEnd)
                .stroke(NotebookColor.ink.color, lineWidth: 2)
            CycleSegment(from: min(readingEnd + 2, 83), to: walkEnd)
                .stroke(NotebookColor.pen.color, lineWidth: 3.5)
        }
        .frame(width: 84, height: 12)
        .accessibilityHidden(true)
    }

    private var readingEnd: CGFloat {
        min(1 + CGFloat(reading) * 80 / 60, 83)
    }

    private var walkEnd: CGFloat {
        min(readingEnd + 2 + CGFloat(walking) * 80 / 60, 83)
    }
}

/// 小图的一段横线（框正中，从 `from` 到 `to`，单位是点）。
private struct CycleSegment: Shape {
    let from: CGFloat
    let to: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + from, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.minX + max(from, to), y: rect.midY))
        return path
    }
}

/// 图例（样稿 `.legend`）：墨线「Reading」、钢笔蓝粗线「Walk break」、「drawn to a one-hour scale」；一行放不下就竖排。
/// One set of items in `RowOrColumnLayout`, not a `ViewThatFits` with two copies (see `RowOrColumnLayout`).
private struct RhythmLegend: View {
    var body: some View {
        RowOrColumnLayout(rowSpacing: 14, columnSpacing: 4) {
            items
        }
    }

    @ViewBuilder
    private var items: some View {
        LegendItem(color: NotebookColor.ink, thickness: 2, text: Text("settings.rhythm.reading"))
        LegendItem(color: NotebookColor.pen, thickness: 3.5, text: Text("settings.rhythm.walking"))
        Text("settings.rhythm.scale")
            .notebookFont(NotebookFont.legend)
            .foregroundStyle(NotebookColor.ink2.color)
    }
}

private struct LegendItem: View {
    let color: NotebookColor
    let thickness: CGFloat
    let text: Text

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            Capsule()
                .fill(color.color)
                .frame(width: 18, height: thickness)
                .accessibilityHidden(true)
            text
                .notebookFont(NotebookFont.legend)
                .foregroundStyle(NotebookColor.ink2.color)
        }
    }
}

extension AppEnvironment {
    /// The walk-rhythm table as a session would use it now: the person's own times, else the hill's, with what the personal comparison
    /// has settled in it.
    var rhythmTable: RhythmTableModel {
        RhythmTableModel(settings: self, modes: ExperimentWiring.lifecycle(defaults: defaults))
    }
}
