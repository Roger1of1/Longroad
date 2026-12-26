import AppPresentation
import Insights
import SceneRendering
import SwiftUI
import VitalsCore

// 打卡页（`CheckInSheet`）的三样小件（Field Notebook 样稿 focus-and-feeling p6）：精力的五个印刷小方框、「身体不适」那一行勾选框、
// 今天已经记过的那一条。只排版，判定都在 `CheckInModel`。

/// 一个印刷的小方框（样稿 `.tk .box`、`.flag .tkbox`：22 × 22、1 pt 的 ink-3 细边、圆角 2），勾上时钢笔蓝的 `check`
///（30 × 30，压在框的右上，像随手打的勾）。装饰，读屏读外面的按钮。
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

/// 精力（「And your energy?」）：五个印刷小方框，点一个打勾、再点一次擦掉，each with its word under it, "Very low" to "Very high"
/// (`ReadoutText.energyAnswer`; D-UI-25, 25 December 2026). Until then only the two ends had words, and the feeling's own: "Dragging"
/// and "Full of energy". 五个方框各是一个按钮（读屏读那个词、选中的带「已选」），标识 `checkIn.energyOption.N`。At the accessibility text
/// sizes one box and its word stand on a line, as the faces do (`RatingFigureStrip`): five words side by side would break in the middle.
struct CheckInEnergyScale: View {
    @Binding var selection: Int?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var boxSize: CGFloat = 22

    /// 方框随字号放大的上限。
    private static let maxBoxSize: CGFloat = NotebookMetrics.minimumHitTarget
    /// 一到五。
    private static let values: [Int] = Array(InsightsConstants.CheckIn.scale)

    var body: some View {
        let stacked: Bool = dynamicTypeSize.isAccessibilitySize
        let layout: AnyLayout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        layout {
            ForEach(Self.values, id: \.self) { value in
                cell(value, stacked: stacked)
            }
        }
        .padding(.horizontal, -4)
    }

    private func cell(_ value: Int, stacked: Bool) -> some View {
        let isSelected: Bool = selection == value
        let layout: AnyLayout = stacked
            ? AnyLayout(HStackLayout(alignment: .center, spacing: 12))
            : AnyLayout(VStackLayout(alignment: .center, spacing: 6))
        return Button {
            selection = isSelected ? nil : value
        } label: {
            layout {
                CheckInTickBox(isTicked: isSelected, size: min(boxSize, Self.maxBoxSize))
                Text(ReadoutText.energyAnswer(value))
                    .notebookFont(NotebookFont.legend)
                    .foregroundStyle(isSelected ? NotebookColor.pen.color : NotebookColor.ink2.color)
                    .multilineTextAlignment(stacked ? .leading : .center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, stacked ? 12 : 0)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: NotebookMetrics.minimumHitTarget, alignment: stacked ? .leading : .top)
            .contentShape(.rect)
        }
        .buttonStyle(RatingFigureButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(AccessibilityID.CheckIn.energy + "." + String(value))
    }
}

/// 「身体不适」 on either of the two sheets (`CheckInSheet`, `QuickNoteSheet`): the row with its box, while it is marked the pen link
/// 「标错了，删掉」, and a line when it could not be changed.
struct CheckInUnwell: View {
    let model: CheckInModel
    let line: CheckInUnwellRow.Line

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheckInUnwellRow(line: line, tag: model.unwell, isWorking: model.isWorking) {
                Task { await model.toggleUnwell() }
            }
            if model.unwell != nil {
                Button {
                    Task { await model.removeUnwellMark() }
                } label: {
                    Text("scene.checkIn.unwell.remove")
                }
                .buttonStyle(.notebookLink())
                .disabled(model.isWorking)
                .padding(.leading, -6)
                .accessibilityIdentifier(AccessibilityID.CheckIn.unwellRemove)
            }
            if model.failure == .tagFailed {
                Text("scene.checkIn.failure.tag")
                    .notebookText(.fine, color: .ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
        }
    }
}

/// 「身体不适」那一行：「I'm feeling unwell」，右边一个小方框。没标时点了从今天起标上（标识 `checkIn.unwellBegin`）；标着时打勾、下面一行
/// Reddit Mono 说「On since <日> · ends by itself <日>」，再点是「好些了」，这一段就结束（标识 `checkIn.unwellBetter`）。The empty box says that
/// the mark is off (D-UI-22). 「标错了，删掉」是下面单独的钢笔链接（`CheckInUnwell`）。
struct CheckInUnwellRow: View {
    /// What it says: the full sheet's own words, or the quick note's line, which is quieter than the faces over it.
    enum Line {
        case full
        case quick
    }

    let line: Line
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
                VStack(alignment: .leading, spacing: 2) {
                    words
                        .fixedSize(horizontal: false, vertical: true)
                    if let tag {
                        onSince(tag)
                            .notebookText(.stamp)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                CheckInTickBox(isTicked: tag != nil, size: boxSize)
            }
            .frame(minHeight: line == .quick ? 52 : NotebookMetrics.minimumHitTarget)
        }
        .buttonStyle(NotebookRowButtonStyle())
        .disabled(isWorking)
        .accessibilityAddTraits(tag != nil ? .isSelected : [])
        .accessibilityIdentifier(tag != nil ? AccessibilityID.CheckIn.unwellBetter : AccessibilityID.CheckIn.unwellBegin)
    }

    @ViewBuilder
    private var words: some View {
        switch line {
        case .full:
            Text("scene.checkIn.unwell.begin")
                .notebookFont(NotebookFont.emphasis)
                .foregroundStyle(NotebookColor.ink.color)
        case .quick:
            Text("scene.checkIn.unwell.today")
                .notebookText(.lead, color: .ink2)
        }
    }

    private func onSince(_ tag: UserStateTag) -> Text {
        let endsBy: Date = UnwellMarkSpan.endsBy(tag, calendar: calendar)
        return Text("scene.checkIn.unwell.on \(tag.firstDay, format: Self.dayFormat) \(endsBy, format: Self.dayFormat)")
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
            Text("scene.checkIn.latest \(SceneVocabulary.feelingWord(checkIn.feel, language: language))")
                .notebookFont(NotebookFont.agreement)
                .foregroundStyle(NotebookColor.ink.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 12)
        .padding(.bottom, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(NotebookColor.rule.color)
                .frame(height: NotebookMetrics.hairline)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.CheckIn.latest)
    }
}
