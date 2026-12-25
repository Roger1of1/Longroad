import AppPresentation
import SceneEngine
import SwiftUI

/// 价值说明每一排下面的一串小格（样稿 first-launch 的 `.tiers`；one page since 23 October 2026, two rows since U-10, 21 November
/// 2026）：坡度那一排是四档坡度（`TourSlopeTiers`，示例那一档铅笔圈上），天空那一排是三种天气。每格一个记号、一个名字（14 中等）、
/// 一句小字（12.5）。The strip sits right under its row's sentence (4 pt since U-10, the mock's; it was 8, and 18 under a page's
/// lead), each cell 5 pt above and below its words (7 before U-10), so that the page fits one screen.
///
/// - 一行几格平分正文列（左 66、右 22）；无障碍字号下改成一格一行（记号在左、两行字在右），不挤、不截断。
/// - 每格读屏当一句读（「Very steep, Very low」）；铅笔圈那一格另带「Example」。整排是一个容器，坡度那一排带一个名字（「The four hills」）。
struct TourCellStrip<Cells: View>: View {
    let label: Text?
    let cells: Cells

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(label: Text? = nil, @ViewBuilder cells: () -> Cells) {
        self.label = label
        self.cells = cells()
    }

    var body: some View {
        layout
            .padding(.top, 4)
            .padding(.leading, 66)
            .padding(.trailing, 22)
            .accessibilityElement(children: .contain)
            .modifier(OptionalAccessibilityLabel(label: label))
    }

    @ViewBuilder
    private var layout: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                cells
            }
        } else {
            HStack(alignment: .top, spacing: 2) {
                cells
            }
        }
    }
}

/// 有名字才挂读屏标签（没有名字时不挂一个空的标签，免得容器读成空白）。
private struct OptionalAccessibilityLabel: ViewModifier {
    let label: Text?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let label {
            content.accessibilityLabel(label)
        } else {
            content
        }
    }
}

/// 一格：记号、名字、一句小字。`isCurrent`（坡度的示例那一档）时记号与名字是墨色、外面一个铅笔圈，其余记号是最淡的墨、名字是次要墨。
/// 读屏：铅笔圈那一格的值是「Example」（「Very steep, Very low, Example」）；这排格子不能点，不带「已选」。
struct TourCell: View {
    let mark: NotebookMark
    let markSize: CGSize
    let name: Text
    let hint: Text
    let isCurrent: Bool
    let dimsMark: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .footnote) private var scale: CGFloat = 1

    init(mark: NotebookMark, markSize: CGSize, name: Text, hint: Text, isCurrent: Bool = false, dimsMark: Bool = false) {
        self.mark = mark
        self.markSize = markSize
        self.name = name
        self.hint = hint
        self.isCurrent = isCurrent
        self.dimsMark = dimsMark
    }

    var body: some View {
        content
            .padding(.vertical, 5)
            .padding(.horizontal, dynamicTypeSize.isAccessibilitySize ? 8 : 0)
            .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? nil : .infinity, alignment: .leading)
            .pencilCircled(isCurrent)
            .accessibilityElement(children: .combine)
            .accessibilityValue(isCurrent ? Text("onboarding.tour.example") : Text(verbatim: ""))
    }

    @ViewBuilder
    private var content: some View {
        if dynamicTypeSize.isAccessibilitySize {
            HStack(alignment: .center, spacing: 10) {
                markImage
                words(alignment: .leading)
            }
        } else {
            VStack(alignment: .center, spacing: 1) {
                markImage
                    .padding(.bottom, 3)
                words(alignment: .center)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var markImage: some View {
        MarkImage(mark)
            .frame(width: markSize.width * scale, height: markSize.height * scale)
            .foregroundStyle(markColor)
    }

    private var markColor: Color {
        if isCurrent || !dimsMark {
            return NotebookColor.ink.color
        }
        return NotebookColor.ink3.color
    }

    private func words(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 1) {
            name
                .notebookText(.link, color: isCurrent ? .ink : .ink2)
                .multilineTextAlignment(alignment == .center ? .center : .leading)
                .fixedSize(horizontal: false, vertical: true)
            hint
                .notebookFont(NotebookFont.caption)
                .foregroundStyle(NotebookColor.ink2.color)
                .multilineTextAlignment(alignment == .center ? .center : .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// 坡度四档（样稿 `tiers()`）：坡名与档名就是首页坡度详情四档表的字（`ReadoutText.tierSlopeWord` 与 `recoveryWord`，只在那里写一次），
/// 记号是共用的 `NotebookMark.tier`；示例那一档（`TourPage.exampleSlope`）铅笔圈上。档的记号是 40 × 24 的坡形，画成 36 × 22。
struct TourSlopeTiers: View {
    let example: SlopeTier

    var body: some View {
        TourCellStrip(label: Text("onboarding.tour.slopes")) {
            ForEach(SlopeTier.allCases, id: \.self) { tier in
                TourCell(
                    mark: .tier(tier),
                    markSize: CGSize(width: 36, height: 22),
                    name: Text(ReadoutText.tierSlopeWord(tier)),
                    hint: Text(ReadoutText.recoveryWord(tier)),
                    isCurrent: tier == example,
                    dimsMark: true
                )
            }
        }
    }

}

/// 天空三种（样稿 `cells(…, 'three')`）：精力充足 = 适合专注、精力一般 = 低谷将至、精力偏低 = 去走走。记号 26、墨色。Each is named by the
/// energy it stands for since 25 December 2026 (D-UI-25): the row has no title that would say it, and "Clear" alone read as weather.
struct TourWeatherCells: View {

    var body: some View {
        TourCellStrip {
            ForEach(Weather.allCases, id: \.self) { weather in
                TourCell(
                    mark: NotebookMark.weather(weather),
                    markSize: CGSize(width: 26, height: 26),
                    name: Text(Self.nameKey(for: weather)),
                    hint: Text(Self.hintKey(for: weather))
                )
            }
        }
    }

    static func nameKey(for weather: Weather) -> LocalizedStringKey {
        switch weather {
        case .clear: "onboarding.tour.weather.clear"
        case .cloudy: "onboarding.tour.weather.cloudy"
        case .rain: "onboarding.tour.weather.rain"
        }
    }

    static func hintKey(for weather: Weather) -> LocalizedStringKey {
        switch weather {
        case .clear: "onboarding.tour.weather.clearHint"
        case .cloudy: "onboarding.tour.weather.cloudyHint"
        case .rain: "onboarding.tour.weather.rainHint"
        }
    }
}

#if DEBUG
/// The preview: the tour's example (the rounded piece and "Example"; no notes since 1 December 2026) and the two strips of cells,
/// light and dark.
private struct TourCellsPreview: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TourExample(height: 204)
                TourSlopeTiers(example: .recover)
                TourWeatherCells()
                    .padding(.top, 24)
            }
            .padding(.bottom, 24)
        }
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Tour cells, light") {
    TourCellsPreview()
}

#Preview("Tour cells, dark") {
    TourCellsPreview()
        .preferredColorScheme(.dark)
}
#endif
