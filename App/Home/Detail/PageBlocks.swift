import AppPresentation
import SwiftUI

// What a page behind a tap on Home's picture is made of (docs/plans/2026-12-25-coast-and-pages.md, section 4; D-UI-28 and D-UI-29, 25
// December 2026). The answer comes first and in plain words: how am I, compared with what, and what do I do today. Under it at most one
// card that is a picture and one sentence that says what the reading is. Every number, unit, range and chart is behind one closed row at
// the foot, "See the numbers", and nowhere before it.
//
// Only layout and hierarchy here: what a page says is decided in `Sources/AppPresentation/Pages/` and read from the catalogue; the cards
// are `DetailPiece`s, the type is `NotebookTextStyle`'s.

/// The head of a page, on the sheet: the answer (`PageAnswer`) as its headline, the line beside it where there is something to set the
/// answer against, and the blue box with what to do today.
struct PageHead: View {
    let answer: PageAnswer

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeadline(answer: answer.headline)
                .padding(.vertical, 4)
            if let line = answer.line {
                BalancedLayout(isOn: !dynamicTypeSize.isAccessibilitySize) {
                    Text(verbatim: line.words(locale))
                        .notebookText(.lead)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(Text(verbatim: line.spoken(locale)))
                }
                // The longest of the lines is a point wider than the column at the default size and reads best on one line.
                .padding(.trailing, -Self.lineReach)
            }
            if let advice = answer.advice {
                AdviceBox(advice: advice)
                    .padding(.top, answer.line == nil ? 8 : 12)
                    .padding(.bottom, NotebookMetrics.pieceSpacing)
            }
        }
    }

    /// How far the line may run past the text column, into the sheet's own 22 pt.
    private static let lineReach: CGFloat = 3
}

/// The answer as a headline, and the page's heading for VoiceOver; Details begins with the day's sentence in the same type. A sentence of two
/// clauses keeps each on a line of its own, unless both fit on one ("You slept less. / You may feel old today"); a clause that needs two lines
/// wraps into even ones.
struct PageHeadline: View {
    /// The sentence in the app's language.
    private let words: (Locale) -> String
    private let identifier: String

    init(answer: CatalogLine) {
        words = { locale in answer.words(locale) }
        identifier = AccessibilityID.Detail.headline
    }

    init(sentence: String, identifier: String) {
        words = { _ in sentence }
        self.identifier = identifier
    }

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The space between two words at the headline's size.
    @ScaledMetric(relativeTo: .title) private var wordSpace: CGFloat = 6.5

    var body: some View {
        let sentence: String = words(locale)
        let clauses: [String] = HeadlineBreak.clauses(sentence)
        RowOrColumnLayout(
            rowSpacing: NotebookFont.isChinese(locale) ? 0 : wordSpace, columnSpacing: 0, rowAlignment: .firstTextBaseline
        ) {
            ForEach(clauses.indices, id: \.self) { index in
                BalancedLayout(isOn: !dynamicTypeSize.isAccessibilitySize) {
                    Text(verbatim: clauses[index])
                        .notebookText(.pageTitle)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: sentence))
        .accessibilityAddTraits([.isHeader, .isStaticText])
        .accessibilityIdentifier(identifier)
    }
}

/// What to do today: the blue box, as wide as the cards under it. There wherever there is a reading, and it never says anything else than
/// Home does (`DayCall`).
struct AdviceBox: View {
    let advice: CatalogLine

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.notebookMargins) private var margins

    var body: some View {
        BalancedLayout(isOn: !dynamicTypeSize.isAccessibilitySize) {
            Text(verbatim: advice.words(locale))
                .notebookText(.pageAdvice)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(margins.pieceTextInsets)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 13)
        .background {
            RoundedRectangle(cornerRadius: NotebookPieceStyle.standard.cornerRadius, style: .continuous)
                .fill(NotebookColor.penChosen.color)
                .padding(.leading, -margins.pieceOutset.leading)
                .padding(.trailing, -margins.pieceOutset.trailing)
        }
        .accessibilityIdentifier(AccessibilityID.Detail.advice)
    }
}

/// The one sentence under the cards that says what the reading is and what moves it.
struct PageSentence: View {
    let text: Text

    init(_ text: Text) {
        self.text = text
    }

    var body: some View {
        text
            .notebookText(.body, color: .ink2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 14)
    }
}

/// A page's one card before the fold: a name (nil where the picture needs none) and, at the end of its line, what a mark in the picture
/// stands for.
struct PageCard<Key: View, Content: View>: View {
    let title: Text?
    let key: Key
    let content: Content

    init(_ title: Text?, @ViewBuilder key: () -> Key, @ViewBuilder content: () -> Content) {
        self.title = title
        self.key = key()
        self.content = content()
    }

    var body: some View {
        DetailPiece(seed: DetailPieces.headline) {
            if let title {
                LabelStampLayout(alignment: .firstTextBaseline, gap: 14, lineGap: 4, placement: .lineEnd) {
                    title
                        .notebookText(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    key
                }
                .padding(.bottom, 10)
            }
            content
        }
    }
}

extension PageCard where Key == EmptyView {
    init(_ title: Text? = nil, @ViewBuilder content: () -> Content) {
        self.init(title, key: { EmptyView() }, content: content)
    }
}

// MARK: - See the numbers

/// "See the numbers": the row every page ends with, closed whenever the page opens. In it, in this order: how the reading is worked out,
/// in plain words, then every number, range, chart, source and track record the page has.
struct NumbersFold<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        DetailPiece(seed: DetailPieces.method) {
            DetailDisclosure(Text("detail.section.numbers"), identifier: AccessibilityID.Detail.numbers) {
                content
            }
        }
    }
}

/// How the reading is worked out: the first words in the fold, a paragraph or two.
struct FoldMethod: View {
    let paragraphs: [Text]

    init(_ paragraphs: Text...) {
        self.paragraphs = paragraphs
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(paragraphs.indices, id: \.self) { index in
                FoldText(paragraphs[index])
            }
        }
        .padding(.bottom, 10)
    }
}

/// Running text in the fold, quieter than what stands before it.
struct FoldText: View {
    let text: Text

    init(_ text: Text) {
        self.text = text
    }

    var body: some View {
        text
            .notebookText(.body, color: .ink2)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// One part of the fold with a name of its own ("Night by night", "Data source"), and at its line's end a short note.
struct FoldPart<Content: View>: View {
    let title: Text
    let note: Text?
    let content: Content

    init(_ title: Text, note: Text? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.note = note
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LabelStampLayout(alignment: .firstTextBaseline, gap: 16, placement: .lineEnd) {
                title
                    .notebookText(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let note {
                    note
                        .notebookText(.stamp)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            content
        }
        .padding(.top, 20)
    }
}

/// Where the reading comes from, the last part of every fold.
struct FoldSources: View {
    let rows: [DataSourceRows.Row]
    let showsDataByWhoop: Bool

    var body: some View {
        FoldPart(Text("detail.section.source")) {
            DataSourceList(rows: rows, showsDataByWhoop: showsDataByWhoop)
        }
    }
}
