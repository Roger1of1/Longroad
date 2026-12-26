import SwiftUI

/// Field Notebook 的字样（D-UI-9）：一个字样 = `NotebookFont` 的一个字体角色 + 一个墨色令牌 + 字距 + 行距。视图里写
/// `.notebookText(.body)`，不再各处配字号、颜色与字距；字号只在 `NotebookFont.swift` 里（源码守门 `DynamicTypeSourceGuardTests`）。
///
/// - 字号随动态字体走 `NotebookFont` 的 `relativeTo:`；字距与行距是样稿在默认字号下的点数，用 `@ScaledMetric` 按同一个文字样式缩放
///   （`relativeTo` 与 `NotebookFont` 里那个角色的一致），大字号下比例不变。
/// - 字距取样稿 CSS 的 `letter-spacing`（em × 字号）；行距是 CSS 的 `line-height` 减去字体本身的行高（Alegreya Sans 1.2 em、
///   Reddit Mono 1.3 em，取自 TTF 的 hhea），只给段落类字样；标题与单行的标签、数值不加。
/// - The letter spacing is applied as kerning, not tracking (24 October 2026). With `.tracking` a small-caps label that wrapped
///   at a larger text size drew its lines past its own frame: "What Longroad reads" at AX5 (Mac close-out of 23 October 2026,
///   `audit_testSettingsAppleHealth_en_ax5.png`) put "WHAT LONGROAD" 13 pt beyond the column its rule spans, and every
///   remaining "Text clipped" finding of that round was a small-caps label with positive tracking that wraps at some larger
///   size. The audit lab (`AuditLabScreen`, the K variants) measures both, so the next round shows whether kerning wraps
///   within the frame.
/// - 墨色：正文 `ink`、次要 `ink-2`（时间戳与页边标签也是，23 October 2026 起；样稿是 `ink-3`）、能点的或 app 标的 `pen`（D-UI-9 颜色规则）。字样只给缺省色，调用方要换色
///   （例如「还没有」的条目把句子降到 `ink-2`）用 `.notebookText(.entrySentence, color: .ink2)`。不要在 `.notebookText` 后面再写
///   `.foregroundStyle`：修饰器里的那一个离文字更近，后写的不起作用。
/// - Pencil handwriting (`chartNote`; onboarding's pencil note sets `NotebookFont.pencilNote` itself, with the system face in
///   Chinese): at most two notes per screen, three on the detail pages (D-UI-14), and never anything one must read to use the app.
///
/// 本文件同时编进 widget：只 import SwiftUI。
enum NotebookTextStyle: CaseIterable, Sendable {
    // MARK: 标题（Alegreya Sans Medium）
    /// 详情页、设置页、弹层的标题 `.s-title`、`.p-title`（27）。
    case pageTitle
    /// A metric page's state in words, the hero card's first line (34 Medium; product v3).
    case pageState
    /// 锁定卡的标题 `.lc-b h2`（24）。
    case cardHeadline
    /// 索引卡与方法页小节的标题 `.card h2`、`.msec h3`（20）。
    case sectionTitle

    // MARK: 小型大写标签（Alegreya Sans SC）
    /// 小节标题、条目标签、索引页段头 `.sec h3`、`.lab`、`.ixh`（13.5，字距 .08 em）。
    case sectionCaption
    /// 置信这类钢笔色的小型大写 `.conf`（13.5，.07 em）。
    case penCaption
    /// 页边栏的标签 `.mlab`（12.5，.08 em）。
    case marginLabel
    /// 事实行的项名 `.facts dt`（12.5，.07 em）。
    case factLabel
    /// 页眉日期、返回按钮旁的页名 `.date`、`.backbtn span`（16，.06 em）。
    case headerLabel
    /// The Live Activity's label (12.5, .08 em, `NotebookFont.liveActivityLabel`): `sectionCaption` at the mock's size, because
    /// the system caps the lock-screen view and the expanded island at 160 pt.
    case liveActivityCaption

    // MARK: 句子与正文（Alegreya Sans）
    /// 读数条目的那一句、数据页的行标题 `.ttl`、`.drow b`（17.5 中等，行高 22）。
    case entrySentence
    /// 导语 `.p-lead`、`.sheet-body .lead`（16.5，行高 1.45，次要墨）。
    case lead
    /// 正文段落 `.sec p`、`.msec p`、`.card p`（15.5，行高 1.45）。
    case body
    /// 次要的一句：读数的上下文、图下说明 `.ctx`、`.fig-cap`、`.drow span`（14，次要墨）。
    case secondary
    /// 小字、页脚、页边注 `.foot`、`.note p`、`.fine`、`.status-line`（13.5，行高 1.4，次要墨）。
    case fine
    /// 钢笔链接 `.link`、`.hide-again`（14 中等，钢笔蓝）。
    case link

    // MARK: 读数（Reddit Mono）：量出来的数是印上去的
    /// 读数条目的数值 `.val`（20 细，字距 −.01 em）。
    case value
    /// 数值后的单位 `.val small`、`.num small`（11，次要墨）。
    case unit
    /// 详情页的大读数 `.big`（54 细，字距 −.03 em）。
    case heroValue
    /// 大读数的单位 `.big small`（14，次要墨）。
    case heroUnit
    /// 事实行的数值 `.facts dd b`（19，字距 −.02 em）。
    case factValue
    /// 设置里的数值 `.num`（17 细，字距 −.01 em）。
    case settingValue
    /// 时间戳与页码 `.stamp`、`.pgno`、`.h3n`（11, the mock's 10.5 until 3 November 2026; 次要墨；the mock's faintest ink until 23 October 2026）。
    case stamp

    // MARK: 铅笔旁注（Reenie Beanie）
    /// 图表与页面上的铅笔注 `.c-hand`、`.pnote`（19，钢笔蓝）。
    case chartNote

    // MARK: Home (D-UI-14, mock A2): upright Alegreya Sans, lining figures, no italics, no small caps
    /// Home's verdict under the picture `.today p` (30 Medium, lining figures).
    case homeVerdict
    /// Home's summary line under the verdict `.summary` (17, ink-2, lining figures).
    case homeSummary
    /// Home's date in the header `.date` (18, ink-2, lining figures).
    case homeDate
    /// Home's margin label beside the verdict, "Today" or "Now" `.vlab` (14 Medium, ink-2; upright, not small caps).
    case homeLabel
    /// Home's "Notes" toggle `.notes` (16 Medium, pen blue).
    case homeToggle

    // MARK: The pages behind Home's picture (docs/plans/2026-12-25-coast-and-pages.md, 4.1)
    /// What to do today, in the blue box (18 Medium, pen blue, line 24).
    case pageAdvice

    /// 字体角色。
    var font: Font {
        switch self {
        case .pageTitle: NotebookFont.pageTitle
        case .pageState: NotebookFont.pageState
        case .cardHeadline: NotebookFont.cardHeadline
        case .sectionTitle: NotebookFont.sectionTitle
        case .sectionCaption, .penCaption: NotebookFont.entryLabel
        case .marginLabel, .factLabel: NotebookFont.marginLabel
        case .headerLabel: NotebookFont.headerLabel
        case .liveActivityCaption: NotebookFont.liveActivityLabel
        case .entrySentence: NotebookFont.entrySentence
        case .lead: NotebookFont.lead
        case .body: NotebookFont.body
        case .secondary: NotebookFont.context
        case .fine: NotebookFont.fine
        case .link: NotebookFont.link
        case .value: NotebookFont.value
        case .unit: NotebookFont.unit
        case .heroValue: NotebookFont.heroValue
        case .heroUnit: NotebookFont.heroUnit
        case .factValue: NotebookFont.factValue
        case .settingValue: NotebookFont.settingValue
        case .stamp: NotebookFont.stamp
        case .chartNote: NotebookFont.chartNote
        case .homeVerdict: NotebookFont.homeVerdict.font
        case .homeSummary: NotebookFont.homeSummary.font
        case .homeDate: NotebookFont.homeDate.font
        case .homeLabel: NotebookFont.link
        case .homeToggle: NotebookFont.secondaryButton
        case .pageAdvice: NotebookFont.pageAdvice
        }
    }

    /// The lining-figure role a style is drawn in (`NotebookTextModifier` draws it at the scaled size); nil: `font` as it is.
    var lining: NotebookFont.LiningRole? {
        switch self {
        case .homeVerdict: NotebookFont.homeVerdict
        case .homeSummary: NotebookFont.homeSummary
        case .homeDate: NotebookFont.homeDate
        default: nil
        }
    }

    /// 缺省墨色。Margin labels and stamps use ink-2 since 23 October 2026 (the mock's ink-3 was too faint on a phone, Roger:
    /// "labels one size larger and darker"); ink-3 stays for drawn marks (pending icons, chevrons, dashed baselines).
    var color: NotebookColor {
        switch self {
        case .pageTitle, .pageState, .cardHeadline, .sectionTitle, .entrySentence, .body, .value, .heroValue, .factValue, .settingValue,
             .homeVerdict:
            .ink
        case .sectionCaption, .liveActivityCaption, .marginLabel, .factLabel, .headerLabel, .lead, .secondary, .fine, .unit,
             .heroUnit, .stamp, .homeSummary, .homeDate, .homeLabel:
            .ink2
        case .penCaption, .link, .chartNote, .homeToggle, .pageAdvice:
            .pen
        }
    }

    /// 与 `NotebookFont` 里这个角色同一个文字样式：字距与行距按它缩放。
    var relativeTo: Font.TextStyle {
        switch self {
        case .pageTitle, .pageState, .cardHeadline, .homeVerdict: .title
        case .sectionTitle, .value, .factValue: .title3
        case .sectionCaption, .penCaption, .liveActivityCaption: .caption
        case .marginLabel, .factLabel, .unit, .stamp: .caption2
        case .headerLabel, .body: .subheadline
        case .entrySentence, .settingValue, .homeSummary, .homeDate, .pageAdvice: .body
        case .lead, .homeToggle: .callout
        case .secondary, .fine, .link, .heroUnit, .homeLabel: .footnote
        case .heroValue: .largeTitle
        case .chartNote: .title3
        }
    }

    /// 字距（点，默认字号下）：样稿的 letter-spacing × 字号（the labels raised on 23 October 2026 keep the mock's em value）。
    var tracking: CGFloat {
        switch self {
        case .pageTitle: -0.135
        case .pageState: -0.17
        case .cardHeadline: -0.12
        case .sectionTitle: -0.06
        case .sectionCaption: 1.08
        case .penCaption: 0.945
        case .liveActivityCaption: 1.0
        case .marginLabel: 1.0
        case .factLabel: 0.875
        case .headerLabel: 0.96
        case .value: -0.2
        case .heroValue: -1.62
        case .factValue: -0.38
        case .settingValue: -0.17
        case .entrySentence, .lead, .body, .secondary, .fine, .link, .unit, .heroUnit, .stamp, .chartNote,
             .homeVerdict, .homeSummary, .homeDate, .homeLabel, .homeToggle, .pageAdvice:
            0
        }
    }

    /// 行与行之间多出的距离（点，默认字号下）：CSS 行高减去字体本身的 1.2 em；只给会折行的句子与段落。
    var lineSpacing: CGFloat {
        switch self {
        case .entrySentence: 1.0
        case .homeSummary: 1.6
        case .pageAdvice: 2.4
        case .lead: 4.1
        case .body: 3.9
        case .secondary: 1.4
        case .fine: 2.7
        default: 0
        }
    }
}

/// 套一个字样：字体、墨色（缺省是字样的墨色，调用方可以换）、按动态字体缩放的字距与行距。Under Bold Text the role is read for
/// the environment's weight (`NotebookFont.role(for:_:)`): its face one bundled step heavier.
///
/// A role that takes a font feature or a named fallback is drawn through CoreText at its size scaled the same way
/// (`NotebookFont.typeset`, "Roles drawn through CoreText" in NotebookFont.swift): Reddit Mono with its plain zero, a style on
/// a lining-figure role (`NotebookTextStyle.lining`) with lining figures, and in Chinese (the environment's locale) every
/// Alegreya role with lining figures and the titles in their calmer Chinese weight and size. A whole page can ask for lining
/// figures (`notebookLiningFigures`).
struct NotebookTextModifier: ViewModifier {
    let style: NotebookTextStyle
    let color: NotebookColor
    /// A colour of the caller's own in place of the token's (the scene Home's words on the picture, whose ink follows the time of
    /// day, not the appearance: `SceneInk`); nil: the token's.
    let ink: Color?
    /// What the style's role asks `NotebookFont.face` for (nil for none).
    private let request: NotebookFont.Request?
    @ScaledMetric private var tracking: CGFloat
    @ScaledMetric private var lineSpacing: CGFloat
    /// The role's size at the current text size (0 without a request).
    @ScaledMetric private var roleSize: CGFloat
    @Environment(\.legibilityWeight) private var legibilityWeight
    @Environment(\.locale) private var locale
    @Environment(\.notebookLiningFigures) private var liningFigures

    init(style: NotebookTextStyle, color: NotebookColor? = nil, ink: Color? = nil) {
        let request: NotebookFont.Request? = NotebookFont.request(of: { style.font })
        self.style = style
        self.color = color ?? style.color
        self.ink = ink
        self.request = request
        _tracking = ScaledMetric(wrappedValue: style.tracking, relativeTo: style.relativeTo)
        _lineSpacing = ScaledMetric(wrappedValue: style.lineSpacing, relativeTo: style.relativeTo)
        _roleSize = ScaledMetric(wrappedValue: request?.size ?? 0, relativeTo: request?.relativeTo ?? style.relativeTo)
    }

    func body(content: Content) -> some View {
        content
            .font(font)
            .kerning(tracking)
            .lineSpacing(lineSpacing)
            .foregroundStyle(ink ?? color.color)
    }

    private var font: Font {
        let chinese: Bool = NotebookFont.isChinese(locale)
        return NotebookFont.role(for: legibilityWeight) {
            NotebookFont.typeset(request, scaledSize: roleSize, lining: liningFigures || style.lining != nil, chinese: chinese) ?? style.font
        }
    }
}

private struct NotebookLiningFiguresKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    /// Every Alegreya role under it is set in lining figures, as Home's words and every Chinese text are: on the pages behind Home's
    /// picture and in Details, where hours, clock times and steps stand in sentences ("5 h 50 asleep, usually 7 h 36"), the face's own
    /// old-style figures read as shrunken.
    var notebookLiningFigures: Bool {
        get { self[NotebookLiningFiguresKey.self] }
        set { self[NotebookLiningFiguresKey.self] = newValue }
    }
}

/// A `NotebookFont` role set on its own, where a view takes the font but not the rest of a style (its own colour, no kerning):
/// read for the environment's weight, so Bold Text draws it one bundled face heavier (`NotebookFont.role(for:_:)`), and drawn
/// through CoreText when it takes a font feature or a named fallback, as `NotebookTextModifier` draws a style's role.
struct NotebookFontModifier: ViewModifier {
    let role: () -> Font
    /// What the role asks `NotebookFont.face` for (nil for none: a system font), and its size at the current text size.
    private let request: NotebookFont.Request?
    @ScaledMetric private var roleSize: CGFloat
    @Environment(\.legibilityWeight) private var legibilityWeight
    @Environment(\.locale) private var locale
    @Environment(\.notebookLiningFigures) private var liningFigures

    init(role: @escaping () -> Font) {
        let request: NotebookFont.Request? = NotebookFont.request(of: role)
        self.role = role
        self.request = request
        _roleSize = ScaledMetric(wrappedValue: request?.size ?? 0, relativeTo: request?.relativeTo ?? .body)
    }

    func body(content: Content) -> some View {
        let chinese: Bool = NotebookFont.isChinese(locale)
        let font: Font = NotebookFont.role(for: legibilityWeight) {
            NotebookFont.typeset(request, scaledSize: roleSize, lining: liningFigures, chinese: chinese) ?? role()
        }
        return content.font(font)
    }
}

/// A lining-figure role at a size the caller has scaled already: the words in the Home Screen widget's sky (25 December 2026,
/// D-UI-25), which follow the person's text size only as far as their band is high (`SceneLineBand.wordsSize(scale:)`), so the size
/// is the caller's sum and not a `@ScaledMetric` of the role's. Bold Text and the figures as everywhere else.
struct NotebookLineModifier: ViewModifier {
    let role: NotebookFont.LiningRole
    /// Points, scaled for the text size.
    let scaledSize: CGFloat
    @Environment(\.legibilityWeight) private var legibilityWeight
    @Environment(\.locale) private var locale

    func body(content: Content) -> some View {
        let request = NotebookFont.Request(face: role.face, size: role.size, relativeTo: role.relativeTo)
        let chinese: Bool = NotebookFont.isChinese(locale)
        let font: Font = NotebookFont.role(for: legibilityWeight) {
            NotebookFont.typeset(request, scaledSize: scaledSize, lining: true, chinese: chinese) ?? role.font
        }
        return content.font(font)
    }
}

extension View {
    /// Field Notebook 的字样（见 `NotebookTextStyle`）。`color` 换掉字样的缺省墨色（`nil` 用缺省）；换色只能经这里，
    /// 在后面再写 `.foregroundStyle` 不起作用。
    func notebookText(_ style: NotebookTextStyle, color: NotebookColor? = nil) -> some View {
        modifier(NotebookTextModifier(style: style, color: color))
    }

    /// The style in a colour of the caller's own (`ink`), where the words lie on the picture and take the time of day's ink, not the
    /// appearance's (the scene Home, `SceneInk`).
    func notebookText(_ style: NotebookTextStyle, ink: Color) -> some View {
        modifier(NotebookTextModifier(style: style, ink: ink))
    }

    /// One `NotebookFont` role (`.notebookFont(NotebookFont.lead)`) that follows Bold Text, in place of `.font(NotebookFont.lead)`,
    /// which always draws the regular face. The role is read when the view is drawn, under the environment's weight.
    func notebookFont(_ role: @autoclosure @escaping () -> Font) -> some View {
        modifier(NotebookFontModifier(role: role))
    }

    /// A lining-figure role at `scaledSize` points, a size the caller has scaled for the text size itself (`NotebookLineModifier`).
    func notebookLine(_ role: NotebookFont.LiningRole, scaledSize: CGFloat) -> some View {
        modifier(NotebookLineModifier(role: role, scaledSize: scaledSize))
    }
}

#if DEBUG
/// 预览：每个字样一行，浅色与深色各一份。
private struct NotebookTextStylePreview: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(NotebookTextStyle.allCases, id: \.self) { style in
                    Text(verbatim: String(describing: style) + " · Gentle slope 46 ms")
                        .notebookText(style)
                }
            }
            .padding()
        }
        .background(NotebookColor.paper.color)
    }
}

#Preview("Notebook type scale, light") {
    NotebookTextStylePreview()
}

#Preview("Notebook type scale, dark") {
    NotebookTextStylePreview()
        .preferredColorScheme(.dark)
}
#endif
