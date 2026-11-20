import AppCore
import AppPresentation
import Foundation
import Insights
import SceneEngine
import SwiftUI
import VitalsCore

/// The hub's Today tab: Home's readouts as cards of one anatomy under small-caps time labels, "Now", "Today", "Last night" and
/// "Longer". A card is there only if Home's layout has its entry (`HomeLayout.Layout.entries`), and shows what that entry shows,
/// waiting states included; while the readouts are not admitted (`showsValues` false) every card says "Not yet" and stays shut.
///
/// - **Energy** (the sky): the state the figure's spirit shows now, noted or estimated and until when, the focus time left until
///   the weather turns, and the rest of the day as a bar of clear, cloudy and rain.
/// - **Day so far** (the road): the percent of the road, the steps, and the steps' line with its dashed projection.
/// - **Recovery** (the slope): the state in plain words by the slope's tier, the picture's word, the 7-night number and where it
///   stands among the person's usual.
/// - **You, today** (the figure): the day's sentence and why, and the last seven days as heads.
/// - **Body age**: veiled until revealed, exactly as Home's entry is (`bodyAgeRevealed`), then the entry's own words.
struct NotebookHubToday: View {
    let entries: [HomeLayout.Entry]
    let showsValues: Bool
    let readouts: HomeReadouts
    /// The rest of the day's weather (Home's own strip is eight hours).
    let sky: WeatherReadout.State
    let detail: SceneTodayDetail?
    let figureWeek: [FigureAgePage.Day]
    let family: String
    let bodyAgeRevealed: Bool
    let onRevealBodyAge: () -> Void
    let onOpen: (HomeLayout.Entry) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if entries.contains(.energy) {
                group("home.notebook.when.now", stamp: ReadoutText.time(readouts.now)) {
                    energyCard
                }
            }
            if entries.contains(.road) {
                group("home.notebook.when.today", stamp: nil) {
                    roadCard
                }
            }
            if entries.contains(.slope) || entries.contains(.figureAge) {
                group("home.notebook.when.lastNight", stamp: nil) {
                    if entries.contains(.slope) {
                        slopeCard
                    }
                    if entries.contains(.figureAge) {
                        figureCard
                    }
                }
            }
            if entries.contains(.bodyAge) {
                group("home.notebook.when.longer", stamp: nil) {
                    bodyAgeCard
                }
            }
        }
    }

    /// A time label and the cards under it.
    private func group<Content: View>(
        _ title: LocalizedStringKey, stamp: Text?, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
            LabelStampLayout(alignment: .firstTextBaseline, gap: 9) {
                Text(title)
                    .notebookText(.sectionCaption)
                    .fixedSize(horizontal: false, vertical: true)
                if let stamp {
                    stamp
                        .notebookText(.stamp)
                }
            }
            .padding(.leading, NotebookMetrics.textLeading - NotebookMetrics.pieceInset)
            .accessibilityAddTraits(.isHeader)
            content()
        }
        .padding(.top, 18)
    }

    private func card<Drawing: View>(
        _ entry: HomeLayout.Entry, face: NotebookHubCardFace, spoken: Text, @ViewBuilder drawing: @escaping () -> Drawing
    ) -> some View {
        NotebookHubCard(
            face: face, spoken: spoken, identifier: AccessibilityID.Notebook.card(entry.rawValue), seed: entry.pieceSeed,
            isEnabled: showsValues, action: { onOpen(entry) }, drawing: drawing
        )
    }

    /// The card of a reading the readouts do not give yet: "Not yet", and it does not open.
    private func notYet(_ entry: HomeLayout.Entry) -> some View {
        let face = NotebookHubCardFace(
            mark: entry.mark, name: Text(entry.notebookName), word: entry.notebookWord, headline: Text("home.entry.pending"),
            sub: nil, value: nil, isPending: true
        )
        let spoken: Text = Text("home.notebook.card.a11y.short \(face.name) \(face.headline)")
        return card(entry, face: face, spoken: spoken) { EmptyView() }
    }

    // MARK: Energy and the sky

    @ViewBuilder
    private var energyCard: some View {
        if !showsValues {
            notYet(.energy)
        } else {
            switch readouts.energy {
            case .reading(let reading):
                energyReading(reading)
            case .unknown(let lastAnswerAt):
                pending(
                    .energy, headline: Text("home.energy.unknown"), sub: ReadoutText.energyUnknownContext(lastAnswerAt: lastAnswerAt)
                )
            case .waiting:
                pending(.energy, headline: Text("home.entry.pending"), sub: Text("home.energy.wait.context"))
            }
        }
    }

    private func energyReading(_ reading: SpiritReadout) -> some View {
        var mark: NotebookMark = .checkIn
        var value: ReadoutValue?
        var title: Text?
        var strip: [StripSegment] = []
        var stripEnd: Date = readouts.now
        if case .forecast(let forecast) = sky {
            mark = ReadoutText.weatherMark(forecast.current)
            value = Self.focusLeft(forecast.remaining)
            // VoiceOver hears the whole strip, stretch by stretch (the bar itself is hidden from it; outside review A-9).
            title = ReadoutText.skySpoken(forecast.strip) ?? ReadoutText.weatherTitle(forecast.title)
            strip = StripSegment.make(forecast, now: readouts.now)
            stripEnd = forecast.stripEnd
        }
        let headline: Text = Text(ReadoutText.energyBand(reading.band))
        let sub: Text = ReadoutText.energyContext(reading) ?? ReadoutText.energyStamp(reading.source)
        let face = NotebookHubCardFace(
            mark: mark, name: Text(HomeLayout.Entry.energy.notebookName), word: HomeLayout.Entry.energy.notebookWord,
            headline: headline, sub: sub, value: value
        )
        let tail: Text = title.map { weather in Text("home.notebook.join \(sub) \(weather)") } ?? sub
        let spoken: Text = Text("home.notebook.card.a11y \(face.name) \(headline) \(tail)")
        let segments: [StripSegment] = strip
        let end: Date = stripEnd
        let start: Date = readouts.now
        return card(.energy, face: face, spoken: spoken) {
            if !segments.isEmpty {
                NotebookHubSkyStrip(segments: segments, start: start, end: end)
            }
        }
        .privacySensitive()
    }

    /// "4 h 10 m": how long until the weather turns (the focus time left under this sky); nil when it does not turn.
    private static func focusLeft(_ remaining: TimeInterval?) -> ReadoutValue? {
        guard let remaining, let parts = DurationParts.make(countdown: remaining) else { return nil }
        let minutes = ReadoutValue.Segment(number: Text(parts.minutes, format: .number), unit: Text("home.unit.minutes"))
        guard parts.hours > 0 else { return ReadoutValue(segments: [minutes]) }
        let hours = ReadoutValue.Segment(number: Text(parts.hours, format: .number), unit: Text("home.unit.hours"))
        return ReadoutValue(segments: [hours, minutes])
    }

    // MARK: The road

    @ViewBuilder
    private var roadCard: some View {
        if !showsValues {
            notYet(.road)
        } else {
            switch readouts.road {
            case .reading(let reading):
                roadReading(reading)
            case .waiting:
                pending(.road, headline: Text("home.road.wait"), sub: Text("home.road.wait.context"))
            }
        }
    }

    private func roadReading(_ reading: RoadReadout) -> some View {
        let headline: Text = Text("home.road.title \(reading.percent)")
        let sub: Text = Self.roadContext(reading.context)
        var value: ReadoutValue?
        var steps: Text?
        if let count = reading.steps {
            value = ReadoutValue(Text(count, format: .number), unit: Text("home.unit.steps"))
            steps = Text("home.notebook.valueUnit \(Text(count, format: .number)) \(Text("home.unit.steps"))")
        }
        let face = NotebookHubCardFace(
            mark: .todaysRoad, name: Text(HomeLayout.Entry.road.notebookName), word: HomeLayout.Entry.road.notebookWord,
            headline: headline, sub: sub, value: value
        )
        let tail: Text = steps.map { count in Text("home.notebook.join \(sub) \(count)") } ?? sub
        let spoken: Text = Text("home.notebook.card.a11y \(face.name) \(headline) \(tail)")
        let todayDetail: SceneTodayDetail? = detail
        let position: Double = reading.position
        return card(.road, face: face, spoken: spoken) {
            roadDrawing(todayDetail, position: position)
        }
    }

    @ViewBuilder
    private func roadDrawing(_ detail: SceneTodayDetail?, position: Double) -> some View {
        if let detail {
            let actual: [StepsCurve.Point] = StepsCurve.cumulative(buckets: detail.buckets, since: detail.since, until: detail.at)
            let projection: [StepsCurve.Point]? = StepsCurve.projection(
                stepsNow: detail.stepsNow, at: detail.at, projected: detail.projectedSteps, until: detail.habitualBedtime
            )
            NotebookHubRoadLine(actual: actual, projection: projection, stepCap: detail.stepCap)
        } else {
            RoadMicroMark(position: position)
                .frame(height: 14)
                .accessibilityHidden(true)
        }
    }

    private static func roadContext(_ context: RoadReadout.Context) -> Text {
        switch context {
        case .slept(let hours):
            guard let parts = DurationParts.make(hours: hours) else { return Text("home.road.sleepNotIn") }
            return Text("home.road.slept \(ReadoutText.duration(parts))")
        case .stepsOnly:
            return Text("home.road.stepsOnly")
        case .sleepNotIn:
            return Text("home.road.sleepNotIn")
        }
    }

    // MARK: Recovery

    @ViewBuilder
    private var slopeCard: some View {
        if !showsValues {
            notYet(.slope)
        } else {
            switch readouts.slope {
            case .reading(let reading):
                slopeReading(reading)
            case .waiting(let wait):
                pending(.slope, headline: Text(ReadoutText.slopeWaitTitle(wait)), sub: nil)
            }
        }
    }

    private func slopeReading(_ reading: SlopeReadout) -> some View {
        let headline: Text = Text(Self.recoveryWord(reading.tier))
        let sub: Text = Text(ReadoutText.tierSlopeWord(reading.slope))
        var value: ReadoutValue?
        var number: Text?
        if let milliseconds = reading.milliseconds {
            let rounded: Int = Int(milliseconds.rounded())
            value = ReadoutValue(Text(rounded, format: .number), unit: Text("home.unit.ms"))
            // Spoken with the unit spelled out ("46 milliseconds", "46 毫秒"), not "m s" (outside review A-21).
            number = Text("detail.scrub.ms.a11y \(rounded)")
        }
        let face = NotebookHubCardFace(
            mark: .slope, name: Text(HomeLayout.Entry.slope.notebookName), word: HomeLayout.Entry.slope.notebookWord,
            headline: headline, sub: sub, value: value
        )
        let measured: Text = number.map { count in Text("home.notebook.join \(sub) \(count)") } ?? sub
        // Where it stands against the person's usual, which the drawing shows and VoiceOver did not hear (outside review A-9).
        let tail: Text = reading.bandWord.map { word in Text("home.notebook.join \(measured) \(Text(ReadoutText.bandWord(word)))") } ?? measured
        let spoken: Text = Text("home.notebook.card.a11y \(face.name) \(headline) \(tail)")
        let domain: ClosedRange<Double>? = MicroMarkDomain.range(band: reading.usualRange, value: reading.milliseconds)
        let band: ClosedRange<Double>? = reading.usualRange
        let milliseconds: Double? = reading.milliseconds
        return card(.slope, face: face, spoken: spoken) {
            if let domain {
                NotebookHubUsualLine(domain: domain, band: band, value: milliseconds)
            }
        }
    }

    /// The slope's state in plain words, by tier (`ReadoutText.recoveryWord`, the one set).
    private static func recoveryWord(_ tier: StatusTier) -> LocalizedStringKey {
        ReadoutText.recoveryWord(tier)
    }

    // MARK: You, today

    @ViewBuilder
    private var figureCard: some View {
        if !showsValues {
            notYet(.figureAge)
        } else {
            switch readouts.figureAge {
            case .reading(let reading):
                figureReading(reading)
            case .waiting:
                pending(.figureAge, headline: Text("home.figureAge.pending"), sub: Text("home.figureAge.pending.context"))
            }
        }
    }

    private func figureReading(_ reading: FigureAgeReadout) -> some View {
        let headline: Text = Text(ReadoutText.figureAgeTitle(reading.level))
        let sub: Text = Text(ReadoutText.figureAgeReason(reading))
        let face = NotebookHubCardFace(
            mark: .person, name: Text(HomeLayout.Entry.figureAge.notebookName), word: HomeLayout.Entry.figureAge.notebookWord,
            headline: headline, sub: sub, value: nil
        )
        let spoken: Text = Text("home.notebook.card.a11y \(face.name) \(headline) \(sub)")
        let week: [FigureAgePage.Day] = figureWeek
        let figureFamily: String = family
        return card(.figureAge, face: face, spoken: spoken) {
            if !week.isEmpty {
                NotebookHubHeads(week: week, family: figureFamily)
            }
        }
        .privacySensitive()
    }

    // MARK: Body age

    @ViewBuilder
    private var bodyAgeCard: some View {
        if !showsValues {
            notYet(.bodyAge)
        } else {
            switch readouts.bodyAge {
            case .released(let figures)?:
                bodyAgeFigures(figures, isEarly: false)
            case .early(let estimate)?:
                bodyAgeFigures(estimate.figures, isEarly: true)
            case .calibrating?:
                pending(.bodyAge, headline: Text("home.bodyAge.calibrating"), sub: Text("home.bodyAge.calibrating.context"))
            case nil:
                pending(.bodyAge, headline: Text("home.entry.pending"), sub: Text("home.bodyAge.updatesMondays"))
            }
        }
    }

    @ViewBuilder
    private func bodyAgeFigures(_ figures: BodyAgeFigures, isEarly: Bool) -> some View {
        if bodyAgeRevealed {
            bodyAgeRevealedCard(figures, isEarly: isEarly)
        } else {
            let headline: Text = Text("home.bodyAge.hidden")
            let face = NotebookHubCardFace(
                mark: .bodyAge, name: Text(HomeLayout.Entry.bodyAge.notebookName), word: nil, headline: headline, sub: nil, value: nil
            )
            NotebookHubVeiledCard(
                face: face, spoken: Text("home.notebook.card.a11y.short \(face.name) \(headline)"),
                identifier: AccessibilityID.Notebook.card(HomeLayout.Entry.bodyAge.rawValue),
                seed: HomeLayout.Entry.bodyAge.pieceSeed, revealIdentifier: AccessibilityID.Notebook.bodyAgeReveal,
                onReveal: onRevealBodyAge, action: { onOpen(.bodyAge) }
            )
        }
    }

    private func bodyAgeRevealedCard(_ figures: BodyAgeFigures, isEarly: Bool) -> some View {
        let range: ClosedRange<Int> = figures.likelyRange ?? figures.deltaRange
        let headline: Text = ReadoutText.bodyAgeTitle(figures)
        let sub: Text
        if isEarly {
            sub = Text("home.bodyAge.earlyRange \(range.lowerBound) \(range.upperBound)")
        } else {
            sub = Text("home.bodyAge.range \(range.lowerBound) \(range.upperBound)")
        }
        let number: Text
        if let years = figures.point {
            number = Text(years, format: .number)
        } else {
            number = Text(figures.delta, format: .number.sign(strategy: .always()))
        }
        let value = ReadoutValue(number, unit: Text("home.unit.years"))
        let face = NotebookHubCardFace(
            mark: .bodyAge, name: Text(HomeLayout.Entry.bodyAge.notebookName), word: nil, headline: headline, sub: sub, value: value
        )
        let spoken: Text = Text("home.notebook.card.a11y \(face.name) \(headline) \(sub)")
        return card(.bodyAge, face: face, spoken: spoken) { EmptyView() }
            .privacySensitive()
    }

    // MARK: Waiting

    private func pending(_ entry: HomeLayout.Entry, headline: Text, sub: Text?) -> some View {
        let face = NotebookHubCardFace(
            mark: entry.mark, name: Text(entry.notebookName), word: entry.notebookWord, headline: headline, sub: sub, value: nil,
            isPending: true
        )
        let spoken: Text = sub.map { detail in Text("home.notebook.card.a11y \(face.name) \(headline) \(detail)") }
            ?? Text("home.notebook.card.a11y.short \(face.name) \(headline)")
        return card(entry, face: face, spoken: spoken) { EmptyView() }
    }
}

extension HomeLayout.Entry {
    /// The reading's plain name on the hub's cards (`ReadoutText.plainName`, the one set).
    var notebookName: LocalizedStringKey {
        ReadoutText.plainName(self)
    }

    /// The picture's word for the reading ("the sky"); nil for a reading with none.
    var notebookWord: Text? {
        switch self {
        case .energy, .weather: Text("home.notebook.word.energy")
        case .road: Text("home.notebook.word.road")
        case .slope: Text("home.notebook.word.slope")
        case .figureAge: Text("home.notebook.word.figureAge")
        case .bodyAge: nil
        }
    }
}
