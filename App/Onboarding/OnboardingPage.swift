import SwiftUI

/// 每一页共用的页眉与翻页信息（`OnboardingContent` 按模型此刻的状态给）：页码（A8，不带总数）、能不能退一页、退一页的动作、
/// 端口调用进行中（页脚整行不可点）与标题的读屏焦点（每翻一页落在新一页的标题上）。
struct OnboardingPageContext {
    let pageNumber: Int
    let canGoBack: Bool
    let isBusy: Bool
    let titleFocus: AccessibilityFocusState<Bool>.Binding
    let back: () -> Void
}

/// 引导的一页（Field Notebook 样稿 first-launch 的 `.leaf`；D-UI-10 第 17 条）：笔记本的纸（淡印方格下移 7、杏色双页边线），
/// 顶上一行页眉（`OnboardingPageHeader`：页边栏里的返回、小型大写的页名、「Page N」与走过的刻痕），中间一条可滚动的正文，
/// 底下是页脚（`PageFooter`：小字、一个长链接，然后是**每页同一个位置**的动作行）。
///
/// - 页脚在滚动区之外（不浮在正文上）：正文滚到底时最后一行在页脚之上，大字号下也不被盖住。试用一页没有页脚
///   （试用按钮在条款下面的正文里，D-UI-10 第 12 条），用不带 `foot` 的初始化方法。
/// - 正文是一个容器元素，标识由调用方给（`onboarding.step.<步>`，UI 测试与截图巡览的锚点）；标题与各块各自从正文列（72）起排，
///   有页边记号的行（横线行、页边注）铺满整页宽。底下留 26。
/// - On the aged pad (D-UI-15 v3; Roger, 28 October 2026: "全都改成这种形式"): the title, its lead and fine print stay on the pad;
///   the information sits on cards (`NotebookCard`), Home's cards: 16 pt inside the screen's edges, 12 pt apart, the margin icons in
///   each card's left column. A list of short statements shares one card, ruled between its rows; an entry (a label and a
///   sentence, like Home's Notes entries) is a card of its own. The buttons stay in the footer on the pad, in the shared styles.
/// - 页脚整行在端口调用进行中不可点（`context.isBusy`：连接、申请权限、收尾）。
struct OnboardingPage<Content: View, Foot: View>: View {
    let context: OnboardingPageContext
    /// The page's name in the header, with its number and tally marks after it; nil: the header is the way back alone (the page behind
    /// "Use my data", which is no lesson and no step of a count).
    let label: Text?
    let identifier: String
    let content: Content
    let foot: Foot?

    /// The scroll view's visible height, measured, for a page that fits itself to one screen (the tour, U-10;
    /// `onboardingVisibleHeight`).
    @State private var visibleHeight: CGFloat = 0

    init(
        context: OnboardingPageContext,
        label: Text?,
        identifier: String,
        @ViewBuilder content: () -> Content,
        @ViewBuilder foot: () -> Foot
    ) {
        self.context = context
        self.label = label
        self.identifier = identifier
        self.content = content()
        self.foot = foot()
    }

    var body: some View {
        VStack(spacing: 0) {
            OnboardingPageHeader(label: label, pageNumber: context.pageNumber, canGoBack: context.canGoBack, back: context.back)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    content
                }
                .arrivesOnce(at: "onboarding." + identifier)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
                .padding(.bottom, 26)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(identifier)
                .environment(\.onboardingVisibleHeight, visibleHeight)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { height in
                if visibleHeight != height { visibleHeight = height }
            }
            if let foot {
                PageFooter {
                    foot
                }
                .disabled(context.isBusy)
            }
        }
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
        // VoiceOver's escape (two-finger Z) is handled by `OnboardingContent` on the onboarding container. Hung here, on a VStack
        // that is not an accessibility element, it evidently landed on every element outside the body container, the hidden paper
        // and the back-button slot included: the audit reported those as unlabeled elements, and the page name and page mark as
        // controls with too small a hit area.
    }
}

/// The visible height of the onboarding page's scroll view (0 until measured): a page that fits itself to one screen reads it
/// (the tour's picture, `TourExampleSize`). The page's own paddings (6 above, 26 below the content) are inside it.
private struct OnboardingVisibleHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var onboardingVisibleHeight: CGFloat {
        get { self[OnboardingVisibleHeightKey.self] }
        set { self[OnboardingVisibleHeightKey.self] = newValue }
    }
}

extension OnboardingPage where Foot == EmptyView {
    /// 没有页脚的一页（试用：按钮在条款下面的正文里）。
    init(context: OnboardingPageContext, label: Text?, identifier: String, @ViewBuilder content: () -> Content) {
        self.context = context
        self.label = label
        self.identifier = identifier
        self.content = content()
        self.foot = nil
    }
}

/// 页眉（样稿 `.ohdr`，高 48）：页边栏里 44 × 44 的返回键（`back` 记号 24；第一页是一块同样宽的空白，页名不挪位），右隔 20 是小型大写的页名
///（15，次要墨，与首页的日期同一字样），再隔 9 是「Page N」（Reddit Mono 11，最淡的墨），最右是走过的页数的刻痕（`TallyGates`，
/// 只画走过的，A8：不露出总数）。
///
/// 读屏：返回键读「Back」；页名是一句静态文字；「Page N」与刻痕合成一个元素（标识 `onboarding.progressDots`，沿用旧的进度点）。
/// 大字号下页名折行，不截断。
/// `label` nil: the back button alone, no name, number or tally marks.
struct OnboardingPageHeader: View {
    let label: Text?
    let pageNumber: Int
    let canGoBack: Bool
    let back: () -> Void

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            backButton
            // The page name, then the "Page N" mark (`LabelStampLayout`): when both do not fit on the line (long translations,
            // larger text sizes, the finale's nine tally marks), the mark goes under the name instead of squeezing it. Beside
            // the fixed-width mark the name wrapped ("First weeks", finale, pseudo-language) or would have at a larger size
            // ("The picture"), and the audit flagged both (Mac close-outs of 22 and 23 October 2026; see the layout).
            if let label {
                LabelStampLayout(alignment: .center, gap: 9) {
                    label
                        .notebookText(.headerLabel)
                        .fixedSize(horizontal: false, vertical: true)
                    OnboardingPageMark(pageNumber: pageNumber)
                }
                .padding(.leading, 20)
            } else {
                Spacer(minLength: 0)
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 20)
        .frame(minHeight: 48)
    }

    @ViewBuilder
    private var backButton: some View {
        if canGoBack {
            Button(action: back) {
                MarkImage(.back)
                    .frame(width: iconSize, height: iconSize)
            }
            .buttonStyle(.notebookIcon)
            .accessibilityLabel(Text("onboarding.back"))
            .accessibilityIdentifier(AccessibilityID.Onboarding.backButton)
        } else {
            Color.clear
                .frame(width: NotebookMetrics.minimumHitTarget, height: NotebookMetrics.minimumHitTarget)
                .accessibilityHidden(true)
        }
    }
}

/// 页码与刻痕：「Page N」+ N 道成组的刻痕（四竖一斜一组，全是钢笔蓝——只画走过的）。刻痕贴在右边，中间的空随宽度伸缩。
private struct OnboardingPageMark: View {
    let pageNumber: Int

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text("onboarding.page \(pageNumber)")
                .notebookText(.stamp)
                .fixedSize()
            Spacer(minLength: 8)
            TallyGates(total: pageNumber, counted: pageNumber)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("onboarding.page \(pageNumber)"))
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier(AccessibilityID.Onboarding.progressDots)
    }
}

/// 一页的标题与导语（样稿 `.otitle`、`.lead`）：标题 Alegreya Sans 中等 28、墨色，读屏的标题，每翻一页读屏焦点落在这里；导语 16.5、次要墨。
/// 从正文列起，右留 24；都可折行。
struct OnboardingTitle: View {
    let title: Text
    let lead: Text?
    let focus: AccessibilityFocusState<Bool>.Binding

    init(title: Text, lead: Text? = nil, focus: AccessibilityFocusState<Bool>.Binding) {
        self.title = title
        self.lead = lead
        self.focus = focus
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            title
                .notebookFont(NotebookFont.onboardingTitle)
                .foregroundStyle(NotebookColor.ink.color)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused(focus)
            if let lead {
                lead
                    .notebookText(.lead)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 8)
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, 24)
    }
}

extension NotebookMetrics {
    /// The space between an onboarding page's title block and its first card (the cards themselves are 12 pt apart).
    static let onboardingCardLead: CGFloat = 22
}

/// 页脚的动作行（样稿 `.acts`：主按钮在前、次按钮在后，高至少 50）：一行放不下（大字号、长的德文式说法）就竖排，不截断。
struct OnboardingActionRow<Buttons: View>: View {
    let buttons: Buttons

    init(@ViewBuilder buttons: () -> Buttons) {
        self.buttons = buttons()
    }

    var body: some View {
        // Side by side or stacked, one set of buttons (`RowOrColumnLayout`) instead of `ViewThatFits` copies: on the Apple
        // Health page the pseudo-language pushed "Allow access" and "Not now" to the stacked copy, and the audit reported a
        // clipped text there that it could not name (Mac close-outs of 23 and 24 October 2026), as it had on the lock card.
        RowOrColumnLayout(rowSpacing: 4, columnSpacing: 4) {
            buttons
        }
        .frame(minHeight: NotebookMetrics.buttonHeight, alignment: .leading)
    }
}

#if DEBUG
/// 预览：引导的一页（页眉第 4 页、标题与导语、一张两行的卡片、页脚的主按钮与次按钮）；浅色与深色各一份。
private struct OnboardingPagePreview: View {
    @AccessibilityFocusState private var focused: Bool

    var body: some View {
        OnboardingPage(
            context: OnboardingPageContext(pageNumber: 4, canGoBack: true, isBusy: false, titleFocus: $focused, back: {}),
            label: Text(verbatim: "Night data"),
            identifier: "preview.page"
        ) {
            OnboardingTitle(
                title: Text(verbatim: "Where your night data comes from"),
                lead: Text(verbatim: "Longroad draws your picture each morning from last night’s sleep and overnight readings."),
                focus: $focused
            )
            NotebookCard(seed: 2, top: 4, bottom: 4, endsWithRuledRow: true) {
                RuledRow(mark: .watch, title: Text(verbatim: "The same, from a watch you wear to sleep."), showsChevron: false)
                RuledRow(mark: .moon, title: Text(verbatim: "Turn on the Sleep Focus at bedtime."), showsChevron: false)
            }
            .padding(.top, NotebookMetrics.onboardingCardLead)
        } foot: {
            Text(verbatim: "You can switch sources later in Settings.")
                .notebookText(.fine)
            OnboardingActionRow {
                Button {} label: { Text(verbatim: "Continue") }
                    .buttonStyle(.notebookPrimary)
                Button {} label: { Text(verbatim: "Not now") }
                    .buttonStyle(.notebookSecondary)
            }
        }
    }
}

#Preview("Onboarding page, light") {
    OnboardingPagePreview()
}

#Preview("Onboarding page, dark") {
    OnboardingPagePreview()
        .preferredColorScheme(.dark)
}
#endif
