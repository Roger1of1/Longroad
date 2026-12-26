import FocusSession
import SceneRendering
import SwiftUI
import VitalsCore

/// 五张脸（A3；D-UI-10 第 1 条）：专注结束自评、走动段的分段自评、「感觉怎样？」与 Live Activity 用同一条——从左到右是一到五的自评
/// （`SelfRating`，`FocusConstants.ratingRange`）。记号是生成器出的模板图 `figure-rate-*`。
///
/// Since 25 December 2026 the five marks are plain ink faces, from unhappy to happy. They were five hikers with a hat and a pack until
/// then; first-time users took them for another person in another style, and the Live Activity shows them without a word. The types and
/// the marks keep the names they had ("figure").
///
/// - 只排版，不决定点了做什么：每张脸交给调用方的 `cell` 包成按钮——app 里是 `Button(action:)`，Live Activity 里是
///   `Button(intent:)`（App Intents 在 widget 与 app 两边各自 import，这里不依赖它）。按钮的标识（`focus.ratingFace.N`、
///   `checkIn.feelOption.N`）也由调用方给。
/// - 词看问的是什么（`RatingQuestion`）：the session's own words, which the walk reminder's notification buttons say too, or how the
///   person feels（后端词，按 `\.copyLanguage`；app 与 widget 的根都注入）；读屏读这个词，没有数字（规格 10.6）。
/// - 选中的脸外面一圈高铅笔圈（`ring-tall`，钢笔蓝），词变钢笔蓝；`isSettled`（结束弹层、分段自评点过之后）其余四张淡到 .38——
///   调用方同时把按钮 `.disabled`，无障碍审计按不可用控件处理，不按淡字算对比度。
/// - 三种排法：`.labeled`（app：脸 38×49 下面一个词，格高至少 92，随动态字体放大；无障碍字号下改竖排，一行一张脸 + 词，不缩字、
///   不截断）；`.compact`（Live Activity 锁屏与主场景页脚：只有脸 34×44，格高 56，尺寸不随字号变——锁屏卡的高度由系统封顶）；`.island`
///   （灵动岛展开态：同 `.compact` 小一号，脸 30×39、格高 44——岛的高度也由系统封顶 160 pt，底区还在标签与那一句下面）。
///   `.labeledLarge` is `.labeled` with its faces a fifth larger, for the scene Home's quick note, where they are all there is.
///
/// 本文件同时编进 widget：只 import 两个 target 都链接的 FocusSession、SceneRendering 与 SwiftUI。
struct RatingFigureStrip<Cell: View>: View {
    let question: RatingQuestion
    let style: RatingFigureStripStyle
    let selection: SelfRating?
    let isSettled: Bool
    let cell: (SelfRating, RatingFigure) -> Cell

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.copyLanguage) private var language

    init(
        question: RatingQuestion = .session,
        style: RatingFigureStripStyle = .labeled,
        selection: SelfRating? = nil,
        isSettled: Bool = false,
        @ViewBuilder cell: @escaping (SelfRating, RatingFigure) -> Cell
    ) {
        self.question = question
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
        if style.isLabeled {
            // The app's strip: one set of faces in a row, or one per line at accessibility sizes, through an `AnyLayout`
            // (see `RatingFigure.labeled`). The Live Activity's styles keep the plain row.
            let stacked: Bool = dynamicTypeSize.isAccessibilitySize
            let layout: AnyLayout = stacked ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 0))
            layout {
                ForEach(Self.ratings, id: \.rawValue) { rating in
                    item(rating, stacked: stacked)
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
        let word: String = question.word(rating, language: language)
        let figure = RatingFigure(
            rating: rating,
            word: word,
            style: style,
            stacked: stacked,
            isSelected: isSelected,
            isDimmed: isSettled && !isSelected
        )
        return cell(rating, figure)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text(verbatim: word))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// What the five faces answer, which gives them their words (D-UI-25, 25 December 2026).
enum RatingQuestion: Sendable {
    /// How a focus session, or a stretch of it, was: "Dragging" to "Full of energy".
    case session
    /// How the person feels: "Bad" to "Great".
    case feeling

    func word(_ rating: SelfRating, language: CopyLanguage) -> String {
        switch self {
        case .session: SceneVocabulary.selfRatingWord(rating.rawValue, language: language)
        case .feeling: SceneVocabulary.feelingWord(rating.rawValue, language: language)
        }
    }
}

/// 评分条的排法（见 `RatingFigureStrip`）。
enum RatingFigureStripStyle: Sendable, Equatable {
    /// app：脸下面带词。
    case labeled
    /// The same with larger faces (`QuickNoteSheet`).
    case labeledLarge
    /// Live Activity 锁屏与主场景页脚：只有脸，词只给读屏。
    case compact
    /// 灵动岛展开态：同 `.compact`，脸与格高小一号。
    case island

    var isLabeled: Bool { self == .labeled || self == .labeledLarge }
}

/// 一张脸（按钮的样子，不是按钮）：脸、选中时的高铅笔圈、`.labeled` 下面的词。
struct RatingFigure: View {
    let rating: SelfRating
    /// What it stands for, printed under it in `.labeled`.
    let word: String
    let style: RatingFigureStripStyle
    let stacked: Bool
    let isSelected: Bool
    let isDimmed: Bool

    /// 动态字体的放大倍数（默认字号下是 1）：`.labeled` 的脸与圈按它放大。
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
        case .labeled, .labeledLarge:
            labeled
        }
    }

    /// 样稿 `.la-rate`：脸 34×44 居中，圈占满格高、左右各缩 6。灵动岛（`.island`）同样排法，脸 30×39、格高 44（最小点按区）。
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

    /// `.labeled`, one set of views in either arrangement (an `AnyLayout`, not an `if`/`else` that swaps the figure and its word
    /// for new views when the text size crosses into the accessibility sizes: the accessibility audit steps the text size while
    /// it checks for clipped text, and the two sheets with this strip, check-in and session end, kept reporting clipped texts;
    /// see `RowOrColumnLayout` in the app).
    ///
    /// - Default sizes (样稿 `.rb`)：上 6、脸 38×49、隔 3、词居中；圈 56×86，顶在脸上方 7；格高至少 92（随字号放大）。
    /// - 无障碍字号（`stacked`）：一行一张脸 + 词，左右 12、上下 8、隔 12、靠左，行高至少 44。字照常放大，
    ///   脸最多放到 1.5 倍（再大一行就装不下几个了）；铅笔圈 52×61 只圈脸、不出这一行（竖排时上下紧挨着别的脸）。
    /// - `.labeledLarge`, side by side: 脸 46×59、上下 8、隔 5. Its ring is round the face alone, so that it never runs through a word as wide as
    ///   "Not great", and the faces grow less with the text, so that a ring keeps clear of the next face; one under another the two styles
    ///   are the same.
    private var labeled: some View {
        let isLarge: Bool = style == .labeledLarge && !stacked
        let figureScale: CGFloat = isLarge ? 1.2 * min(scale, 1.15) : stacked ? min(scale, 1.5) : scale
        let above: CGFloat = isLarge ? 8 : 6
        let between: CGFloat = isLarge ? 5 : 3
        let below: CGFloat = isLarge ? 8 : 4
        let ringsWord: Bool = !stacked && !isLarge
        let ringSize: CGSize = ringsWord ? CGSize(width: 56, height: 86) : isLarge ? CGSize(width: 49, height: 54) : CGSize(width: 52, height: 61)
        let layout: AnyLayout = stacked
            ? AnyLayout(HStackLayout(alignment: .center, spacing: 12))
            : AnyLayout(VStackLayout(alignment: .center, spacing: between * scale))
        return layout {
            figure
                .frame(width: 38 * figureScale, height: 49 * figureScale)
                .overlay(alignment: ringsWord ? .top : .center) {
                    if isSelected {
                        ring
                            .frame(width: ringSize.width * figureScale, height: ringSize.height * figureScale)
                            .offset(y: ringsWord ? -7 * scale : 0)
                    }
                }
            printedWord
                .multilineTextAlignment(stacked ? .leading : .center)
        }
        .padding(.horizontal, stacked ? 12 : 0)
        .padding(.top, stacked ? 8 : above * scale)
        .padding(.bottom, stacked ? 8 : below * scale)
        .frame(
            maxWidth: .infinity,
            minHeight: stacked ? NotebookMetrics.minimumHitTarget : 92 * scale,
            alignment: stacked ? .leading : .top
        )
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
    private var printedWord: some View {
        Text(verbatim: word)
            .notebookFont(style == .labeledLarge ? NotebookFont.context : NotebookFont.legend)
            .foregroundStyle(isSelected ? NotebookColor.pen.color : NotebookColor.ink2.color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// 这五个按钮的按下态（样稿 `.rb:hover`、`.la-rate button:hover`：钢笔蓝 5–6% 的底，圆角 8）。app 的 `Button(action:)` 与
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
    /// 一到五的自评对应的脸（`SelfRating` 只收 `FocusConstants.ratingRange` 1…5）。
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
