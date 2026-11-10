import SwiftUI
import VitalsCore

// 引导各页用的几种行（样稿 first-launch 的 `.row.entry`、`.h3`、`.contrib`、`.how`、`.pencil`）。只有引导用；设置与付费墙共用的
// 横线行、页边注、状态行、做完了的记号在 `App/Notebook/`。字都由调用方给（`Text("键")`）。
// Since 28 October 2026 the pages lay these rows on cards (`NotebookCard`, D-UI-15 v3): an entry row is a card of its own, as
// Home's Notes entries are; a section head opens its card. Rows with a margin mark use `SurfaceMarginRow`, so the mark sits in
// the card's left column.

/// 条目行（样稿 `entry`）：页边栏里一个 24 pt 的记号，正文列里小型大写的标签（可跟一个 Reddit Mono 的小注），下面一句话。
/// `isDone`（样稿 `.row.ok`：「WHOOP · connected」）时记号与标签是钢笔蓝——app 替你标的。全大写的名字（WHOOP）给 `lowercasesLabel`：
/// 小型大写的字面按小写画才与别的标签一样高（样稿 `.lab.nm`），只改画法，目录里的字照旧。读屏当一句读。
/// Each entry sits on a card of its own (`NotebookCard(top: 4, bottom: 4)`, like Home's Notes entries), so it draws no rule under
/// it: the card's edge separates it from the next. Its mark sits in the card's left column (`SurfaceMarginRow`).
struct OnboardingEntryRow: View {
    let mark: NotebookMark
    let label: Text
    let stamp: Text?
    let sentence: Text?
    let isDone: Bool
    let lowercasesLabel: Bool

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    init(
        mark: NotebookMark,
        label: Text,
        stamp: Text? = nil,
        sentence: Text? = nil,
        isDone: Bool = false,
        lowercasesLabel: Bool = false
    ) {
        self.mark = mark
        self.label = label
        self.stamp = stamp
        self.sentence = sentence
        self.isDone = isDone
        self.lowercasesLabel = lowercasesLabel
    }

    var body: some View {
        SurfaceMarginRow(alignment: .top) {
            MarkImage(mark)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(isDone ? NotebookColor.pen.color : NotebookColor.ink.color)
                .padding(.top, 9)
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                eyebrow
                if let sentence {
                    sentence
                        .notebookText(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 12)
            .padding(.trailing, 24)
        }
        .accessibilityElement(children: .combine)
    }

    /// The label and its stamp. `LabelStampLayout` instead of an `HStack`: same look whenever both fit, the stamp under the
    /// label when they do not, so the label is never squeezed (see the layout for the audit lab's result).
    private var eyebrow: some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 9) {
            label
                .notebookText(.sectionCaption, color: isDone ? .pen : nil)
                .textCase(lowercasesLabel ? .lowercase : nil)
                .fixedSize(horizontal: false, vertical: true)
            if let stamp {
                stamp
                    .notebookText(.stamp)
            }
        }
    }
}

/// 正文里的小节名（样稿 `.h3`：小型大写 12.5、次要墨）：从正文列起，读屏的标题。It opens its card (`NotebookCard`, which gives the
/// space above it), with 6 pt under it before the rule, as the Apple Health page's "What Longroad reads" (`HealthReasonsList`).
struct OnboardingSectionHead: View {
    let title: Text

    var body: some View {
        title
            .notebookText(.sectionCaption)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .padding(.bottom, 6)
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, 24)
    }
}

/// A line of fine print on the pad under a page's cards (the tour's note on the walk rhythm, the WHOOP sign-in note): from the
/// text column, 14 pt under the card above it.
struct OnboardingFinePrint: View {
    let text: Text

    var body: some View {
        text
            .notebookText(.fine)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 14)
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, 24)
    }
}

/// 认不认的一行（样稿 `.contrib`，与首页身体年龄的「What moves it」同一种）：左边名字（15.5，可带一行 12.5 的小字），右边小型大写的结论——
/// 认的是钢笔蓝（「Counted」），不认的是最淡的墨（「Not counted」）。至少 44 高，下面一条印刷横线；第一行上面那条由调用方放。读屏当一句读。
/// On a card the last row's rule is hidden (`NotebookCard(endsWithRuledRow: true)`).
/// 辅助功能字号下与 `RuledRow` 一样上下叠：名字在上、结论在下（结论可折行，不占满一行把名字挤扁）。
struct OnboardingCountedRow: View {
    let name: Text
    let note: Text?
    let verdict: Text
    let isCounted: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        line
            .padding(.vertical, 6)
            .frame(minHeight: NotebookMetrics.minimumHitTarget)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(NotebookColor.rule.color)
                    .frame(height: NotebookMetrics.hairline)
                    .accessibilityHidden(true)
            }
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, 22)
            .accessibilityElement(children: .combine)
    }

    /// 名字（与小字）· 结论；辅助功能字号上下叠。
    @ViewBuilder
    private var line: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                nameAndNote
                verdictText
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .center, spacing: 8) {
                nameAndNote
                    .frame(maxWidth: .infinity, alignment: .leading)
                verdictText
                    .fixedSize()
            }
        }
    }

    private var nameAndNote: some View {
        VStack(alignment: .leading, spacing: 1) {
            name
                .notebookText(.body)
                .fixedSize(horizontal: false, vertical: true)
            if let note {
                note
                    .notebookFont(NotebookFont.caption)
                    .foregroundStyle(NotebookColor.ink2.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var verdictText: some View {
        verdict
            .notebookText(.sectionCaption, color: isCounted ? .pen : .ink3)
    }
}

/// 编号的几步（样稿 `.how`）：钢笔蓝的 Reddit Mono 序号（13），后面一句（16.5，墨色）；行间 8。序号由位置给（不写进字串）。
/// 读屏每一步当一句读（「1, In Health, tap your picture, then Apps.」）。
struct OnboardingNumberedSteps: View {
    let steps: [Text]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(steps.indices, id: \.self) { index in
                NumberedStep(number: index + 1, text: steps[index])
            }
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, 24)
    }
}

/// 编号的一步。
private struct NumberedStep: View {
    let number: Int
    let text: Text

    @ScaledMetric(relativeTo: .footnote) private var numberWidth: CGFloat = 20

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(number, format: .number)
                .notebookFont(NotebookFont.listNumber)
                .foregroundStyle(NotebookColor.pen.color)
                .frame(width: numberWidth, alignment: .leading)
            text
                .notebookText(.lead, color: .ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// 铅笔旁注（D-UI-9：Reenie Beanie 手写，每屏至多两处，从不承载必须读懂的信息）：钢笔蓝、逆时针转 4°。只是装饰，读屏不读。
/// Reenie Beanie 没有中文字形：简体中文界面改用系统字（D-UI-10 第 17 条的引导一步：zh-Hans 的铅笔注用系统字面）。
///
/// In Chinese the note is printed as the detail pages' notes are (`HandNote`): upright, 14-pt Medium, pen blue (decided by the
/// lead, 10 November 2026, design QA finding 20). It was a 20-pt system face tilted like the English hand, an imitation of
/// handwriting that D-UI-14 says Chinese does not need, and far larger on the painting than the English note beside it in the
/// other build (`onboarding-tour_zh-Hans_light_default`, `onboarding-finale_zh-Hans_light_default`, 9 November Mac round).
struct OnboardingPencilNote: View {
    let text: Text

    var body: some View {
        if AppLanguage.current == .zhHans {
            text
                .notebookText(.link)
                .fixedSize()
                .accessibilityHidden(true)
        } else {
            text
                .notebookFont(NotebookFont.pencilNote)
                .foregroundStyle(NotebookColor.pen.color)
                .fixedSize()
                .rotationEffect(.degrees(-4))
                .accessibilityHidden(true)
        }
    }
}

#if DEBUG
/// 预览：条目行（一行做完了）、小节名、认不认、编号的几步、铅笔旁注；浅色与深色各一份。
private struct OnboardingRowsPreview: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
                NotebookCard(seed: 2, top: 4, bottom: 4) {
                    OnboardingEntryRow(mark: .check, label: Text(verbatim: "WHOOP"), stamp: Text(verbatim: "connected"),
                                       sentence: Text(verbatim: "Your nights will come from WHOOP."), isDone: true, lowercasesLabel: true)
                }
                NotebookCard(seed: 5, top: 4, bottom: 4) {
                    OnboardingEntryRow(mark: .watch, label: Text(verbatim: "Apple Watch"),
                                       sentence: Text(verbatim: "Still counts your day: steps, workouts and daytime heart rate."))
                }
                NotebookCard(seed: 11, top: 14, bottom: 4, endsWithRuledRow: true) {
                    OnboardingSectionHead(title: Text(verbatim: "Which steps Longroad counts"))
                    NotebookRule()
                    OnboardingCountedRow(name: Text(verbatim: "iPhone"), note: nil, verdict: Text(verbatim: "counted"), isCounted: true)
                    OnboardingCountedRow(name: Text(verbatim: "WHOOP"), note: Text(verbatim: "also writes workouts"),
                                         verdict: Text(verbatim: "not counted"), isCounted: false)
                }
                NotebookCard(seed: 3, top: 14, bottom: 16) {
                    OnboardingSectionHead(title: Text(verbatim: "To turn it off"))
                    OnboardingNumberedSteps(steps: [Text(verbatim: "In Health, tap your picture, then Apps."), Text(verbatim: "Choose WHOOP.")])
                }
                OnboardingPencilNote(text: Text(verbatim: "see you then"))
                    .padding(.leading, NotebookMetrics.textLeading)
                    .padding(.top, 8)
            }
            .padding(.top, 24)
        }
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Onboarding rows, light") {
    OnboardingRowsPreview()
}

#Preview("Onboarding rows, dark") {
    OnboardingRowsPreview()
        .preferredColorScheme(.dark)
}
#endif
