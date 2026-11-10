import SwiftUI

/// 横线行（D-UI-9「设置 = 页边图标加横线行，不用系统灰色分组列表」；样稿 `.ln`、`.ln-top`、`.k`、`.ld`、`.v`、`.num`、`.chev`、`.ln-sub`）：
/// 页边栏里的图标（可选）、正文列里的名字（可带一个时刻样的小注）、点线引导、值、右箭头，下面一条印刷横线；可选一行说明。
/// 整行至少 46 pt 高（≥ 44 的点击区）；给了 `action` 整行就是一个按钮，按下整行垫 `pen-wash-strong`。
///
/// - 值由调用方给（`.notebookText(.settingValue)` 的数、`.notebookText(.secondary)` 的词，或一个勾）；名字与说明都可折行。
/// - 无障碍字号下名字与值上下排（点线去掉），不挤、不截断。
/// - A row with a value stacks the same way at regular sizes when a long value would leave the name and its note too narrow
///   a column (the region's "Match this iPhone (…)", long translations); see `RuledRowLayout.topLine`.
/// - 页边图标在索引页里通常一节一个（挂在那一节的第一行），其余行不给 `mark`、页边栏留空，正文照样从 72 起。On a card
///   (`NotebookCard`) the icon sits in the card's left column (`SurfaceMarginRow`), the pressed wash stays inside the card
///   (`NotebookRowButtonStyle`) and the card hides the rule under its last row.
/// - 标识与读屏标签由调用方挂在行上（`.accessibilityIdentifier(…)`）；按钮的读屏缺省把名字、值连起来读。
struct RuledRow<Value: View>: View {
    let mark: NotebookMark?
    let title: Text
    let note: Text?
    let subtitle: Text?
    let showsLeader: Bool
    let showsChevron: Bool
    let action: (() -> Void)?
    let value: Value

    init(
        mark: NotebookMark? = nil,
        title: Text,
        note: Text? = nil,
        subtitle: Text? = nil,
        showsLeader: Bool = true,
        showsChevron: Bool = false,
        action: (() -> Void)? = nil,
        @ViewBuilder value: () -> Value
    ) {
        self.mark = mark
        self.title = title
        self.note = note
        self.subtitle = subtitle
        self.showsLeader = showsLeader
        self.showsChevron = showsChevron
        self.action = action
        self.value = value()
    }

    var body: some View {
        if let action {
            Button(action: action) {
                RuledRowLayout(mark: mark, title: title, note: note, subtitle: subtitle, showsLeader: showsLeader,
                               showsChevron: showsChevron, value: value)
            }
            .buttonStyle(NotebookRowButtonStyle())
        } else {
            RuledRowLayout(mark: mark, title: title, note: note, subtitle: subtitle, showsLeader: showsLeader,
                           showsChevron: showsChevron, value: value)
                .accessibilityElement(children: .combine)
        }
    }
}

extension RuledRow where Value == EmptyView {
    /// 只有名字（和箭头）的一行：推到下一页的那种。
    init(mark: NotebookMark? = nil, title: Text, note: Text? = nil, subtitle: Text? = nil, showsChevron: Bool = true,
         action: (() -> Void)? = nil) {
        self.init(mark: mark, title: title, note: note, subtitle: subtitle, showsLeader: false, showsChevron: showsChevron,
                  action: action) {
            EmptyView()
        }
    }
}

/// 横线行的版面。
private struct RuledRowLayout<Value: View>: View {
    let mark: NotebookMark?
    let title: Text
    let note: Text?
    let subtitle: Text?
    let showsLeader: Bool
    let showsChevron: Bool
    let value: Value

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon
    @ScaledMetric(relativeTo: .footnote) private var chevronSize: CGFloat = NotebookMetrics.chevron
    /// The narrowest name column (name and note) a row keeps beside its value before it stacks them (see `topLine`). Only a
    /// long value beside a long name stacks: in English and Chinese at the default size, of the current rows only the English
    /// region row (estimated from the 22 October screenshots; the Mac round confirms).
    @ScaledMetric(relativeTo: .body) private var minimumNameColumn: CGFloat = 140

    var body: some View {
        SurfaceMarginRow(alignment: .top) {
            marginIcon
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                topLine
                    .frame(minHeight: 46)
                if let subtitle {
                    subtitle
                        .notebookText(.fine)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.trailing, 24)
                        .padding(.bottom, 11)
                        .padding(.top, -4)
                }
            }
            .padding(.trailing, NotebookMetrics.trailingGutter)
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

    @ViewBuilder
    private var marginIcon: some View {
        if let mark {
            MarkImage(mark)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(NotebookColor.ink.color)
                .padding(.top, 11)
        }
    }

    /// Side by side at regular sizes, stacked at accessibility sizes. A row with a value also stacks when the value leaves the
    /// name and its note less room than they take wrapped to `minimumNameColumn` (or on one line, if that is narrower). The
    /// value has the higher layout priority, so a long one (the region's "Match this iPhone (United States)") took the whole
    /// line and squeezed "Region" and "Life tables & holidays" into columns one or two characters wide (Mac close-out of
    /// 22 October 2026, English default size). `ViewThatFits` compares the side-by-side line's ideal width with the line, and
    /// for that measurement alone the name is counted at no more than `minimumNameColumn`: a long name beside a short value
    /// (the methods contents and their section numbers) still fits and wraps beside the value as before. Rows without a value
    /// keep the side-by-side line: there the name has the line to itself.
    @ViewBuilder
    private var topLine: some View {
        if dynamicTypeSize.isAccessibilitySize {
            stackedTopLine
        } else if Self.hasValue {
            ViewThatFits(in: .horizontal) {
                inlineTopLine(nameIdealWidth: minimumNameColumn)
                stackedTopLine
            }
        } else {
            inlineTopLine(nameIdealWidth: nil)
        }
    }

    /// The name's layout priority on the inline line: below the value's 1, above the leader's 0 (see `inlineTopLine`).
    private static var nameLayoutPriority: Double { 0.5 }

    /// Whether the row shows a value (the name-only initializer passes `EmptyView`).
    private static var hasValue: Bool {
        Value.self != EmptyView.self
    }

    /// Name (and note), dotted leader or a gap, value, chevron on one line. `nameIdealWidth` is what the name is offered when
    /// the line is measured at its ideal size (`ViewThatFits`); under a real width the frame passes the offer through unchanged
    /// and takes the name's own size, so the line lays out exactly as without it.
    ///
    /// The name ranks between the value and the leader (`nameLayoutPriority`): the leader, which stretches without limit, only
    /// gets what the name leaves. At the same rank it took an equal share of a short line, and on the profile rows in the
    /// pseudo-language "Sex" and "From Health" were squeezed into columns 26 and 43 pt wide beside "Not read yet" (Mac
    /// close-out of 23 October 2026, `audit_testOnboardingProfile_pseudo_tree.txt`). When everything fits nothing changes:
    /// the name takes its own width and the leader the rest.
    private func inlineTopLine(nameIdealWidth: CGFloat?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            titleText
                .frame(idealWidth: nameIdealWidth, alignment: .leading)
                .layoutPriority(Self.nameLayoutPriority)
            leader
            value
                .layoutPriority(1)
            chevron
                .alignmentGuide(.firstTextBaseline) { dimensions in dimensions[VerticalAlignment.center] + 4 }
        }
        .padding(.vertical, 12)
    }

    /// Name (and note) on the first line, value and chevron on the next; no leader.
    private var stackedTopLine: some View {
        VStack(alignment: .leading, spacing: 4) {
            titleText
            HStack(spacing: 6) {
                value
                Spacer(minLength: 0)
                chevron
            }
        }
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var leader: some View {
        if showsLeader {
            DottedLeader()
                .stroke(NotebookColor.ink3.color.opacity(0.5),
                        style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0, 3.5]))
                .frame(minWidth: 10, maxWidth: .infinity)
                .frame(height: 1.5)
                .alignmentGuide(.firstTextBaseline) { dimensions in dimensions[.bottom] }
                .accessibilityHidden(true)
        } else {
            Spacer(minLength: 10)
        }
    }

    /// 名字（16.5，样稿 `.k`）+ 时刻样的小注（Reddit Mono 11 ink-3，样稿 `.k .stamp`：「From Health」「Default 40」）。
    ///
    /// The note follows the name when both fit and goes under it when they do not (`LabelStampLayout`). In an `HStack` the
    /// two shared a narrow name column: on the profile rows in the pseudo-language "Birth year" and "From Health" both wrapped
    /// to two lines, and the audit reported a clipped text inside the row (Mac close-out of 24 October 2026,
    /// `audit_testOnboardingProfile_pseudo_tree.txt`). Same look whenever they fit.
    private var titleText: some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 8) {
            title
                .notebookFont(NotebookFont.lead)
                .foregroundStyle(NotebookColor.ink.color)
                .fixedSize(horizontal: false, vertical: true)
            if let note {
                note
                    .notebookText(.stamp)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// The chevron closes the row: hung out by its trailing bearing, its ink ends where the rule and the values of rows without
    /// a chevron end (`NotebookMetrics.chevronTrailingBearing`; centred in its frame it stopped about 6 pt short of them,
    /// `settings-profile_*` of the 9 November 2026 Mac round).
    @ViewBuilder
    private var chevron: some View {
        if showsChevron {
            MarkImage(.chevron)
                .frame(width: chevronSize, height: chevronSize)
                .foregroundStyle(NotebookColor.ink3.color)
                .padding(.trailing, -chevronSize * NotebookMetrics.chevronTrailingBearing)
                .accessibilityHidden(true)
        }
    }
}

/// 点线引导的那条线（框正中，从左到右）。
struct DottedLeader: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

#if DEBUG
/// 预览：设置页的一节（页边图标挂在第一行）：带值与箭头、带说明、只有名字；浅色与深色各一份。
private struct RuledRowPreview: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: "Scene & Focus")
                    .notebookText(.sectionCaption)
                    .padding(.leading, NotebookMetrics.textLeading)
                    .padding(.bottom, 6)
                NotebookRule()
                RuledRow(mark: .focus, title: Text(verbatim: "Walk rhythm"), showsChevron: true, action: {}) {
                    Text(verbatim: "40 + 5 min")
                        .notebookText(.settingValue)
                }
                RuledRow(title: Text(verbatim: "Resting heart rate"), note: Text(verbatim: "default 60"),
                         subtitle: Text(verbatim: "The resting heart rate during sleep that your body age compares against."),
                         action: {}) {
                    Text(verbatim: "60 bpm")
                        .notebookText(.settingValue)
                }
                RuledRow(title: Text(verbatim: "Methods & disclaimer"), action: {})
            }
            .padding(.top, 24)
        }
        .notebookPage()
    }
}

#Preview("Ruled rows, light") {
    RuledRowPreview()
}

#Preview("Ruled rows, dark") {
    RuledRowPreview()
        .preferredColorScheme(.dark)
}
#endif
