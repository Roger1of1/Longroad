import AppPresentation
import Insights
import SceneRendering
import SwiftUI
import VitalsCore

/// "How long you slept", the card of You today (`NightBars`): the last seven nights as bars with that day's person standing on each, the
/// usual night as a dashed line across them, and one line under them that says what the picture says: sleep more than usual and you're a
/// kid, sleep less and you're old. A day that is touched says itself there instead ("Thursday: 5h 40m asleep, less than usual"); a second
/// touch brings the rule back. No hours are printed in the bars.
struct NightBarsCard: View {
    let bars: NightBars
    /// The person's figure family: a day's head is that family's where no drawn figure is in the build.
    let family: String

    @State private var chosen: LocalDay?
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.notebookMotion) private var motion
    /// Two lines under the bars, so that the card keeps its height when a day's line takes the rule's place.
    @ScaledMetric(relativeTo: .footnote) private var lineRoom: CGFloat = 38

    var body: some View {
        PageCard(Text("detail.figureAge.nights")) {
            if bars.usual != nil {
                UsualNightKey()
            }
        } content: {
            NightBarsStrip(bars: bars, family: family, chosen: chosen, onChoose: choose)
            BalancedLayout(isOn: !dynamicTypeSize.isAccessibilitySize) {
                line(spoken: false)
                    .notebookText(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
                    .accessibilityLabel(line(spoken: true))
                    .accessibilityIdentifier(AccessibilityID.Detail.figureAgeLine)
            }
            .frame(minHeight: lineRoom, alignment: .topLeading)
            .padding(.top, 10)
        }
        .choiceFeedback(chosen)
    }

    /// The touched day's, else the rule.
    private func line(spoken: Bool) -> Text {
        guard let night = bars.nights.first(where: { $0.day.day == chosen }) else { return Text("detail.figureAge.is") }
        return ReadoutText.night(night, calendar: calendar, locale: locale, spoken: spoken)
    }

    private func choose(_ night: NightBars.Night) {
        withAnimation(motion.movement(NotebookMotion.Paper.fold.animation)) {
            chosen = chosen == night.day.day ? nil : night.day.day
        }
    }
}

/// "- - Normal for you", at the end of the card's name.
private struct UsualNightKey: View {
    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            UsualNightLine()
                .frame(width: 20)
            Text("detail.figureAge.usual")
                .notebookText(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The dashed line of the usual night: whole dashes over whatever width it is given, so that the pieces of it on neighbouring days join.
private struct UsualNightLine: View {
    static let width: CGFloat = 1.5

    var body: some View {
        UsualNightDashes()
            .fill(NotebookColor.ink2.color)
            .frame(height: Self.width)
            .accessibilityHidden(true)
    }
}

private struct UsualNightDashes: Shape {
    /// One dash and the gap after it, before they are fitted to the width.
    nonisolated private static let period: CGFloat = 7

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard rect.width > 0 else { return path }
        let count: CGFloat = max((rect.width / Self.period).rounded(), 1)
        let step: CGFloat = rect.width / count
        for index in 0..<Int(count) {
            path.addRect(CGRect(x: rect.minX + CGFloat(index) * step, y: rect.minY, width: step * 0.6, height: rect.height))
        }
        return path
    }
}

/// The seven days, oldest first, in equal columns that share the card's width (`DayStripLayout`); where the weekdays are wider than a
/// seventh of it (the accessibility sizes) in two rows, four over three. Each day is a button; VoiceOver reads what its bar and its person
/// say without a touch ("Thursday: 5h 40m asleep, less than usual. Looking old").
private struct NightBarsStrip: View {
    let bars: NightBars
    let family: String
    let chosen: LocalDay?
    let onChoose: (NightBars.Night) -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    /// The strip reaches this far into the card's margins, which makes each day a 44 pt target on a 402 pt phone.
    private static let reach: CGFloat = 5
    /// The room over the weekdays: a usual night and a person on it with air above; a longer night makes its own.
    private static let least: CGFloat = 116
    /// The narrowest a day is drawn in one row: a bar and the paper beside it.
    private static let narrowest: CGFloat = 28

    var body: some View {
        DayStripLayout(minimumColumn: Self.narrowest, rowSpacing: 14) {
            ForEach(bars.nights.indices, id: \.self) { index in
                cell(bars.nights[index])
                    .accessibilityIdentifier(AccessibilityID.Detail.figureAgeDay(index))
            }
        }
        .padding(.horizontal, -Self.reach)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("detail.figureAge.week"))
        .accessibilityIdentifier(AccessibilityID.Detail.figureAgeWeek)
    }

    /// As tall as the tallest night with its person on it.
    private var height: CGFloat {
        let tops: [CGFloat] = bars.nights.map { night in
            CGFloat(night.height ?? 0) + (night.day.level.map(NightPerson.height) ?? 0) + 4
        }
        return max(tops.max() ?? 0, Self.least)
    }

    private func cell(_ night: NightBars.Night) -> some View {
        let isChosen: Bool = night.day.day == chosen
        return Button {
            onChoose(night)
        } label: {
            VStack(spacing: 4) {
                drawing(night, isChosen: isChosen)
                    .frame(maxWidth: .infinity)
                    .frame(height: height, alignment: .bottom)
                weekday(night.day)
                    .notebookText(.fine, color: night.day.isToday ? .pen : .ink2)
                    .fixedSize()
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ReadoutText.night(night, calendar: calendar, locale: locale, spoken: true))
        .accessibilityValue(ReadoutText.dayLook(night.day) ?? Text(verbatim: ""))
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
    }

    /// The bar, the usual night's line over it, and the person on top; a dash where there is neither a night nor a look.
    private func drawing(_ night: NightBars.Night, isChosen: Bool) -> some View {
        ZStack(alignment: .bottom) {
            if let bar = night.height {
                NightBar(isToday: night.day.isToday, isChosen: isChosen)
                    .frame(height: CGFloat(bar))
            }
            if let usual = bars.usualHeight {
                UsualNightLine()
                    .padding(.bottom, CGFloat(usual) - UsualNightLine.width / 2)
            }
            if let level = night.day.level {
                NightPerson(level: level, family: family)
                    .padding(.bottom, CGFloat(night.height ?? 0))
            } else if night.height == nil {
                Text(verbatim: "\u{2013}")
                    .notebookText(.secondary)
                    .fixedSize()
            }
        }
    }

    /// The weekday the person woke on, in three letters, or "Today".
    private func weekday(_ day: FigureAgePage.Day) -> Text {
        if day.isToday { return Text("home.today.label.today") }
        return day.wakeDay.startDate(in: calendar).map { date in Text(date, format: .dateTime.weekday(.abbreviated)) } ?? Text(verbatim: "–")
    }
}

/// One night's bar. Its lower end fades out: it is counted from four hours up (`NightBars`), so it does not claim to stand on zero.
private struct NightBar: View {
    let isToday: Bool
    let isChosen: Bool

    /// The bar's width; a narrow phone's column gives it less.
    private static let width: CGFloat = 34

    var body: some View {
        let ink: Color = isToday ? NotebookColor.pen.color : NotebookColor.washCloud.color
        let shape = UnevenRoundedRectangle(topLeadingRadius: 7, bottomLeadingRadius: 3, bottomTrailingRadius: 3, topTrailingRadius: 7)
        shape
            .fill(LinearGradient(
                stops: [
                    Gradient.Stop(color: ink, location: 0.4),
                    Gradient.Stop(color: ink.opacity(isToday ? 0.35 : 0.25), location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            ))
            .overlay {
                if isChosen {
                    shape
                        .stroke(NotebookColor.pen.color, lineWidth: 2)
                        .padding(-2)
                }
            }
            .frame(maxWidth: Self.width)
            .padding(.horizontal, 3)
    }
}

/// The person of one morning, whole, his feet on the bar: a drawing of his own walk; in the public build, which has no drawn frames, the
/// illustrator's head of that body.
private struct NightPerson: View {
    let level: FigureAgeLevel
    let family: String

    private static let headSide: CGFloat = 32

    /// How tall he is on the bars: the child small, the old man a little shorter than the grown-up.
    static func height(_ level: FigureAgeLevel) -> CGFloat {
        guard DrawnHome.frames != nil else { return headSide }
        switch level {
        case .child: return 42
        case .middle: return 55
        case .old: return 52
        }
    }

    var body: some View {
        let height: CGFloat = Self.height(level)
        if let still = SceneFigureStill(level.frameAge, frames: DrawnHome.frames, height: height) {
            // He may stand out past his own column; the bars keep the columns.
            still
                .frame(width: 0)
        } else {
            SceneFigureHead(figureBody: DrawnFigure.headBody(level: level, family: family))
                .frame(maxWidth: Self.headSide)
                .frame(height: Self.headSide)
        }
    }
}
