import AppPresentation
import SceneEngine
import SwiftUI

/// 价值说明各页下面的一排小格（样稿 first-launch 的 `.tiers`）：坡度一页是四档坡度（`TourSlopeTiers`，示例那一档铅笔圈上），
/// 天空一页是三种天气，专注一页是「读 → 走」两格中间一个箭头。每格一个记号、一个名字（14 中等）、一句小字（12.5）。
///
/// - 一行几格平分正文列（左 66、右 22）；无障碍字号下改成一格一行（记号在左、两行字在右），不挤、不截断。
/// - 每格读屏当一句读（「Steep, Recover」）；铅笔圈那一格另带「Example」。整排是一个容器，坡度那一排带一个名字（「The four slopes」）。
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
            .padding(.top, 18)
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
/// 读屏：铅笔圈那一格的值是「Example」（「Steep, Recover, Example」）；这排格子不能点，不带「已选」。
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
            .padding(.vertical, 7)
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
                .font(NotebookFont.caption)
                .foregroundStyle(NotebookColor.ink2.color)
                .multilineTextAlignment(alignment == .center ? .center : .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// 坡度四档（样稿 `tiers()`，与首页坡度详情页同一套说法）：平地 / 缓坡 / 上坡 / 陡坡，各配一句（Go / Steady / Care / Recover）；
/// 示例那一档（`TourPage.sampleSlope`）铅笔圈上。档的记号是 40 × 24 的坡形，画成 36 × 22。
struct TourSlopeTiers: View {
    let example: SlopeTier

    var body: some View {
        TourCellStrip(label: Text("onboarding.tour.slopes")) {
            ForEach(SlopeTier.allCases, id: \.self) { tier in
                TourCell(
                    mark: Self.mark(for: tier),
                    markSize: CGSize(width: 36, height: 22),
                    name: Text(Self.nameKey(for: tier)),
                    hint: Text(Self.hintKey(for: tier)),
                    isCurrent: tier == example,
                    dimsMark: true
                )
            }
        }
    }

    static func mark(for tier: SlopeTier) -> NotebookMark {
        switch tier {
        case .flat: .tierFlat
        case .gentle: .tierGentle
        case .uphill: .tierUphill
        case .steep: .tierSteep
        }
    }

    static func nameKey(for tier: SlopeTier) -> LocalizedStringKey {
        switch tier {
        case .flat: "onboarding.tour.slope.flat"
        case .gentle: "onboarding.tour.slope.gentle"
        case .uphill: "onboarding.tour.slope.uphill"
        case .steep: "onboarding.tour.slope.steep"
        }
    }

    static func hintKey(for tier: SlopeTier) -> LocalizedStringKey {
        switch tier {
        case .flat: "onboarding.tour.slope.flatHint"
        case .gentle: "onboarding.tour.slope.gentleHint"
        case .uphill: "onboarding.tour.slope.uphillHint"
        case .steep: "onboarding.tour.slope.steepHint"
        }
    }
}

/// 天空三种（样稿 `cells(…, 'three')`）：晴 = 适合专注、多云 = 低谷将至、雨 = 去走走。记号 26、墨色。
struct TourWeatherCells: View {

    var body: some View {
        TourCellStrip {
            ForEach(Weather.allCases, id: \.self) { weather in
                TourCell(
                    mark: Self.mark(for: weather),
                    markSize: CGSize(width: 26, height: 26),
                    name: Text(Self.nameKey(for: weather)),
                    hint: Text(Self.hintKey(for: weather))
                )
            }
        }
    }

    static func mark(for weather: Weather) -> NotebookMark {
        switch weather {
        case .clear: .weatherClear
        case .cloudy: .weatherCloudy
        case .rain: .weatherRain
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

/// 专注一页的两格（样稿 `cells(…, 'two')`）：「读 · 坐着」→「走 · 几分钟」，中间一个最淡的墨的箭头（装饰，读屏不读）。只有词，没有时长（A2）。
struct TourFocusCells: View {
    @ScaledMetric(relativeTo: .footnote) private var chevronSize: CGFloat = NotebookMetrics.chevron

    var body: some View {
        TourCellStrip {
            TourCell(
                mark: .focus,
                markSize: CGSize(width: 26, height: 26),
                name: Text("onboarding.tour.focus.read"),
                hint: Text("onboarding.tour.focus.readHint")
            )
            MarkImage(.chevron)
                .frame(width: chevronSize, height: chevronSize)
                .foregroundStyle(NotebookColor.ink3.color)
                .padding(.top, 12)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            TourCell(
                mark: .walk,
                markSize: CGSize(width: 26, height: 26),
                name: Text("onboarding.tour.focus.walk"),
                hint: Text("onboarding.tour.focus.walkHint")
            )
        }
    }
}

#if DEBUG
/// 预览：价值说明三页的示例画（胶带、「Example」、铅笔旁注）与各自的一排小格；浅色与深色各一份。
private struct TourCellsPreview: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TourExample(page: .slope)
                TourSlopeTiers(example: .steep)
                TourExample(page: .weather)
                    .padding(.top, 24)
                TourWeatherCells()
                TourExample(page: .focus)
                    .padding(.top, 24)
                TourFocusCells()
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
