import Foundation
import Testing
import VitalsCore
@testable import FocusSession

/// ActivityKit's two hard limits on the focus Live Activity (WG-1, 1 November 2026; Apple, "Displaying live data with Live
/// Activities"): the static and dynamic data together "can't exceed a combined size of 4 KB", and an activity "can be active for
/// up to eight hours" before the system ends it (it then stays on the Lock Screen for up to four more hours).
///
/// The size is measured with the default `JSONEncoder`: ActivityKit does not document how it encodes a local `request` or
/// `update`, but a push's `content-state` must decode with default JSON settings, so the default JSON form is the encoding the
/// limit is stated against. The worst case is built from what the app can produce, every optional field set at once (a
/// combination no real content has): the longest sentence a session ends with in either language, one weather change on every 5-minute grid
/// point of the 3-hour forecast window, fractional timestamps of the longest printed width, the longest posture word.
@Suite("Live Activity limits: 4 KB of data, eight hours of life (WG-1)")
struct LiveActivityLimitsTests {

    /// ActivityKit's combined limit for an activity's attributes and content state.
    static let activityKitDataLimit = 4_096
    /// What the worst case must stay under: three quarters of the limit, a margin of 1,024 bytes kept free whatever the content
    /// grows to. On 1 November 2026 the worst case measured 2,012 bytes in English and 2,023 in Chinese (49% of the limit, about
    /// 2 KB to spare; the sentence has been shorter since 25 December 2026); 36 weather changes of about 45 bytes each are three
    /// quarters of it, and a real 3-hour sky has a handful.
    static let sizeBudget = activityKitDataLimit * 3 / 4
    /// ActivityKit ends an activity after this long.
    static let activityKitMaximumActive: TimeInterval = 8 * 3_600

    /// The content's weather changes come from the scene snapshot's timeline inside `(now, now + 3 h]`
    /// (`FocusSessionService.upcomingWeather(at:)`, `SceneConstants.Forecast.forecastWindow`); the timeline has at most one change
    /// per grid point (`SceneConstants.Forecast.timelineStep` = `HealthBuckets.length`). This target does not link SceneEngine,
    /// so the window is restated here; `WidgetCoreTests.FocusActivitySizeAssumptionsTests` pins both against SceneEngine.
    static let forecastWindow: TimeInterval = 3 * 3_600
    static let maximumUpcomingChanges = Int(forecastWindow / HealthBuckets.length)
    /// The longest `SceneEngine.Weather` raw value (clear, cloudy, rain), pinned by the same SceneEngine-side test.
    static let longestWeatherRawValue = "cloudy"

    /// A date in 2040 with seven fractional digits: ten integer digits since the reference date, so every timestamp encodes at
    /// the widest width the app will see (`Date` encodes as seconds since 2001 under the default strategy).
    static let start = Date(timeIntervalSinceReferenceDate: 1_230_000_000.123_456_7)

    /// Mirrors the stored properties of `Shared/FocusActivityAttributes.swift` (ActivityKit is not linked here);
    /// `attributesStandInMatchesTheSharedFile` keeps the two in step.
    struct AttributesStandIn: Codable {
        let sessionID: UUID
    }

    /// The longest sentence `FocusCostCalculator.sentence` produces in `language`, in UTF-8 bytes: both kinds of session, at every whole
    /// minute up to the longest one's timeout. Of several as long, the last.
    static func longestSentence(_ language: CopyLanguage) -> String {
        let longestMinutes = Int(max(FocusConstants.readingTimeout, FocusConstants.exerciseTimeout) / 60)
        var longest = ""
        for kind in FocusKind.allCases {
            for minutes in 1...longestMinutes {
                var state = FocusSessionMachine.start(
                    kind: kind, at: start, statusTier: .steady, rhythm: Rhythm.standard(for: .steady), id: FocusFixture.id
                )
                state.end = start.addingTimeInterval(Double(minutes) * 60)
                let cost = FocusCost(elevationBPM: 20, slopePer10Min: 5, recoveryMinutes: 12, seatedMinutes: minutes, hrCoverage: 1)
                let sentence = FocusCostCalculator.sentence(session: state, cost: cost, language: language)
                if sentence.utf8.count >= longest.utf8.count {
                    longest = sentence
                }
            }
        }
        return longest
    }

    /// Every optional field set, the most weather changes, the longest strings: an upper bound on any content the app builds.
    static func worstCaseContent(_ language: CopyLanguage) -> LiveActivityContent {
        let readingEnd = start.addingTimeInterval(FocusConstants.Rhythms.go.readingDuration)
        let walkingEnd = readingEnd.addingTimeInterval(FocusConstants.Rhythms.recover.walkingDuration)
        let postures = [
            FocusConstants.Posture.reading, FocusConstants.Posture.walking,
            FocusConstants.Posture.running, FocusConstants.Posture.standing,
        ]
        let posture = postures.max { $0.utf8.count < $1.utf8.count } ?? FocusConstants.Posture.standing
        let upcoming: [UpcomingWeather] = (1...maximumUpcomingChanges).map { index in
            UpcomingWeather(at: start.addingTimeInterval(Double(index) * HealthBuckets.length), weather: longestWeatherRawValue)
        }
        return LiveActivityContent(
            current: Segment(kind: .reading, start: start, end: readingEnd),
            next: Segment(kind: .walking, start: readingEnd, end: walkingEnd),
            staleDate: readingEnd,
            posture: posture,
            isEnded: false,
            costSentence: longestSentence(language),
            awaitingRating: false,
            upcomingWeather: upcoming
        )
    }

    /// Attributes and content state together, as ActivityKit counts them.
    static func encodedSize(_ content: LiveActivityContent) throws -> Int {
        let encoder = JSONEncoder()
        let attributes = try encoder.encode(AttributesStandIn(sessionID: UUID()))
        let state = try encoder.encode(content)
        return attributes.count + state.count
    }

    @Test("The worst-case attributes and content state, in both languages, encode to at most 3 KB of ActivityKit's 4 KB")
    func worstCaseFitsWithMargin() throws {
        #expect(Self.maximumUpcomingChanges == 36)
        for language in CopyLanguage.allCases {
            let content = Self.worstCaseContent(language)
            #expect(content.upcomingWeather.count == Self.maximumUpcomingChanges)
            #expect(content.costSentence?.isEmpty == false)
            let size = try Self.encodedSize(content)
            #expect(
                size <= Self.sizeBudget,
                "\(language.rawValue): \(size) bytes of \(Self.activityKitDataLimit); the budget is \(Self.sizeBudget)"
            )
        }
    }

    @Test("The longest sentence in each language is a workout's, a minute before its time limit")
    func longestSentences() {
        #expect(Self.longestSentence(.en) == "You worked out for 3h\u{00A0}59m")
        #expect(Self.longestSentence(.zhHans) == "运动了 3\u{00A0}小时\u{00A0}59\u{00A0}分")
    }

    @Test("The stand-in mirrors FocusActivityAttributes: one stored property, the session's UUID")
    func attributesStandInMatchesTheSharedFile() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: root.appendingPathComponent("Shared/FocusActivityAttributes.swift"), encoding: .utf8)
        let stored = source.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.hasPrefix("let ") || $0.hasPrefix("var ") }
        #expect(stored == ["let sessionID: UUID"], "update AttributesStandIn and the size budget when the attributes change")
        #expect(source.contains("typealias ContentState = LiveActivityContent"))
    }

    @Test("Every session ends by its timeout, well inside ActivityKit's eight hours, and no running content goes stale after it")
    func sessionsEndBeforeTheEightHourLimit() {
        for kind in FocusKind.allCases {
            // The end state stays up for its retention after `end`; counted in as well, the whole card is still under eight hours.
            #expect(kind.timeout + FocusConstants.endStateRetention < Self.activityKitMaximumActive, "\(kind)")
            for tier in [StatusTier?.none] + StatusTier.allCases.map(Optional.some) {
                let state = FocusSessionMachine.start(
                    kind: kind, at: Self.start, statusTier: tier, rhythm: Rhythm.standard(for: tier), id: UUID()
                )
                #expect(state.plannedSegments.last?.end == state.timeoutDate, "\(kind) \(String(describing: tier))")
                var minute = 0.0
                while minute <= kind.timeout / 60 + 1 {
                    let at = Self.start.addingTimeInterval(minute * 60)
                    let content = LiveActivityContentBuilder.content(
                        for: state, at: at, cost: nil, upcomingWeather: [], language: .en
                    )
                    if at >= state.timeoutDate {
                        #expect(content.isEnded && content.staleDate == nil, "past the timeout the content is the end state")
                    } else {
                        #expect(content.staleDate.map { $0 <= state.timeoutDate } == true, "\(kind) at minute \(minute)")
                    }
                    minute += 1
                }
            }
        }
    }
}
