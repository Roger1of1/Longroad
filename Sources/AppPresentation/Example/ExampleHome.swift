import AppCore
import FocusSession
import Foundation
import Ingestion
import Insights
import os
import SceneEngine
import VitalsCore

/// A full Home on sample data, for anyone who has no nights of their own yet. App Review's reviewers usually have no Apple Watch
/// with sleep history, and without data the app has nothing of the person's to draw (guideline 2.1). It is visible and documented
/// (guideline 2.5.19 rules out hidden features) and named in the review notes. Two screens show it:
///
/// - **The scene Home's sample day** (D-UI-25, 24 December 2026; `SampleHomeScreen` in the app): the first screen of a fresh
///   install, and Home until the person's own first picture, on one of three days (`SampleDay`).
/// - **"See an example"** (Roger, 31 October 2026; `ExampleHomeScreen`), where Home is the classic one: a pen link on the
///   night-data page of onboarding and on Home until its first settled picture (`ExampleEntry`), on one of two (`ClassicDay`).
///
/// This object answers every port Home's two models read (`sceneModel()`, `readoutsModel()`) from one `ExampleDay`: the
/// picture with the walking figure, the verdict, the summary, Notes, and the detail pages with their charts, each day at one
/// moment of today (`instant(for:on:calendar:)`). The person in it is `ExamplePerson`: an Apple Watch at night (the App Store
/// build has no other source), Longroad unlocked, the default preferences.
///
/// **Read-only by construction.** It holds no store, no HealthKit source, no notification scheduler, widget reloader, Live
/// Activity presenter, background scheduler or App Store connection, and it never reaches the composition root: the example
/// cannot read the person's data or change anything. Each write a port offers (start or end focus, a rating, notification
/// feedback, a purchase or restore, a preference or profile change, a WHOOP connection, a Health request, an export) is refused:
/// it changes nothing, it is appended to `refusedWrites` and handed to `onWrite` (which logs it), and a throwing call throws
/// `ExampleRefusal`. Home's views in the example do not offer those actions in the first place (`ExampleHomeScreen` in the app).
/// The one thing it holds is the session-end prompt's memory (`ratingMemory`, a `UserDefaults` domain of its own), which Home's
/// model reads on every load; with no session in the example nothing is ever written to it.
@MainActor
public final class ExampleHome {

    /// The days there are to show, by the screen that shows them.
    public enum Day: Sendable, Hashable, CaseIterable {
        /// The classic Home's example.
        case classic(ClassicDay)
        /// The scene Home's sample.
        case sample(SampleDay)

        public static let allCases: [Day] = ClassicDay.allCases.map(Day.classic) + SampleDay.allCases.map(Day.sample)

        /// The local time of day the example stands at (`ExampleHome.instant(for:on:calendar:)`): the scripts count their times
        /// from it, so the calm day woke at 7:00 and goes to bed about 23:30, and the steep, rainy day woke at 7:30 after a short
        /// night and goes to bed about 23:00, whatever time it is when the example is opened. The three sample days share one
        /// moment, so their light is the same and any two pictures of them compare.
        public var timeOfDay: (hour: Int, minute: Int) {
            switch self {
            case .classic(.calm), .sample: (10, 30)
            case .classic(.steepRain): (15, 0)
            }
        }

        /// The day's script, as an Apple Watch night (the App Store build's only source; no WHOOP anywhere in the example).
        public var script: ExampleDay.Script {
            var script: ExampleDay.Script
            switch self {
            case .classic(.calm): script = .calibrated
            case .classic(.steepRain): script = .steepRain
            case .sample(.rested): script = .rested
            case .sample(.usual): script = .usual
            case .sample(.wornOut): script = .wornOut
            }
            script.nightSource = .appleWatch
            return script
        }
    }

    /// The two days of the classic Home's example.
    public enum ClassicDay: String, Sendable, CaseIterable {
        /// A calm day: Steady's flat ground, a clear sky clouding over in the afternoon (`ExampleDay.Script.calibrated`).
        case calm
        /// A steep, rainy day: a Recover day after a short night, rain now and again this evening (`ExampleDay.Script.steepRain`).
        case steepRain

        /// The other day (the example's switch).
        public var other: ClassicDay {
            switch self {
            case .calm: .steepRain
            case .steepRain: .calm
            }
        }
    }

    /// A write a port was asked for, which the example refused.
    public enum Write: String, Sendable, CaseIterable {
        case startFocus
        case endFocus
        case rateSession
        case rateSegment
        case walkReminders
        case notificationFeedback
        case readProducts
        case purchase
        case restorePurchases
        case preferences
        case profileSettings
        case notificationReadiness
        case vo2Calibration
        case whoopCredentials
        case whoopConnection
        case healthRequest
        case export
    }

    /// The `UserDefaults` domain of the example's session-end prompt memory (`ratingMemory`); never written (see the type).
    public static let defaultsSuiteName = "com.longroad.app.example"

    public let day: Day
    /// The moment the example stands at; its clock does not move (`sceneModel()`, `readoutsModel(calendar:)`).
    public let now: Date
    /// The sample values every reader answers from.
    public let sample: ExampleDay
    /// The writes refused so far, in order. Nothing they asked for happened.
    public private(set) var refusedWrites: [Write] = []
    public let ratingMemory: RatingPromptMemory

    private let language: CopyLanguage
    private let onWrite: @MainActor (Write) -> Void

    /// `day` at `now` (`ExampleDay.make`; the app passes `instant(for:on:calendar:)`): `calendar` is the Gregorian civil calendar
    /// in the device's time zone, as the composition root uses it; `language` is the app's (the verdict and the snapshot's
    /// subtitle). `defaults`: the prompt memory's domain (`appDefaults()` in the app, a volatile one in tests). `onWrite` hears of
    /// each refused write.
    public init(
        day: Day, at now: Date, calendar: Calendar, language: CopyLanguage, defaults: SharedDefaults,
        onWrite: @escaping @MainActor (Write) -> Void = ExampleHome.logRefusal
    ) {
        self.day = day
        self.now = now
        sample = ExampleDay.make(day.script, at: now, calendar: calendar, language: language)
        ratingMemory = RatingPromptMemory(defaults: defaults)
        self.language = language
        self.onWrite = onWrite
    }

    /// The moment `day` stands at on the calendar day of `date`: that day at the day's `timeOfDay`, local time.
    ///
    /// A fixed moment rather than the clock: the scripts count waking, bedtime and the weather's changes from "now", which reads
    /// as an ordinary day only at an ordinary hour (opened at 3 a.m., "now" would have woken at half past eleven at night). So
    /// the example is one moment of a day, the same at any hour, and Home's views draw it at that moment (`HomeExampleChrome`
    /// in the app); only the figure walks.
    public static func instant(for day: Day, on date: Date, calendar: Calendar) -> Date {
        let time = day.timeOfDay
        return calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: date)
            ?? calendar.startOfDay(for: date).addingTimeInterval(TimeInterval(time.hour * 3_600 + time.minute * 60))
    }

    /// The prompt memory's domain in the app: `defaultsSuiteName`, or the standard domain should the system refuse the name
    /// (it refuses only the app's own bundle identifier and the global domain).
    public static func appDefaults() -> SharedDefaults {
        SharedDefaults(UserDefaults(suiteName: defaultsSuiteName) ?? .standard)
    }

    /// Home's scene model on the example, its clock held at `now`.
    public func sceneModel() -> SceneScreenModel {
        let instant: Date = now
        return SceneScreenModel(
            scene: self, focus: self, entitlement: self, whoop: self, health: self, settings: self, language: language,
            now: { instant }
        )
    }

    /// Home's readouts model on the example, its clock held at `now`; `calendar` as for `init` (the model keeps only its time
    /// zone).
    public func readoutsModel(calendar: Calendar) -> HomeReadoutsModel {
        let instant: Date = now
        return HomeReadoutsModel(
            insights: self, scene: self, experiment: self, health: self, settings: self, whoop: self, entitlement: self,
            checkIn: nil, language: language, calendar: calendar, now: { instant }
        )
    }

    /// The default `onWrite`: a note in the log (no personal data: the example has none).
    public static func logRefusal(_ write: Write) {
        Logger(subsystem: "com.longroad.app", category: "example")
            .notice("Example refused a write: \(write.rawValue, privacy: .public)")
    }

    private func refuse(_ write: Write) {
        refusedWrites.append(write)
        onWrite(write)
    }
}

/// What a throwing port call answers in the example: nothing was done.
public struct ExampleRefusal: Error, Equatable {
    public let write: ExampleHome.Write
}

// MARK: - The scene

extension ExampleHome: ScenePort {
    /// The sample never changes while it is shown.
    public var sceneRevision: Int { 0 }
    public var pendingLanding: NotificationLanding? { nil }

    public func latestSceneSnapshot() async throws -> SceneSnapshot? {
        sample.snapshot
    }

    public func latestSceneSnapshotIsUnsettled() async throws -> Bool {
        sample.snapshotIsUnsettled
    }

    public func backfillProgress() async -> BackfillProgress? {
        sample.backfillProgress
    }

    /// The sample probes nothing.
    public func nightHistory() async -> NightHistorySummary? {
        nil
    }

    public func todayDetail() async -> SceneTodayDetail? {
        sample.todayDetail
    }

    /// There is no landing to take.
    public func consumeLanding() {}

    public func recordNotificationFeedback(notificationID: String, useful: Bool) async {
        refuse(.notificationFeedback)
    }
}

// MARK: - Focus

extension ExampleHome: FocusPort {
    public func currentSession() async throws -> FocusSessionState? {
        nil
    }

    public func startFocus(minutes: Int?) async throws -> FocusSessionState {
        refuse(.startFocus)
        throw ExampleRefusal(write: .startFocus)
    }

    /// The example has no session of its own to name: over the sample day the button and its minutes are the person's own
    /// (`SampleHomeScreen.homeLayout`).
    public func focusMinutes() async throws -> Int? {
        nil
    }

    public func endFocus() async throws -> (state: FocusSessionState, cost: FocusCost)? {
        refuse(.endFocus)
        return nil
    }

    public func rateSession(_ rating: SelfRating, sessionID: UUID) async throws {
        refuse(.rateSession)
        throw ExampleRefusal(write: .rateSession)
    }

    public func rateSegment(sessionID: UUID, readingIndex: Int, rating: SelfRating) async {
        refuse(.rateSegment)
    }

    @discardableResult
    public func remindOfWalks() async -> WalkReminder {
        refuse(.walkReminders)
        return .asked
    }

    /// The example starts no session.
    public func allowsNewFocusSessions() async -> Bool {
        false
    }
}

// MARK: - Entitlement

extension ExampleHome: EntitlementPort {
    /// Unlocked: the example never locks, never says a trial ends and never opens the paywall.
    public var entitlement: EntitlementState? { .unlocked }

    public func cachedEntitlement() -> EntitlementState? {
        .unlocked
    }

    public func entitlementProducts() async throws -> [EntitlementProductInfo] {
        refuse(.readProducts)
        throw ExampleRefusal(write: .readProducts)
    }

    public func purchase(_ product: EntitlementProduct) async throws -> EntitlementPurchaseOutcome {
        refuse(.purchase)
        throw ExampleRefusal(write: .purchase)
    }

    public func restorePurchases() async throws {
        refuse(.restorePurchases)
        throw ExampleRefusal(write: .restorePurchases)
    }
}

// MARK: - Night source

extension ExampleHome: WhoopConnectionPort {
    public var whoopState: WhoopConnectionState { .notConfigured }
    /// Apple Watch: the App Store build's only source, so the detail pages name Apple Watch and Apple Health, never WHOOP.
    public var nightSource: NightSource { .appleWatch }
    public var whoopConnectMethod: WhoopConnectMethod { .developerCredentials }

    public func refreshWhoopState() async {}

    public func saveWhoopCredentials(clientID: String, clientSecret: String) async throws {
        refuse(.whoopCredentials)
        throw ExampleRefusal(write: .whoopCredentials)
    }

    public func connectWhoop() async throws {
        refuse(.whoopConnection)
        throw ExampleRefusal(write: .whoopConnection)
    }

    public func disconnectWhoop(mode: WhoopDisconnectMode) async throws {
        refuse(.whoopConnection)
        throw ExampleRefusal(write: .whoopConnection)
    }
}

// MARK: - Health

extension ExampleHome: HealthAccessPort {
    public var healthFacts: HealthProfileFacts? { ExamplePerson.healthFacts }
    public var needsProfile: Bool { false }
    public var hasWhoopStepWrites: Bool { false }

    /// As if requested: the example asks HealthKit nothing.
    public func healthAuthorizationRequested() async -> Bool? {
        true
    }

    public func requestHealthAccess() async {
        refuse(.healthRequest)
    }

    public func startUsingHealth() async {
        refuse(.healthRequest)
    }

    /// The facts are the example's own; nothing is read from Health.
    public func reloadHealthFacts() async {}
}

// MARK: - Settings

extension ExampleHome: SettingsPort {
    /// The defaults: body age shown on Home, self-ratings on.
    public var preferences: AppPreferences { AppPreferences(onboardingCompleted: true) }
    public var profileSettings: ProfileSettings { ProfileSettings(nightSource: .appleWatch) }
    public var notificationReadiness: Set<NotificationLayer> { [] }

    public func updatePreferences(_ change: (inout AppPreferences) -> Void) {
        refuse(.preferences)
    }

    public func updateProfileSettings(_ settings: ProfileSettings) {
        refuse(.profileSettings)
    }

    public func updateNotificationReadiness(_ layers: Set<NotificationLayer>) {
        refuse(.notificationReadiness)
    }

    /// Nothing is changed ("out of range" is the outcome that says so).
    public func applyVO2Calibration(_ value: Double?) async -> VO2CalibrationOutcome {
        refuse(.vo2Calibration)
        return .outOfRange
    }

    public func crossSourceStatus() async -> CrossSourceRHRStatus? {
        nil
    }
}

// MARK: - Data products

extension ExampleHome: InsightsPort {
    public func report(for cycleID: CycleID) async -> DailyReport? {
        sample.report(for: cycleID, bodyAgeOptOut: preferences.bodyAgeOptOut)
    }

    public func reports(days: ClosedRange<LocalDay>) async -> [DailyReport] {
        sample.reports(days: days, bodyAgeOptOut: preferences.bodyAgeOptOut)
    }

    public func series(_ metric: MetricID, days: ClosedRange<LocalDay>) async -> MetricSeries? {
        sample.series(metric, days: days)
    }

    public func weeklyDigest(weekIndex: Int) async -> WeeklyDigest? {
        nil
    }

    public func behaviorAssociations(weekIndex: Int) async -> BehaviorAssociationRun? {
        nil
    }

    public func feelAgreement() async -> FeelAgreementReport? {
        nil
    }

    public func latestAgeWeekly() async -> AgeWeeklyEvent? {
        preferences.bodyAgeOptOut ? nil : sample.ageWeekly
    }

    /// The scripted records (none on the classic example's two days); nothing is backfilled, the example writes nothing.
    public func figureAgeRecords(backfilling: Bool) async -> [FigureAgeShadow] {
        preferences.bodyAgeOptOut ? [] : sample.figureAgeRecords
    }

    public func wellnessExport(audience: ExportAudience, days: ClosedRange<LocalDay>) async -> WellnessExport? {
        nil
    }

    public func exportWellness(audience: ExportAudience, days: ClosedRange<LocalDay>, passphrase: String) async throws -> URL {
        refuse(.export)
        throw ExampleRefusal(write: .export)
    }
}

// MARK: - Experiment and scorecard

extension ExampleHome: ExperimentStatusPort {
    /// The example runs no personal experiment.
    public func experimentStatus() async -> ExperimentDisplay {
        ExperimentDisplay(availability: .off)
    }

    public func forecastScorecard() async -> ForecastScorecard? {
        sample.scorecard
    }
}
