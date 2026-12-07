import AppCore
import AppPresentation
import SwiftUI

// One anatomy for every metric page (product v3, "A metric's page"; the mock's `pageHTML`): the plain name with one line of what
// it is; the hero card (the state in words first, one sub line, the number, the one drawing of the
// number against the person's own usual); "What it means today"; the record; facts as ruled rows; and the method and the data
// source folded. Only layout and hierarchy here: the words, numbers and identifiers come from each page, the cards are
// `DetailPiece`s, the type is `NotebookTextStyle`'s.

extension DetailPieces {
    /// "What it means today".
    static let means: Int = 9
}

/// The page's plain name, a heading for VoiceOver, with one gloss line under it: what the page is ("How far through today's
/// movement you are."). It sits on the sheet, above the cards. Where the reading is in the picture ("In the picture: the
/// slope.") is no longer said here since 28 November 2026 (Roger, the UI text audit's L6): the scene Home's notes named it then
/// (they left the scene Home on 1 December 2026, D-UI-23).
struct DetailPageHeader: View {
    let title: Text
    let gloss: Text

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DetailPageTitle(title)
            gloss
                .notebookText(.lead)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 18)
        }
    }
}

/// The hero card: the state in words first (34 Medium), one sub line, then whatever the page puts under them (its number, its
/// drawing). The card keeps `DetailPieces.headline`'s edge, as the first card of every page did.
struct DetailHeroCard<Content: View>: View {
    let state: Text
    let sub: Text?
    let content: Content

    init(state: Text, sub: Text? = nil, @ViewBuilder content: () -> Content) {
        self.state = state
        self.sub = sub
        self.content = content()
    }

    var body: some View {
        DetailPiece(seed: DetailPieces.headline) {
            state
                .notebookText(.pageState)
                .fixedSize(horizontal: false, vertical: true)
            if let sub {
                sub
                    .notebookText(.lead)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(.top, 20)
        }
    }
}

/// The hero card's one drawing: a little space above it, so it sits clear of the number.
struct HeroDrawing<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(.top, 6)
    }
}

/// "What it means today": the sentence for the state in regular weight, the action under it in medium. The action is Home's
/// verdict line where the scene has one.
struct DetailMeansCard: View {
    let sentence: Text?
    let action: Text?

    var body: some View {
        DetailPiece(seed: DetailPieces.means) {
            Text("detail.section.means")
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 8)
            if let sentence {
                sentence
                    .notebookText(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let action {
                action
                    .notebookText(.entrySentence)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, sentence == nil ? 0 : 4)
            }
        }
    }
}

/// One row of facts: a name at the left, its value at the right.
struct DetailRowItem {
    let label: Text
    /// The value in words, or a number when `isNumeric`.
    var value: Text?
    /// The value is a measured number, set in the value face.
    var isNumeric: Bool
    var unit: Text?
    /// A value of several numbers with their own units ("7 h 20 m"); `spoken` is what VoiceOver reads in their place.
    var segments: [ReadoutValue.Segment]?
    var spoken: Text?
    /// A small line under the value.
    var note: Text?

    init(
        label: Text, value: Text? = nil, isNumeric: Bool = false, unit: Text? = nil,
        segments: [ReadoutValue.Segment]? = nil, spoken: Text? = nil, note: Text? = nil
    ) {
        self.label = label
        self.value = value
        self.isNumeric = isNumeric
        self.unit = unit
        self.segments = segments
        self.spoken = spoken
        self.note = note
    }

    /// A fact of the earlier pages as a row.
    init(_ fact: DetailFact) {
        self.init(
            label: fact.label, value: fact.value, isNumeric: true, unit: fact.unit, segments: fact.segments, spoken: fact.value,
            note: fact.note
        )
    }
}

/// Facts as rows (label left, value right, a printed rule between them), in place of the side-by-side boxes. When a row's value
/// does not fit beside its name it goes under it (`LabelStampLayout`), so nothing is squeezed at the large text sizes.
struct DetailRows: View {
    let rows: [DetailRowItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(rows.indices, id: \.self) { index in
                DetailRowView(item: rows[index], isFirst: index == 0)
            }
        }
    }
}

private struct DetailRowView: View {
    let item: DetailRowItem
    let isFirst: Bool

    var body: some View {
        // Side by side while the label and the value fit on one line (the value at the line's end); else the value goes under
        // the label and both take the whole line, so nothing is squeezed, clipped or cut at the largest text sizes
        // (`RowOrColumnLayout`: one set of views, the audits' "Text clipped" findings on the earlier `ViewThatFits` pages).
        RowOrColumnLayout(rowSpacing: 16, columnSpacing: 3, rowAlignment: .firstTextBaseline, distribution: .spread) {
            item.label
                .notebookText(.body)
                .fixedSize(horizontal: false, vertical: true)
            valueBlock
        }
        .padding(.vertical, 11)
        .overlay(alignment: .top) {
            if !isFirst {
                DetailRuleLine()
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var valueBlock: some View {
        VStack(alignment: .trailing, spacing: 1) {
            valueLine
            if let note = item.note {
                note
                    .notebookText(.fine)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var valueLine: some View {
        if let segments = item.segments, !segments.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                ForEach(segments.indices, id: \.self) { index in
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        segments[index].number
                            .notebookText(.settingValue)
                        if let unit = segments[index].unit {
                            unit
                                .notebookText(.unit)
                        }
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.spoken ?? Text(verbatim: ""))
        } else if let value = item.value {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                value
                    .notebookText(item.isNumeric ? .settingValue : .body, color: item.isNumeric ? NotebookColor.ink : NotebookColor.ink2)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                if let unit = item.unit {
                    unit
                        .notebookText(.unit)
                }
            }
        } else {
            Text(verbatim: "\u{2014}")
                .notebookText(.settingValue, color: NotebookColor.ink3)
                .accessibilityHidden(true)
        }
    }
}

/// A folded part of a page ("How it's figured", the data source): its title in pen blue with a chevron that turns, closed until
/// it is opened. What is inside is the page's existing text, unchanged. The row is a button at least 44 pt high; VoiceOver hears
/// whether it is expanded. The unfold follows the notebook's motion mode (`NotebookMotionMode.movement`): none in the still
/// mode, a plain fade with Reduce Motion.
struct DetailDisclosure<Content: View>: View {
    let title: Text
    let content: Content

    @State private var isOpen: Bool = false
    @Environment(\.notebookMotion) private var motion

    init(_ title: Text, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: toggle) {
                LabelStampLayout(alignment: .center, gap: 12, placement: .lineEnd) {
                    title
                        .notebookText(.link)
                        .fixedSize(horizontal: false, vertical: true)
                    LinkChevron()
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                }
                .frame(maxWidth: .infinity, minHeight: NotebookMetrics.minimumHitTarget, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityValue(Text(stateKey))
            if isOpen {
                VStack(alignment: .leading, spacing: 0) {
                    content
                }
                .padding(.top, 2)
                .padding(.bottom, 14)
                .transition(.opacity)
            }
        }
    }

    /// What VoiceOver hears after the title.
    private var stateKey: LocalizedStringKey {
        isOpen ? "detail.disclosure.open" : "detail.disclosure.closed"
    }

    private func toggle() {
        withAnimation(motion.movement(NotebookMotion.Paper.fold.animation)) {
            isOpen.toggle()
        }
    }
}

/// The card at the foot of a page: "How it's figured" and "Data source", each folded, with a printed rule between them. The
/// method's own text goes in `how`.
struct DetailFoldedCard<How: View>: View {
    let how: How
    let sources: [DataSourceRows.Row]
    let showsDataByWhoop: Bool

    init(sources: [DataSourceRows.Row], showsDataByWhoop: Bool, @ViewBuilder how: () -> How) {
        self.how = how()
        self.sources = sources
        self.showsDataByWhoop = showsDataByWhoop
    }

    var body: some View {
        DetailPiece(seed: DetailPieces.method) {
            DetailDisclosure(Text("detail.section.how")) {
                how
            }
            DetailRuleLine()
            DetailDisclosure(Text("detail.section.source")) {
                DataSourceList(rows: sources, showsDataByWhoop: showsDataByWhoop)
            }
        }
    }
}

/// The foot card of a page that has no method of its own to fold (a page still waiting): the data source, folded.
struct DetailSourceCard: View {
    let sources: [DataSourceRows.Row]
    let showsDataByWhoop: Bool

    var body: some View {
        DetailPiece(seed: DetailPieces.method) {
            DetailDisclosure(Text("detail.section.source")) {
                DataSourceList(rows: sources, showsDataByWhoop: showsDataByWhoop)
            }
        }
    }
}
