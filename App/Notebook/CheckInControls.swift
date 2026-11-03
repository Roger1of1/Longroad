import AppPresentation
import Insights
import SceneRendering
import SwiftUI
import VitalsCore

// 打卡页（`CheckInSheet`）的三样小件（Field Notebook 样稿 focus-and-feeling p6）：精力的五个印刷小方框、「身体不适」那一行勾选框、
// 今天已经记过的那一条。只排版，判定都在 `CheckInModel`。

/// 一个印刷的小方框（样稿 `.tk .box`、`.flag .tkbox`：22 × 22、1 pt 的 ink-3 细边、圆角 2），勾上时钢笔蓝的 `check`
///（30 × 30，压在框的右上，像随手打的勾）。装饰，读屏读外面的按钮。Filled with the card's colour (the check-in's boxes sit on its cards
/// since 28 October 2026, D-UI-15), so the energy scale's rule stops at each box.
struct CheckInTickBox: View {
    let isTicked: Bool
    let size: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(NotebookColor.piece.color)
            .overlay {
                RoundedRectangle(cornerRadius: 2)
                    .strokeBorder(NotebookColor.ink3.color, lineWidth: NotebookMetrics.hairline)
            }
            .frame(width: size, height: size)
            .overlay {
                if isTicked {
                    MarkImage(.check)
                        .foregroundStyle(NotebookColor.pen.color)
                        .frame(width: size * 30 / 22, height: size * 30 / 22)
                        .offset(x: size * 3 / 22, y: -size * 5 / 22)
                }
            }
            .accessibilityHidden(true)
    }
}

/// 精力（样稿「And your energy?」：一条印刷横线上五个小方框，点一个打勾、再点一次擦掉；下面一行两端是「Dragging」「Full of energy」，
/// 中间是选中的那个词，钢笔蓝）。五个方框各是一个按钮（读屏读那个词、选中的带「已选」），标识 `checkIn.energyOption.N`。
struct CheckInEnergyScale: View {
    @Binding var selection: Int?

    @Environment(\.copyLanguage) private var language
    @ScaledMetric(relativeTo: .body) private var boxSize: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var cellHeight: CGFloat = 48

    /// 方框随字号放大的上限 44：五个要排进最窄 iPhone（375 pt）的正文列（375 − 72 − 22 + 8 = 289）；到 AX2 都不到 44、样子不变，
    /// AX3 起停在 44（AX5 不封顶要 5 × 68.6 = 343，冲出屏边）。点击区照旧随 `cellHeight` 长高。
    private static let maxBoxSize: CGFloat = NotebookMetrics.minimumHitTarget

    /// 一到五（与感觉同一个量表、同一套词）。
    private static let values: [Int] = Array(InsightsConstants.CheckIn.scale)

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            boxes
            ends
        }
    }

    private var boxes: some View {
        HStack(spacing: 0) {
            ForEach(Self.values, id: \.self) { value in
                cell(value)
            }
        }
        .background {
            TickScaleRule()
                .fill(NotebookColor.rule.color)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, -4)
    }

    private func cell(_ value: Int) -> some View {
        let isSelected: Bool = selection == value
        return Button {
            selection = isSelected ? nil : value
        } label: {
            CheckInTickBox(isTicked: isSelected, size: min(boxSize, Self.maxBoxSize))
                .frame(maxWidth: .infinity, minHeight: cellHeight)
                .contentShape(.rect)
        }
        .buttonStyle(RatingFigureButtonStyle())
        .accessibilityLabel(Text(verbatim: word(value)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(AccessibilityID.CheckIn.energy + "." + String(value))
    }

    /// 两端的词与选中的词（样稿 `.tick-ends`：1fr | auto | 1fr）。The buttons read their own words; this row is one element that
    /// reads as the scale's legend ("Dragging, Full of energy"), not hidden: iOS 27's accessibility audit reports visible text no
    /// element carries ("Potentially inaccessible text", Xcode Cloud build 6, 1 November 2026).
    private var ends: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: word(Self.values.first ?? 1))
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: selection.map { word($0) } ?? "")
                .notebookText(.fine, color: .pen)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
            Text(verbatim: word(Self.values.last ?? 5))
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private func word(_ value: Int) -> String {
        SceneVocabulary.selfRatingWord(value, language: language)
    }
}

/// 精力那一行背后的印刷横线：从第一个方框的中心到最后一个的中心（样稿 `left:10%;right:10%`，五格等宽）。
private struct TickScaleRule: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let inset: CGFloat = rect.width * 0.1
        path.addRect(CGRect(x: rect.minX + inset, y: rect.midY - 0.5, width: rect.width - 2 * inset, height: NotebookMetrics.hairline))
        return path
    }
}

/// 「身体不适」那一行（样稿 `.flag`：上下两条印刷横线，左边一个小方框，右边「I'm feeling unwell」+ Reddit Mono 的一行状态）：
/// 没标时状态是「Off」，点了从今天起标上（标识 `checkIn.unwellBegin`）；标着时打勾、状态是「On since <日> · ends by itself <日>」，
/// 再点是「好些了」，把这一段结束在今天（标识 `checkIn.unwellBetter`）。「标错了，删掉」是下面单独的钢笔链接（`CheckInSheet`）。
struct CheckInUnwellRow: View {
    let tag: UserStateTag?
    let isWorking: Bool
    let onToggle: () -> Void

    @Environment(\.calendar) private var calendar
    @ScaledMetric(relativeTo: .body) private var boxSize: CGFloat = 22

    /// 状态行里的日子（「Oct 9」，按 app 的语言）。
    private static let dayFormat: Date.FormatStyle = .dateTime.month(.abbreviated).day()

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .center, spacing: 14) {
                CheckInTickBox(isTicked: tag != nil, size: boxSize)
                VStack(alignment: .leading, spacing: 2) {
                    Text("scene.checkIn.unwell.begin")
                        .notebookFont(NotebookFont.emphasis)
                        .foregroundStyle(NotebookColor.ink.color)
                        .fixedSize(horizontal: false, vertical: true)
                    status
                        .notebookText(.stamp)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
            .frame(minHeight: 52)
            .overlay(alignment: .top) { UnwellRowRule() }
            .overlay(alignment: .bottom) { UnwellRowRule() }
        }
        .buttonStyle(NotebookRowButtonStyle())
        .disabled(isWorking)
        .accessibilityAddTraits(tag != nil ? .isSelected : [])
        .accessibilityIdentifier(tag != nil ? AccessibilityID.CheckIn.unwellBetter : AccessibilityID.CheckIn.unwellBegin)
    }

    private var status: Text {
        guard let tag else { return Text("scene.checkIn.unwell.off") }
        let endsBy = UnwellMarkSpan.endsBy(tag, calendar: calendar)
        return Text("scene.checkIn.unwell.on \(tag.firstDay, format: Self.dayFormat) \(endsBy, format: Self.dayFormat)")
    }
}

/// 「身体不适」那一行上下的印刷横线。
private struct UnwellRowRule: View {
    var body: some View {
        Rectangle()
            .fill(NotebookColor.rule.color)
            .frame(height: NotebookMetrics.hairline)
            .accessibilityHidden(true)
    }
}

/// 今天已经记过的那一条（样稿 `.agree` 的版式：上面一条横线，「Noted」+ 记下的时刻，下面一句斜体）：「Earlier today: Good」。
/// 记下即收起（D-UI-10 第 14 条），所以它出现在再打开的时候；标识 `checkIn.latest`（`CheckInTests` 查它）。
struct CheckInNotedBlock: View {
    let checkIn: FeelCheckIn

    @Environment(\.copyLanguage) private var language

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                Text("scene.checkIn.noted")
                    .notebookText(.sectionCaption)
                Text(checkIn.recordedAt, format: .dateTime.hour().minute())
                    .notebookText(.stamp)
            }
            Text("scene.checkIn.latest \(SceneVocabulary.selfRatingWord(checkIn.feel, language: language))")
                .notebookFont(NotebookFont.agreement)
                .foregroundStyle(NotebookColor.ink.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 12)
        .padding(.bottom, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { UnwellRowRule() }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.CheckIn.latest)
    }
}
