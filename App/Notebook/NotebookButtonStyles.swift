import SwiftUI

// Field Notebook 的按钮（D-UI-9；D-UI-10 第 20 条；样稿 `.primary`、`.primary.rust`、`.secondary`、`.link`、`.act`、`.pill`、`.iconbtn`）。
// Since 28 October 2026 the primary is the pen-outlined button of D-UI-15 mock S1 everywhere (`NotebookPrimaryButtonStyle`).
// 只管样子与按下态；字与图标由调用方给（`Label { Text("键") } icon: { MarkImage(.focus) }` 或只给 `Text`），标识也由调用方挂。
// iPhone 没有悬停：样稿的 hover 色一律只用于按下。点击区都不小于 44 pt（`NotebookMetrics.minimumHitTarget`）。
// 取代阶段 6 的 `.glassProminent` / `.glass` 与 `ActionButtonLabel`（`ActionButtonLabel` 随第 5 步的引导删掉；玻璃按钮随各屏换成 Notebook 一起没了，
// 第 6 步核过 App/ 里不再有）。

/// 主按钮的墨：钢笔蓝（缺省）或锈红（只用于「删除全部数据」，A5）。
enum NotebookButtonTone: Sendable {
    case ink
    case rust
}

/// The primary button: Roger's pen-outlined button (D-UI-15 mock S1, Home's Start focus) everywhere, in light and dark, since
/// 28 October 2026 (Roger, pointing at Home and the slope page: "全都改成这种形式啊"; before that a dark filled block, which he
/// had called "a bit abrupt" on Home). No fill; a 1.5-pt outline with 8-pt corners (concentric with a card's 16 pt at 8 pt in,
/// `NotebookMetrics.actionStripButtonCornerRadius`); the label and its icon in the outline's ink, Alegreya Sans Medium 17, the
/// icon 24 pt and 10 pt before the words; at least 50 pt high, 19 pt either side of the words and 14 pt before an icon (the
/// mock's 14 / 19 for Start focus). The label wraps at larger text sizes: the button grows, it never truncates or shrinks.
///
/// - `.ink` (the default): the outline and the label in pen, the app's colour for what can be tapped; pressed on `pen-wash`.
/// - `.rust` (only "Delete everything", A5): the outline and the label in rust; pressed on a faint rust wash (rust keeps 4.5:1
///   on it, on the sheet and on a night card).
/// - Not available (disabled, or while it works): the label in `ink-2` and the outline in `edge`, no pen, so it no longer reads
///   as tappable; the words stay legible (at least 5.8:1 on every surface).
///
/// Motion (docs/specs/notebook-motion.md, "Stamps press"): it presses like a rubber stamp, `stampPress` below, and nothing else
/// in this style belongs to the motion.
struct NotebookPrimaryButtonStyle: ButtonStyle {
    var tone: NotebookButtonTone = .ink

    func makeBody(configuration: Configuration) -> some View {
        NotebookPrimaryButtonBody(configuration: configuration, tone: tone)
    }
}

/// 主按钮的样子（读外观与是否可用要用 `@Environment`，放在一个视图里）。
private struct NotebookPrimaryButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let tone: NotebookButtonTone

    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    /// The space either side of the words, and how much less of it there is before an icon (19 − 5 = 14, the mock's).
    private static let wordsPadding: CGFloat = 19
    private static let iconSideTrim: CGFloat = 5
    private static let outlineWidth: CGFloat = 1.5
    /// The rust button's pressed wash: rust at this opacity (rust stays at 4.5:1 or more on it, light and dark, card and sheet).
    private static let rustWashOpacity: Double = 0.05

    var body: some View {
        configuration.label
            .labelStyle(NotebookButtonLabelStyle(iconSize: iconSize, spacing: 10, iconSideTrim: Self.iconSideTrim))
            .notebookFont(NotebookFont.button)
            .foregroundStyle(ink)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, Self.wordsPadding)
            .padding(.vertical, 8)
            .frame(minHeight: NotebookMetrics.buttonHeight)
            .background { outline }
            .contentShape(.rect)
            // Motion: the press only (docs/specs/notebook-motion.md, "Stamps press").
            .stampPress(configuration.isPressed && isEnabled)
    }

    /// The label's ink (and the outline's while the button can be tapped).
    private var ink: Color {
        guard isEnabled else { return NotebookColor.ink2.color }
        return tone == .rust ? NotebookColor.rust.color : NotebookColor.pen.color
    }

    private var outlineInk: Color {
        isEnabled ? ink : NotebookColor.edge.color
    }

    private var wash: Color {
        guard configuration.isPressed, isEnabled else { return Color.clear }
        return tone == .rust ? NotebookColor.rust.color.opacity(Self.rustWashOpacity) : NotebookColor.penWash.color
    }

    private var outline: some View {
        let shape = RoundedRectangle(cornerRadius: NotebookMetrics.actionStripButtonCornerRadius)
        return shape
            .fill(wash)
            .overlay { shape.strokeBorder(outlineInk, lineWidth: Self.outlineWidth) }
    }
}

/// 次按钮：没有底、钢笔蓝字（锈红的那一个只在删除弹层），高 50、圆角 6、图标 22、隔 7；按下垫 `pen-wash`（样稿 `.secondary`）。
/// Where it starts a line of its own under text (the strain alert card's "How do you feel?"), the caller moves it out by
/// `sidePadding`, so its icon or first letter sits on the text's left edge and the pressed wash reaches beyond it, as the pen
/// links are moved out by their 6 pt.
struct NotebookSecondaryButtonStyle: ButtonStyle {
    var tone: NotebookButtonTone = .ink

    /// The space either side of the label, inside the pressed wash.
    static let sidePadding: CGFloat = 10

    func makeBody(configuration: Configuration) -> some View {
        NotebookSecondaryButtonBody(configuration: configuration, tone: tone)
    }
}

private struct NotebookSecondaryButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let tone: NotebookButtonTone

    @ScaledMetric(relativeTo: .callout) private var iconSize: CGFloat = NotebookMetrics.smallIcon

    var body: some View {
        configuration.label
            .labelStyle(NotebookButtonLabelStyle(iconSize: iconSize, spacing: 7))
            .notebookFont(NotebookFont.secondaryButton)
            .foregroundStyle(tone == .rust ? NotebookColor.rust.color : NotebookColor.pen.color)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, NotebookSecondaryButtonStyle.sidePadding)
            .padding(.vertical, 6)
            .frame(minHeight: NotebookMetrics.buttonHeight)
            .background {
                RoundedRectangle(cornerRadius: 6)
                    .fill(configuration.isPressed ? NotebookColor.penWash.color : Color.clear)
            }
            .contentShape(.rect)
    }
}

/// 钢笔链接：钢笔蓝的字，没有框（样稿 `.link` 14 中等，来源行的「Open Health ›」、「Hide on Home again」、「标错了，删掉」；
/// `.act` 16 中等，设置里一行的动作）。`showsChevron` 在字后面跟一个 14 pt 的箭头。点击区至少 44 × 44（短字如「Skip」也够宽，
/// 字靠前对齐、不居中，调用方的 `.padding(.leading, -6)` 对齐照旧）；按下垫 `pen-wash`。
struct NotebookLinkButtonStyle: ButtonStyle {
    enum Size: Sendable {
        /// 14 中等：来源行与详情页里的链接。
        case small
        /// 16 中等：设置行里的动作。
        case regular
    }

    var size: Size = .small
    var showsChevron: Bool = false
    /// The link's ink. nil (the default): the pen, which follows the appearance, pressed on `pen-wash`, as everywhere on paper.
    /// Given: the label (and its chevron) in that ink and the pressed wash that ink at `inkWashOpacity`; for a link that lies on a
    /// painted picture, whose words take the painting's ink by the daylight it is lit at, not the appearance's pen (D-UI-17; the
    /// scene Home's first-run links over a painted, unsettled picture, `SceneHomeSketch.Plan.linksTakeWordsInk`).
    var ink: Color? = nil

    /// The pressed wash under a link in a given ink: that ink at this opacity (as faint as `pen-wash` is under the pen).
    static let inkWashOpacity: Double = 0.08

    func makeBody(configuration: Configuration) -> some View {
        NotebookLinkButtonBody(configuration: configuration, size: size, showsChevron: showsChevron, ink: ink)
    }
}

private struct NotebookLinkButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let size: NotebookLinkButtonStyle.Size
    let showsChevron: Bool
    let ink: Color?

    @ScaledMetric(relativeTo: .footnote) private var chevronSize: CGFloat = NotebookMetrics.linkChevron

    /// The label's ink: the given one, else the pen.
    private var labelInk: Color {
        ink ?? NotebookColor.pen.color
    }

    /// The pressed wash: the given ink, faint, else `pen-wash`; nothing while not pressed.
    private var wash: Color {
        guard configuration.isPressed else { return Color.clear }
        guard let ink else { return NotebookColor.penWash.color }
        return ink.opacity(NotebookLinkButtonStyle.inkWashOpacity)
    }

    var body: some View {
        HStack(spacing: 2) {
            configuration.label
                .multilineTextAlignment(.leading)
            if showsChevron {
                MarkImage(.chevron)
                    .frame(width: chevronSize, height: chevronSize)
            }
        }
        .notebookFont(size == .small ? NotebookFont.link : NotebookFont.secondaryButton)
        .foregroundStyle(labelInk)
        .padding(.horizontal, 6)
        .frame(minWidth: NotebookMetrics.minimumHitTarget, minHeight: NotebookMetrics.minimumHitTarget, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 6)
                .fill(wash)
        }
        .contentShape(.rect)
    }
}

/// The chevron after a pen link, as `NotebookLinkButtonStyle` draws it with `showsChevron` (14 pt mark, scaled with the footnote
/// style; color and font come from the style), for a link that lays out its words and chevron in `LabelStampLayout` so the words
/// are offered the whole line (the night-data page's "Use Apple Watch at night instead ›", `ExampleLink`). Decorative: `MarkImage`
/// is not read by VoiceOver.
struct LinkChevron: View {
    @ScaledMetric(relativeTo: .footnote) private var size: CGFloat = NotebookMetrics.linkChevron

    var body: some View {
        MarkImage(.chevron)
            .frame(width: size, height: size)
    }
}

/// 描边药丸：1 pt 钢笔蓝的框、钢笔蓝 15 中等的字，高至少 44（样稿 `.pill`：落点卡片的 Useful / Not relevant、详情页的 Show）。
/// 按下垫 `pen-wash`。`minWidth` 给落点卡片那一对（96）。
///
/// Its corners are the primary button's 8 pt (`cornerRadius`; decided by the lead, 10 November 2026, design QA finding 16): the
/// mock's 4 pt is from 9 October, before the cards became 16-pt round, and beside the primary on the same card the two outlines
/// read as two families. It stays the smaller sibling: a 1-pt line and 44 pt high.
struct NotebookPillButtonStyle: ButtonStyle {
    var minWidth: CGFloat? = nil

    /// The outline's corners: the primary button's.
    static let cornerRadius: CGFloat = NotebookMetrics.actionStripButtonCornerRadius

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .notebookFont(NotebookFont.emphasis)
            .foregroundStyle(NotebookColor.pen.color)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .frame(minWidth: minWidth, minHeight: NotebookMetrics.minimumHitTarget)
            .background {
                RoundedRectangle(cornerRadius: Self.cornerRadius)
                    .fill(configuration.isPressed ? NotebookColor.penWash.color : Color.clear)
            }
            .overlay {
                RoundedRectangle(cornerRadius: Self.cornerRadius)
                    .strokeBorder(NotebookColor.pen.color, lineWidth: NotebookMetrics.hairline)
            }
            .contentShape(.rect)
            // Motion: the press only (docs/specs/notebook-motion.md, "Stamps press").
            .stampPress(configuration.isPressed)
    }
}

/// 图标按钮：44 × 44、圆角 12、墨色图标，按下垫 `ink-wash`（样稿 `.iconbtn`：首页的设置、页眉的返回、弹层的关闭）。
/// 图标的尺寸由调用方给（页眉 24、关闭 22）；读屏的标签也由调用方给（`.accessibilityLabel(Text("common.close"))`）。
struct NotebookIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(NotebookColor.ink.color)
            .frame(minWidth: NotebookMetrics.minimumHitTarget, minHeight: NotebookMetrics.minimumHitTarget)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .fill(configuration.isPressed ? NotebookColor.inkWash.color : Color.clear)
            }
            .contentShape(.rect)
    }
}

/// 整行是一个按钮时（读数条目、横线行、数据页的动作行）：按下整行垫 `pen-wash-strong`（样稿 `.entry:has(.hit:active)`）。
/// A row that is a card of its own (Home's Notes entries) uses `NotebookPieceRowButtonStyle`.
///
/// On a card (`notebookCardEdges`) the wash is a rounded patch 8 pt inside the card's edges and 2 pt inside the row (8-pt
/// corners, concentric with the card's), so a pressed row never crosses the card's own edge or corners. `tone: .rust` (the
/// delete row) presses on a faint rust wash instead, which keeps its rust title at 4.5:1 on a night card.
struct NotebookRowButtonStyle: ButtonStyle {
    var tone: NotebookButtonTone = .ink

    func makeBody(configuration: Configuration) -> some View {
        NotebookRowButtonBody(configuration: configuration, tone: tone)
    }
}

/// 整行按钮的样子（读所在的卡要用 `@Environment`，放在一个视图里）。
private struct NotebookRowButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let tone: NotebookButtonTone

    @Environment(\.notebookCardEdges) private var cardEdges

    /// How far a pressed row's wash keeps inside the card's edges, and inside the row above and below.
    private static let cardWashInset: CGFloat = 8
    private static let cardWashRowInset: CGFloat = 2
    private static let rustWashOpacity: Double = 0.05

    var body: some View {
        configuration.label
            .background { wash }
            .contentShape(.rect)
            // Motion: the press only (docs/specs/notebook-motion.md, "Stamps press").
            .stampPress(configuration.isPressed, as: .row)
    }

    @ViewBuilder
    private var wash: some View {
        if let cardEdges {
            RoundedRectangle(cornerRadius: NotebookMetrics.actionStripButtonCornerRadius)
                .fill(configuration.isPressed ? washColor : Color.clear)
                .padding(.leading, cardEdges.leading + Self.cardWashInset)
                .padding(.trailing, cardEdges.trailing + Self.cardWashInset)
                .padding(.vertical, Self.cardWashRowInset)
        } else {
            Rectangle()
                .fill(configuration.isPressed ? washColor : Color.clear)
        }
    }

    private var washColor: Color {
        tone == .rust ? NotebookColor.rust.color.opacity(Self.rustWashOpacity) : NotebookColor.penWashStrong.color
    }
}

/// 按钮里的图标 + 字：图标是模板记号（跟字同色），尺寸由按钮样式按动态字体给；字可折行。`iconSideTrim` moves the icon that much
/// into the button's padding (the primary button keeps 19 pt beside words and 14 pt before an icon).
struct NotebookButtonLabelStyle: LabelStyle {
    let iconSize: CGFloat
    let spacing: CGFloat
    var iconSideTrim: CGFloat = 0

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: spacing) {
            configuration.icon
                .frame(width: iconSize, height: iconSize)
            configuration.title
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, -iconSideTrim)
    }
}

extension ButtonStyle where Self == NotebookPrimaryButtonStyle {
    /// The primary button (pen outline). The rust one is `NotebookPrimaryButtonStyle(tone: .rust)`.
    static var notebookPrimary: NotebookPrimaryButtonStyle { NotebookPrimaryButtonStyle() }
}

extension ButtonStyle where Self == NotebookSecondaryButtonStyle {
    /// 次按钮（钢笔蓝字）。
    static var notebookSecondary: NotebookSecondaryButtonStyle { NotebookSecondaryButtonStyle() }
}

extension ButtonStyle where Self == NotebookLinkButtonStyle {
    /// 钢笔链接。`ink`: nil (the default) for the pen; a link on a painted picture passes the words' ink (`NotebookLinkButtonStyle.ink`).
    static func notebookLink(
        _ size: NotebookLinkButtonStyle.Size = .small, showsChevron: Bool = false, ink: Color? = nil
    ) -> NotebookLinkButtonStyle {
        NotebookLinkButtonStyle(size: size, showsChevron: showsChevron, ink: ink)
    }
}

extension ButtonStyle where Self == NotebookPillButtonStyle {
    /// 描边药丸。
    static var notebookPill: NotebookPillButtonStyle { NotebookPillButtonStyle() }
}

extension ButtonStyle where Self == NotebookIconButtonStyle {
    /// 44 pt 的图标按钮。
    static var notebookIcon: NotebookIconButtonStyle { NotebookIconButtonStyle() }
}

#if DEBUG
/// 预览：每种按钮一个，含 Start focus（D-UI-15 S1）、主按钮与不可用的主按钮（同一种描边）与锈红；放在纸上与卡上；浅色与深色各一份。
private struct NotebookButtonStylesPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            buttons
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, NotebookMetrics.trailingGutter)
            NotebookCard(seed: 2, top: 12, bottom: 12) {
                buttons
                    .padding(.leading, NotebookMetrics.textLeading)
                    .padding(.trailing, NotebookMetrics.pieceTextInset)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 24)
        .notebookPage()
    }

    private var buttons: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 4) {
                Button {} label: {
                    Label {
                        Text(verbatim: "Start focus")
                    } icon: {
                        MarkImage(.focus)
                    }
                }
                .buttonStyle(.notebookPrimary)
                Button {} label: {
                    Label {
                        Text(verbatim: "How do you feel?")
                    } icon: {
                        MarkImage(.checkIn)
                    }
                }
                .buttonStyle(.notebookSecondary)
            }
            HStack(spacing: 8) {
                Button {} label: { Text(verbatim: "Unlock") }
                    .buttonStyle(.notebookPrimary)
                Button {} label: { Text(verbatim: "Save") }
                    .buttonStyle(.notebookPrimary)
                    .disabled(true)
            }
            Button {} label: {
                Label {
                    Text(verbatim: "Delete everything")
                } icon: {
                    MarkImage(.trash)
                }
            }
            .buttonStyle(NotebookPrimaryButtonStyle(tone: .rust))
            HStack(spacing: 8) {
                Button {} label: { Text(verbatim: "Useful") }
                    .buttonStyle(NotebookPillButtonStyle(minWidth: 96))
                Button {} label: { Text(verbatim: "Open Health") }
                    .buttonStyle(.notebookLink(showsChevron: true))
                Button {} label: {
                    MarkImage(.close)
                        .frame(width: NotebookMetrics.smallIcon, height: NotebookMetrics.smallIcon)
                }
                .buttonStyle(.notebookIcon)
            }
        }
    }
}

#Preview("Buttons, light") {
    NotebookButtonStylesPreview()
}

#Preview("Buttons, dark") {
    NotebookButtonStylesPreview()
        .preferredColorScheme(.dark)
}
#endif
