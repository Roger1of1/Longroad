import AppPresentation
import Observation
import SceneRendering

/// The scene Home's three sample days, built and kept while one of them is on screen, and what the person has done with the choices
/// (D-UI-25, 25 December 2026; `docs/plans/2026-12-24-clear-first-minute.md`, 3.1 and 3.2). One for the first screen of a fresh install and
/// Home after it (`AppRootView` holds it), so that the picture they last looked at, and the walk of the person in it, simply goes on when
/// the one gives way to the other. "How it works" in Settings has one of its own.
///
/// Nothing is built until a sample is asked for: someone with pictures of their own never pays for it. The day drawn is built first and
/// the other two after it, so that a choice changes the picture at once.
@Observable @MainActor
final class SampleDays {

    /// A day with Home's two models over it, read and ready to be drawn.
    struct Shown {
        let day: SampleDay
        let session: ExampleSession
    }

    /// The day chosen, and which words go with it.
    private(set) var choice: SampleChoice
    /// The day in the picture: the chosen one as soon as it is built. Nil until the first is.
    private(set) var shown: Shown?

    /// The figure of the picture (`sceneFigurePicture`): its walk outlives the page it was first drawn on.
    @ObservationIgnored let figurePicture = FigurePicture()
    @ObservationIgnored private var built: [SampleDay: ExampleSession] = [:]
    @ObservationIgnored private var building: [SampleDay: Task<ExampleSession, Never>] = [:]

    /// `taken`: begins as if that day had been touched already (DEBUG's `-DVSampleDay`); nil: as on a new phone.
    init(taken: SampleDay? = nil) {
        choice = Self.beginning(taken)
    }

    /// The day drawn, once it is built. Awaited before a sample page is shown, so that its first frame is the painted picture.
    func loadFirst() async {
        await draw(choice.day)
    }

    /// All three, the one drawn first; one after the other, with the page's own work between them.
    func load() async {
        await loadFirst()
        for day in SampleDay.allCases {
            guard !Task.isCancelled else { return }
            _ = await session(of: day)
            await Task.yield()
        }
    }

    /// A choice was touched, or the person in the picture.
    func take(_ day: SampleDay, whileWaiting: Bool) {
        choice.take(day, whileWaiting: whileWaiting)
        if let session = built[day] {
            shown = Shown(day: day, session: session)
        } else {
            Task { await draw(day) }
        }
    }

    /// "Try another day": the choices come back.
    func tryAnotherDay() {
        choice.tryAnotherDay()
    }

    /// "Look around first": the day drawn is now looked at.
    func lookAround() {
        choice.lookAround()
    }

    /// As on a new phone: everything was deleted and the first run begins again.
    func startOver() {
        choice = Self.beginning(nil)
        shown = built[choice.day].map { Shown(day: choice.day, session: $0) }
    }

    private static func beginning(_ taken: SampleDay?) -> SampleChoice {
        var choice = SampleChoice()
        if let taken { choice.take(taken) }
        return choice
    }

    /// Draws `day` unless another has been chosen while it was built.
    private func draw(_ day: SampleDay) async {
        let session: ExampleSession = await self.session(of: day)
        guard choice.day == day, shown?.day != day else { return }
        shown = Shown(day: day, session: session)
    }

    /// The day's models, read; built once however often it is asked for.
    private func session(of day: SampleDay) async -> ExampleSession {
        if let session = built[day] { return session }
        let task: Task<ExampleSession, Never> = building[day] ?? Task { @MainActor in
            let session = ExampleSession(day: .sample(day))
            await session.load()
            return session
        }
        building[day] = task
        let session: ExampleSession = await task.value
        built[day] = session
        building[day] = nil
        return session
    }
}
