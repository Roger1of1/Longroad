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
/// combination no real content has): the longest cost sentence in either language, one weather change on every 5-minute grid
/// point of the 3-hour forecast window, fractional timestamps of the longest printed width, the longest posture word.
@Suite("Live Activity limits: 4 KB of data, eight hours of life (WG-1)")
struct LiveActivityLimitsTests {

    /// ActivityKit's combined limit for an activity's attributes and content state.
    static let activityKitDataLimit = 4_096
    /// What the worst case must stay under: three quarters of the limit, a margin of 1,024 bytes kept free whatever the content
    /// grows to. On 1 November 2026 the worst case measured 2,012 bytes in English and 2,023 in Chinese (49% of the limit, about
    /// 2 KB to spare); 36 weather changes of about 45 bytes each are three quarters of it, and a real 3-hour sky has a handful.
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

    /// The longest cost sentence `FocusCostCalculator.sentence` produces in `language`, in UTF-8 bytes: every banding of the
    /// three heart-rate measures, with and without enough coverage, at seated minutes of each digit width up to the longest
    /// session.
    static func longestCostSentence(_ language: CopyLanguage) -> String {
        let longestMinutes = Int(max(FocusConstants.readingTimeout, FocusConstants.exerciseTimeout) / 60)
        let minutes = [1, 10, 100, longestMinutes]
        let elevations: [Double?] = [nil, 0, 10, 20]
        let slopes: [Double?] = [nil, 0, 5]
        let recoveries: [Double?] = [nil, 3, 8, 12]
        let coverages: [Double] = [0, 1]
        var longest = ""
        for seated in minutes {
            for elevation in elevations {
                for slope in slopes {
                    for recovery in recoveries {
                        for coverage in coverages {
                            let cost = FocusCost(
                                elevationBPM: elevation, slopePer10Min: slope, recoveryMinutes: recovery,
                                seatedMinutes: seated, hrCoverage: coverage
                            )
                            let sentence = FocusCostCalculator.sentence(cost, language: language)
                            if sentence.utf8.count > longest.utf8.count {
                                longest = sentence
                            }
                        }
                    }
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
            costSentence: longestCostSentence(language),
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

    @Test("The longest cost sentence in each language is a full one: three clauses, three-digit minutes, inside the copy budget")
    func longestSentencesAreFull() {
        for language in CopyLanguage.allCases {
            let sentence = Self.longestCostSentence(language)
            let separator = FocusConstants.Cost.Wording.separator.text(language)
            #expect(sentence.components(separatedBy: separator).count == 3, "\(language.rawValue): \(sentence)")
            #expect(sentence.filter { ("0"..."9").contains($0) }.count == 3, "\(language.rawValue): \(sentence)")
            #expect(CopyBudget.costSentence.length(of: sentence) <= FocusConstants.Cost.maxSentenceLength(language))
        }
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
