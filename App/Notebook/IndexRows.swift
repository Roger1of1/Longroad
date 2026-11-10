import SwiftUI

// 索引页的几种行（样稿 unlock-settings-methods 的 `.ln` 开关行、`.tick`、`.drow`、`.note`、`.status-line`、`.done`、`.acts`）。
// 带值、带箭头的普通行用 `RuledRow`；这里是它之外的几种。字都由调用方给（`Text("键")`），标识由调用方挂。

/// 开关行（样稿 `.ln[role=switch]` + `.tick`）：名字（可带一行说明）、右边一个印出来的小方框，开着时钢笔蓝的勾越出框外；整行是 44 pt 以上的点击区。
/// 读屏按系统开关读（`accessibilityRepresentation` 换成一个 `Toggle`：「Body age, switch button, on」），说明当作提示。
struct TickBoxRow: View {
    let title: Text
    let subtitle: Text?
    @Binding var isOn: Bool

    init(title: Text, subtitle: Text? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.subtitle = subtitle
        _isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            title
        }
        .toggleStyle(TickBoxToggleStyle(title: title, subtitle: subtitle))
    }
}

/// 开关行的样子：整行是一个按钮（按下垫 `pen-wash-strong`），读屏换成系统开关。
private struct TickBoxToggleStyle: ToggleStyle {
    let title: Text
    let subtitle: Text?

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            RuledRow(title: title, subtitle: subtitle, showsLeader: false) {
                TickBox(isOn: configuration.isOn)
            }
        }
        .buttonStyle(NotebookRowButtonStyle())
        // The represented switch hides its label (`labelsHidden`) and carries the name as its accessibility label instead:
        // with the label shown, the system switch laid the title out as a static text of its own, never drawn, at the row's
        // top-left corner, and the audit measured that phantom "Body age" on bare paper (contrast 1.6:1, Mac close-out of
        // 22 October 2026). VoiceOver still reads "Body age, switch button, on" plus the hint.
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) {
                title
            }
            .toggleStyle(.switch)
            .labelsHidden()
            .accessibilityLabel(title)
            .accessibilityHint(subtitle ?? Text(verbatim: ""))
        }
    }
}

/// 印出来的小方框（样稿 `.tick`：22 × 22、1.25 pt 的 `ink-3` 边、圆角 3）；开着时 29 pt 的钢笔蓝勾越出框的左上（−1, −9）。装饰，读屏不读。
struct TickBox: View {
    let isOn: Bool

    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 22

    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .strokeBorder(NotebookColor.ink3.color, lineWidth: 1.25)
            .frame(width: side, height: side)
            .overlay(alignment: .topLeading) {
                if isOn {
                    MarkImage(.check)
                        .frame(width: checkSide, height: checkSide)
                        .foregroundStyle(NotebookColor.pen.color)
                        .offset(x: -1, y: -9 * side / 22)
                }
            }
            .padding(.leading, 4)
            .padding(.trailing, 3)
            .accessibilityHidden(true)
    }

    private var checkSide: CGFloat {
        side * 29 / 22
    }
}

/// 数据页的动作行（样稿 `.drow`，读数条目的样子）：页边栏里一个记号，标题（17.5 中等，钢笔蓝——能点的；「删除全部数据」是锈红，A5）与一句说明
///（14，次要墨），下面一条印刷横线。整行是一个按钮，按下整行垫 `pen-wash-strong`（the rust row a faint rust wash, so its title keeps
/// 4.5:1 on a night card）；不可用时标题与记号退到 `ink-3`。On a card the mark sits in the card's left column.
struct ActionEntryRow: View {
    let mark: NotebookMark
    let title: Text
    let detail: Text
    let tone: NotebookButtonTone
    let action: () -> Void

    init(mark: NotebookMark, title: Text, detail: Text, tone: NotebookButtonTone = .ink, action: @escaping () -> Void) {
        self.mark = mark
        self.title = title
        self.detail = detail
        self.tone = tone
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            ActionEntryRowLabel(mark: mark, title: title, detail: detail, tone: tone)
        }
        .buttonStyle(NotebookRowButtonStyle(tone: tone))
    }
}

/// 动作行的版面（读 `isEnabled` 要在按钮里面的视图上读）。
private struct ActionEntryRowLabel: View {
    let mark: NotebookMark
    let title: Text
    let detail: Text
    let tone: NotebookButtonTone

    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    private var ink: NotebookColor {
        guard isEnabled else { return .ink3 }
        return tone == .rust ? .rust : .pen
    }

    var body: some View {
        SurfaceMarginRow(alignment: .top) {
            MarkImage(mark)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(ink.color)
                .padding(.top, 17)
        } content: {
            VStack(alignment: .leading, spacing: 3) {
                title
                    .notebookText(.entrySentence, color: ink)
                detail
                    .notebookText(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 14)
            .padding(.bottom, 15)
            .padding(.trailing, 18)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(NotebookColor.rule.color)
                    .frame(height: NotebookMetrics.hairline)
                    .padding(.trailing, NotebookMetrics.trailingGutter)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(.rect)
    }
}

/// 页边注（样稿 `.note`、`.lnote`）：页边栏里一个 22 pt 的记号，正文列里一句小字（13.5，次要墨）。读屏当一句读。
/// On a card (`NotebookCard`) the mark sits in the card's left column (`SurfaceMarginRow`): a group's note is fine print on its card.
struct MarginNote: View {
    let mark: NotebookMark
    let text: Text

    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = NotebookMetrics.smallIcon

    var body: some View {
        SurfaceMarginRow(alignment: .top) {
            MarkImage(mark)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(NotebookColor.ink.color)
                .padding(.top, 1)
        } content: {
            text
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.trailing, 22)
        }
        .padding(.top, 18)
        .accessibilityElement(children: .combine)
    }
}

/// 状态行（样稿 `.status-line`、`.msg`：「No toasts, no green」——结果写成纸上的一句话）：可选的一句粗一点的标题（14 中等，墨色）+ 一句说明
///（13.5，次要墨）。从调用方给的位置起排（通常在正文列里）；读屏当一句读。
struct StatusLine: View {
    let headline: Text?
    let message: Text?

    init(_ message: Text?, headline: Text? = nil) {
        self.message = message
        self.headline = headline
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let headline {
                headline
                    .notebookText(.link, color: .ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let message {
                message
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// 做完了的记号（样稿 `.done`：小型大写的钢笔蓝字 + 20 pt 的勾，「Access requested」「Connected」）：取代引发它的那个按钮。不用绿色、不弹提示。
struct DoneMark: View {
    let text: Text

    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 20

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            MarkImage(.check)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(NotebookColor.pen.color)
            text
                .notebookText(.penCaption)
                .fixedSize(horizontal: false, vertical: true)
        }
        // The check's ink starts on the line's left edge (`NotebookMetrics.checkLeadingBearing`).
        .padding(.leading, -iconSize * NotebookMetrics.checkLeadingBearing)
        .frame(minHeight: NotebookMetrics.minimumHitTarget)
        .accessibilityElement(children: .combine)
    }
}

/// 一行钢笔链接（样稿 `.acts`：设置里一节末尾的「Unlock for $12.99 · Restore purchases」）：从正文列起，放不下就折到下一行（大字号时竖排）。
/// 下面一条印刷横线，和横线行对齐。Side by side or stacked, one set of links (`RowOrColumnLayout`), not a `ViewThatFits` with
/// two copies (the audit flags texts in its hidden copy, see `RowOrColumnLayout`).
struct RuledActions<Actions: View>: View {
    let actions: Actions

    init(@ViewBuilder actions: () -> Actions) {
        self.actions = actions()
    }

    var body: some View {
        RowOrColumnLayout(rowSpacing: 6, columnSpacing: 0) {
            actions
        }
        .padding(.leading, NotebookMetrics.textLeading - 6)
        .padding(.trailing, NotebookMetrics.trailingGutter)
        .padding(.vertical, 1)
        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
        .overlay(alignment: .bottom) {
            NotebookRule()
        }
    }
}

#if DEBUG
/// 预览：开关行、动作行（一行锈红）、页边注、状态行、做完了的记号、一行链接；浅色与深色各一份。
private struct IndexRowsPreview: View {
    @State private var isOn = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                NotebookRule()
                TickBoxRow(title: Text(verbatim: "Rate focus sessions"),
                           subtitle: Text(verbatim: "Ratings teach the forecast what works for you."), isOn: $isOn)
                RuledActions {
                    Button {} label: { Text(verbatim: "Unlock for $12.99") }
                        .buttonStyle(.notebookLink(.regular))
                    Button {} label: { Text(verbatim: "Restore purchases") }
                        .buttonStyle(.notebookLink(.regular))
                }
                ActionEntryRow(mark: .export, title: Text(verbatim: "Export encrypted backup"),
                               detail: Text(verbatim: "The only way to move your data to a new iPhone."), action: {})
                ActionEntryRow(mark: .trash, title: Text(verbatim: "Delete all data"),
                               detail: Text(verbatim: "You see what’s deleted and what isn’t first."), tone: .rust, action: {})
                MarginNote(mark: .tag, text: Text(verbatim: "Export, import, and delete keep working whether or not Longroad is unlocked."))
                StatusLine(Text(verbatim: "This Apple Account has no Longroad trial or unlock to restore."),
                           headline: Text(verbatim: "No purchases found"))
                    .padding(.leading, NotebookMetrics.textLeading)
                    .padding(.top, 12)
                DoneMark(text: Text(verbatim: "Access requested"))
                    .padding(.leading, NotebookMetrics.textLeading)
            }
            .padding(.top, 24)
        }
        .notebookPage()
    }
}

#Preview("Index rows, light") {
    IndexRowsPreview()
}

#Preview("Index rows, dark") {
    IndexRowsPreview()
        .preferredColorScheme(.dark)
}
#endif
