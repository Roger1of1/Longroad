import SwiftUI

// Field Notebook 的按钮（D-UI-9；D-UI-10 第 20 条；样稿 `.primary`、`.primary.rust`、`.secondary`、`.link`、`.act`、`.pill`、`.iconbtn`）。
// 只管样子与按下态；字与图标由调用方给（`Label { Text("键") } icon: { MarkImage(.focus) }` 或只给 `Text`），标识也由调用方挂。
// iPhone 没有悬停：样稿的 hover 色一律只用于按下。点击区都不小于 44 pt（`NotebookMetrics.minimumHitTarget`）。
// 取代阶段 6 的 `.glassProminent` / `.glass` 与 `ActionButtonLabel`（`ActionButtonLabel` 随第 5 步的引导删掉；玻璃按钮随各屏换成 Notebook 一起没了，
// 第 6 步核过 App/ 里不再有）。

/// 主按钮的墨：石墨（缺省）或锈红（只用于「删除全部数据」，A5）。
enum NotebookButtonTone: Sendable {
    case ink
    case rust
}

/// 主按钮：实心墨底、纸色字，内缩 3 pt 一道 1 pt 的细环（样稿 `inset 0 0 0 3px ink, inset 0 0 0 4px --primary-ring`）；高 50、圆角 4、
/// 图标 24、隔 10。按下换 `primary-pressed`（锈红换 `rust-pressed`），不可用时 `primary-disabled`。
///
/// 深色（A12；D-UI-10 第 20 条）：主按钮缺省仍是实心（粉笔底、夜纸色字）。
///
/// Outlined (`outlined: true`; D-UI-15 mock S1, Roger 27 October 2026: the dark filled block was "a bit abrupt"): Home's
/// "Start focus" and the "End focus" it turns into, in both appearances: no fill, a 1.5-pt pen outline, the icon and the label in
/// pen, corner radius 5, padding 14 / 19; pressed on `pen-wash`. It is the only outlined thing on Home, so it still reads as the
/// main button, in the app's tap colour. Rust is never outlined.
/// 字可折行（大字号下按钮长高，不截断、不缩字）。
struct NotebookPrimaryButtonStyle: ButtonStyle {
    var tone: NotebookButtonTone = .ink
    var outlined: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        NotebookPrimaryButtonBody(configuration: configuration, tone: tone, outlined: outlined)
    }
}

/// 主按钮的样子（读外观与是否可用要用 `@Environment`，放在一个视图里）。
private struct NotebookPrimaryButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let tone: NotebookButtonTone
    let outlined: Bool

    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    private var isOutlined: Bool { outlined && tone == .ink }

    var body: some View {
        configuration.label
            .labelStyle(NotebookButtonLabelStyle(iconSize: iconSize, spacing: 10))
            .font(NotebookFont.button)
            .foregroundStyle(labelColor)
            .multilineTextAlignment(.leading)
            .padding(.leading, isOutlined ? 14 : 15)
            .padding(.trailing, isOutlined ? 19 : 20)
            .padding(.vertical, 8)
            .frame(minHeight: NotebookMetrics.buttonHeight)
            .background { background }
            .contentShape(.rect)
    }

    private var labelColor: Color {
        isOutlined ? NotebookColor.pen.color : NotebookColor.paper.color
    }

    private var fill: Color {
        if !isEnabled { return NotebookColor.primaryDisabled.color }
        switch tone {
        case .ink: return configuration.isPressed ? NotebookColor.primaryPressed.color : NotebookColor.ink.color
        case .rust: return configuration.isPressed ? NotebookColor.rustPressed.color : NotebookColor.rust.color
        }
    }

    private var ring: Color {
        tone == .rust ? NotebookColor.rustRing.color : NotebookColor.primaryRing.color
    }

    @ViewBuilder
    private var background: some View {
        let shape = RoundedRectangle(cornerRadius: isOutlined ? 5 : NotebookMetrics.buttonCornerRadius)
        if isOutlined {
            shape
                .fill(configuration.isPressed ? NotebookColor.penWash.color : Color.clear)
                .overlay { shape.strokeBorder(NotebookColor.pen.color, lineWidth: 1.5) }
        } else {
            shape
                .fill(fill)
                .overlay {
                    RoundedRectangle(cornerRadius: 1)
                        .strokeBorder(ring, lineWidth: NotebookMetrics.hairline)
                        .padding(3)
                }
        }
    }
}

/// 次按钮：没有底、钢笔蓝字（锈红的那一个只在删除弹层），高 50、圆角 6、图标 22、隔 7；按下垫 `pen-wash`（样稿 `.secondary`）。
struct NotebookSecondaryButtonStyle: ButtonStyle {
    var tone: NotebookButtonTone = .ink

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
            .font(NotebookFont.secondaryButton)
            .foregroundStyle(tone == .rust ? NotebookColor.rust.color : NotebookColor.pen.color)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 10)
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

    func makeBody(configuration: Configuration) -> some View {
        NotebookLinkButtonBody(configuration: configuration, size: size, showsChevron: showsChevron)
    }
}

private struct NotebookLinkButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let size: NotebookLinkButtonStyle.Size
    let showsChevron: Bool

    @ScaledMetric(relativeTo: .footnote) private var chevronSize: CGFloat = NotebookMetrics.linkChevron

    var body: some View {
        HStack(spacing: 2) {
            configuration.label
                .multilineTextAlignment(.leading)
            if showsChevron {
                MarkImage(.chevron)
                    .frame(width: chevronSize, height: chevronSize)
            }
        }
        .font(size == .small ? NotebookFont.link : NotebookFont.secondaryButton)
        .foregroundStyle(NotebookColor.pen.color)
        .padding(.horizontal, 6)
        .frame(minWidth: NotebookMetrics.minimumHitTarget, minHeight: NotebookMetrics.minimumHitTarget, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 6)
                .fill(configuration.isPressed ? NotebookColor.penWash.color : Color.clear)
        }
        .contentShape(.rect)
    }
}

/// 描边药丸：1 pt 钢笔蓝的框、圆角 4、钢笔蓝 15 中等的字，高至少 44（样稿 `.pill`：落点卡片的 Useful / Not relevant、详情页的 Show）。
/// 按下垫 `pen-wash`。`minWidth` 给落点卡片那一对（96）。
struct NotebookPillButtonStyle: ButtonStyle {
    var minWidth: CGFloat? = nil

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(NotebookFont.emphasis)
            .foregroundStyle(NotebookColor.pen.color)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .frame(minWidth: minWidth, minHeight: NotebookMetrics.minimumHitTarget)
            .background {
                RoundedRectangle(cornerRadius: NotebookMetrics.buttonCornerRadius)
                    .fill(configuration.isPressed ? NotebookColor.penWash.color : Color.clear)
            }
            .overlay {
                RoundedRectangle(cornerRadius: NotebookMetrics.buttonCornerRadius)
                    .strokeBorder(NotebookColor.pen.color, lineWidth: NotebookMetrics.hairline)
            }
            .contentShape(.rect)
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
/// A row on a paper piece (Home's Notes entries, D-UI-15) washes only its part of the piece: `washInsets` keeps the wash off
/// the pad either side. The whole row stays the tap target.
struct NotebookRowButtonStyle: ButtonStyle {
    var washInsets = EdgeInsets()

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                Rectangle()
                    .fill(configuration.isPressed ? NotebookColor.penWashStrong.color : Color.clear)
                    .padding(washInsets)
            }
            .contentShape(.rect)
    }
}

/// 按钮里的图标 + 字：图标是模板记号（跟字同色），尺寸由按钮样式按动态字体给；字可折行。
struct NotebookButtonLabelStyle: LabelStyle {
    let iconSize: CGFloat
    let spacing: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: spacing) {
            configuration.icon
                .frame(width: iconSize, height: iconSize)
            configuration.title
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension ButtonStyle where Self == NotebookPrimaryButtonStyle {
    /// 主按钮（实心墨底）。锈红与描边的那两种直接写 `NotebookPrimaryButtonStyle(tone: .rust)`、
    /// `NotebookPrimaryButtonStyle(outlined: true)`。
    static var notebookPrimary: NotebookPrimaryButtonStyle { NotebookPrimaryButtonStyle() }
}

extension ButtonStyle where Self == NotebookSecondaryButtonStyle {
    /// 次按钮（钢笔蓝字）。
    static var notebookSecondary: NotebookSecondaryButtonStyle { NotebookSecondaryButtonStyle() }
}

extension ButtonStyle where Self == NotebookLinkButtonStyle {
    /// 钢笔链接。
    static func notebookLink(_ size: NotebookLinkButtonStyle.Size = .small, showsChevron: Bool = false) -> NotebookLinkButtonStyle {
        NotebookLinkButtonStyle(size: size, showsChevron: showsChevron)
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
/// 预览：每种按钮一个，含不可用的主按钮、描边的 Start focus（D-UI-15 S1，两种外观都描边）与锈红；浅色与深色各一份。
private struct NotebookButtonStylesPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 4) {
                Button {} label: {
                    Label {
                        Text(verbatim: "Start focus")
                    } icon: {
                        MarkImage(.focus)
                    }
                }
                .buttonStyle(NotebookPrimaryButtonStyle(outlined: true))
                Button {} label: {
                    Label {
                        Text(verbatim: "How do you feel?")
                    } icon: {
                        MarkImage(.checkIn)
                    }
                }
                .buttonStyle(.notebookSecondary)
            }
            Button {} label: { Text(verbatim: "Unlock Longroad") }
                .buttonStyle(.notebookPrimary)
            Button {} label: { Text(verbatim: "Continue") }
                .buttonStyle(.notebookPrimary)
                .disabled(true)
            Button {} label: {
                Label {
                    Text(verbatim: "Delete all data")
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
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, NotebookMetrics.trailingGutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 24)
        .notebookPage()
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
