import SwiftUI

/// The day at the upper left of the scene Home and of the Details it opens (D-UI-30, 26 December 2026): the date written out in small caps,
/// current past midnight; short at the accessibility text sizes ("Sun, Jan 17"), where the whole of it took three lines.
struct SceneDateLabel: View {
    let ink: Color
    /// What the date stands at the head of, said before it by VoiceOver ("Details"); nil: nothing but the day.
    var heads: Text? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let whole: Date.FormatStyle = .dateTime.weekday(.wide).month(.wide).day()
    private static let short: Date.FormatStyle = .dateTime.weekday(.abbreviated).month(.abbreviated).day()

    var body: some View {
        TimelineView(.everyMinute) { context in
            let date: Date = AppClock.shown(context.date)
            let day: Text = Text(date, format: Self.whole)
            Text(date, format: dynamicTypeSize.isAccessibilitySize ? Self.short : Self.whole)
                .notebookText(.headerLabel, ink: ink)
                .textCase(.lowercase)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(heads.map { name in Text("home.notebook.join \(name) \(day)") } ?? day)
        }
    }
}

/// "Sample day" where the date stands, or beside a page's name: in a thin outline, so that it reads neither as a date nor as a part of the
/// name.
struct SampleStamp: View {
    let words: Text
    let style: NotebookTextStyle
    let ink: Color

    var body: some View {
        words
            .notebookText(style, ink: ink)
            .textCase(.lowercase)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .overlay {
                RoundedRectangle(cornerRadius: 4).strokeBorder(ink, lineWidth: NotebookMetrics.hairline)
            }
    }
}
