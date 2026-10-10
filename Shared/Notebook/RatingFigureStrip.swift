import FocusSession
import SceneRendering
import SwiftUI

/// 五个评分小人（A3；D-UI-10 第 1 条）：专注结束自评、走动段的分段自评、打卡与 Live Activity 用同一条——从左到右是一到五的自评
/// （`SelfRating`，`FocusConstants.ratingRange`；拖着腿、有点累、还行、不错、精神十足）。小人是生成器出的模板记号 `figure-rate-*`，
/// 画师的人设出来后只换资产、名字不变。
///
/// - 只排版，不决定点了做什么：每个小人交给调用方的 `cell` 包成按钮——app 里是 `Button(action:)`，Live Activity 里是
///   `Button(intent:)`（App Intents 在 widget 与 app 两边各自 import，这里不依赖它）。按钮的标识（`focus.ratingFace.N`、
///   `checkIn.feelOption.N`）也由调用方给。
/// - 词取 `SceneVocabulary.selfRatingWord`（后端词，按 `\.copyLanguage`；app 与 widget 的根都注入），与旧的 `RatingFaces`、
///   Live Activity 的按钮、走动提醒的通知动作同一套；读屏读这个词，没有数字（规格 10.6）。
/// - 选中的小人外面一圈高铅笔圈（`ring-tall`，钢笔蓝），词变钢笔蓝；`isSettled`（结束弹层、分段自评点过之后）其余四个淡到 .38——
///   调用方同时把按钮 `.disabled`，无障碍审计按不可用控件处理，不按淡字算对比度。
/// - 三种排法：`.labeled`（app：小人 38×49 下面一个词，格高至少 92，随动态字体放大；无障碍字号下改竖排，一行一个小人 + 词，不缩字、
///   不截断）；`.compact`（Live Activity 锁屏：只有小人 34×44，格高 56，尺寸不随字号变——锁屏卡的高度由系统封顶）；`.island`（灵动岛
///   展开态：同 `.compact` 小一号，小人 30×39、格高 44——岛的高度也由系统封顶 160 pt，底区还在标签与那一句下面）。
///
/// 本文件同时编进 widget：只 import 两个 target 都链接的 FocusSession、SceneRendering 与 SwiftUI。
struct RatingFigureStrip<Cell: View>: View {
    let style: RatingFigureStripStyle
    let selection: SelfRating?
    let isSettled: Bool
    let cell: (SelfRating, RatingFigure) -> Cell

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.copyLanguage) private var language

    init(
        style: RatingFigureStripStyle = .labeled,
        selection: SelfRating? = nil,
        isSettled: Bool = false,
        @ViewBuilder cell: @escaping (SelfRating, RatingFigure) -> Cell
    ) {
        self.style = style
        self.selection = selection
        self.isSettled = isSettled
        self.cell = cell
    }

    /// 从拖着腿到精神十足（`FocusConstants.ratingRange`）。
    static var ratings: [SelfRating] {
        FocusConstants.ratingRange.compactMap(SelfRating.init(rawValue:))
    }

    var body: some View {
        if style == .labeled && dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 4) {
                ForEach(Self.ratings, id: \.rawValue) { rating in
                    item(rating, stacked: true)
                }
            }
        } else {
            HStack(spacing: 0) {
                ForEach(Self.ratings, id: \.rawValue) { rating in
                    item(rating, stacked: false)
                }
            }
        }
    }

    private func item(_ rating: SelfRating, stacked: Bool) -> some View {
        let isSelected: Bool = selection == rating
        let figure = RatingFigure(
            rating: rating,
            style: style,
            stacked: stacked,
            isSelected: isSelected,
            isDimmed: isSettled && !isSelected
        )
        return cell(rating, figure)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text(verbatim: SceneVocabulary.selfRatingWord(rating.rawValue, language: language)))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// 评分小人条的排法（见 `RatingFigureStrip`）。
enum RatingFigureStripStyle: Sendable, Equatable {
    /// app：小人下面带词。
    case labeled
    /// Live Activity 锁屏：只有小人，词只给读屏。
    case compact
    /// 灵动岛展开态：同 `.compact`，小人与格高小一号。
    case island
}

/// 一个评分小人（按钮的样子，不是按钮）：小人、选中时的高铅笔圈、`.labeled` 下面的词。
struct RatingFigure: View {
    let rating: SelfRating
    let style: RatingFigureStripStyle
    let stacked: Bool
    let isSelected: Bool
    let isDimmed: Bool

    @Environment(\.copyLanguage) private var language
    /// 动态字体的放大倍数（默认字号下是 1）：`.labeled` 的小人与圈按它放大。
    @ScaledMetric(relativeTo: .footnote) private var scale: CGFloat = 1

    var body: some View {
        content
            .opacity(isDimmed ? 0.38 : 1)
            .contentShape(.rect)
    }

    @ViewBuilder
    private var content: some View {
        switch style {
        case .compact, .island:
            compact
        case .labeled:
            if stacked {
                stackedRow
            } else {
                labeledCell
            }
        }
    }

    /// 样稿 `.la-rate`：小人 34×44 居中，圈占满格高、左右各缩 6。灵动岛（`.island`）同样排法，小人 30×39、格高 44（最小点按区）。
    private var compact: some View {
        let isIsland: Bool = style == .island
        let figureWidth: CGFloat = isIsland ? 30 : 34
        let figureHeight: CGFloat = isIsland ? 39 : 44
        let cellHeight: CGFloat = isIsland ? NotebookMetrics.minimumHitTarget : 56
        return figure
            .frame(width: figureWidth, height: figureHeight)
            .frame(maxWidth: .infinity, minHeight: cellHeight)
            .background {
                if isSelected {
                    ring.padding(.horizontal, 6)
                }
            }
    }

    /// 样稿 `.rb`：上 6、小人 38×49、隔 3、词；圈 56×86，顶在小人上方 7。
    private var labeledCell: some View {
        VStack(spacing: 3 * scale) {
            figure
                .frame(width: 38 * scale, height: 49 * scale)
                .overlay(alignment: .top) {
                    if isSelected {
                        ring
                            .frame(width: 56 * scale, height: 86 * scale)
                            .offset(y: -7 * scale)
                    }
                }
            word
                .multilineTextAlignment(.center)
        }
        .padding(.top, 6 * scale)
        .padding(.bottom, 4 * scale)
        .frame(maxWidth: .infinity, minHeight: 92 * scale, alignment: .top)
    }

    /// 无障碍字号：一行一个小人 + 词（同旧的 `RatingFaces`）。字照常放大，小人最多放到 1.5 倍（再大一行就装不下几个了），
    /// 铅笔圈只圈小人、不出这一行（竖排时上下紧挨着别的小人）。
    private var stackedRow: some View {
        let figureScale: CGFloat = min(scale, 1.5)
        return HStack(spacing: 12) {
            figure
                .frame(width: 38 * figureScale, height: 49 * figureScale)
                .overlay {
                    if isSelected {
                        ring.frame(width: 52 * figureScale, height: 61 * figureScale)
                    }
                }
            word
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: NotebookMetrics.minimumHitTarget, alignment: .leading)
    }

    private var figure: some View {
        MarkImage(NotebookMark.ratingFigure(rating))
            .foregroundStyle(NotebookColor.ink.color)
    }

    private var ring: some View {
        MarkImage(.ringTall, stretches: true)
            .foregroundStyle(NotebookColor.pen.color)
    }

    /// 词：可折行、不缩字。选中时钢笔蓝。
    private var word: some View {
        Text(verbatim: SceneVocabulary.selfRatingWord(rating.rawValue, language: language))
            .font(NotebookFont.legend)
            .foregroundStyle(isSelected ? NotebookColor.pen.color : NotebookColor.ink2.color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// 评分小人按钮的按下态（样稿 `.rb:hover`、`.la-rate button:hover`：钢笔蓝 5–6% 的底，圆角 8）。app 的 `Button(action:)` 与
/// Live Activity 的 `Button(intent:)` 都可以用；选中、淡出由 `RatingFigure` 自己画。
struct RatingFigureButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: 8)
                    .fill(configuration.isPressed ? NotebookColor.penWash.color : Color.clear)
            }
    }
}

extension NotebookMark {
    /// 一到五的自评对应的小人（`SelfRating` 只收 `FocusConstants.ratingRange` 1…5）。
    static func ratingFigure(_ rating: SelfRating) -> NotebookMark {
        switch rating.rawValue {
        case ...1: .figureRateDrag
        case 2: .figureRateTired
        case 3: .figureRateOkay
        case 4: .figureRateGood
        default: .figureRateFull
        }
    }
}

#if DEBUG
/// 预览：app 的两种用法（可点、点过以后）与 Live Activity 的两种排法（锁屏的紧凑排法、灵动岛小一号）。
private struct RatingFigureStripPreview: View {
    var body: some View {
        VStack(spacing: 24) {
            RatingFigureStrip { rating, figure in
                Button {} label: { figure }
                    .buttonStyle(RatingFigureButtonStyle())
                    .accessibilityIdentifier("preview.rating.\(rating.rawValue)")
            }
            RatingFigureStrip(selection: SelfRating(rawValue: 4), isSettled: true) { _, figure in
                Button {} label: { figure }
                    .buttonStyle(RatingFigureButtonStyle())
                    .disabled(true)
            }
            RatingFigureStrip(style: .compact, selection: SelfRating(rawValue: 2)) { _, figure in
                Button {} label: { figure }
                    .buttonStyle(RatingFigureButtonStyle())
            }
            RatingFigureStrip(style: .island, selection: SelfRating(rawValue: 5)) { _, figure in
                Button {} label: { figure }
                    .buttonStyle(RatingFigureButtonStyle())
            }
        }
        .padding()
        .background(NotebookColor.sheet.color)
    }
}

#Preview("Rating figures, light") {
    RatingFigureStripPreview()
}

#Preview("Rating figures, dark") {
    RatingFigureStripPreview()
        .preferredColorScheme(.dark)
}
#endif
