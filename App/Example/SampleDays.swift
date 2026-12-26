import AppPresentation
import Observation
import SceneRendering

/// The scene Home's sample days, built and kept while one of them is on screen (D-UI-25, 25 December 2026;
/// `docs/plans/2026-12-24-clear-first-minute.md`, 3.1 and 3.2). One for the first screen of a fresh install and Home after it (`AppRootView`
/// holds it), so that the picture they last looked at, and the walk of the person in it, simply goes on when the one gives way to the
/// other: they draw one day, `SampleHomePlan.firstDay` (D-UI-29). "How it works" in Settings, where all three can be tried, has one of its
/// own.
///
/// Nothing is built until a sample is asked for: someone with pictures of their own never pays for it.
@Observable @MainActor
final class SampleDays {

    /// A day with Home's two models over it, read and ready to be drawn.
    struct Shown {
        let day: SampleDay
        let session: ExampleSession
    }

    /// The day taken in "How it works"; nil until one is, and everywhere else.
    private(set) var taken: SampleDay?
    /// The day in the picture: the taken one as soon as it is built. Nil until the first is.
    private(set) var shown: Shown?

    /// The figure of the picture (`sceneFigurePicture`): its walk outlives the page it was first drawn on.
    @ObservationIgnored let figurePicture = FigurePicture()
    @ObservationIgnored private var built: [SampleDay: ExampleSession] = [:]
    @ObservationIgnored private var building: [SampleDay: Task<ExampleSession, Never>] = [:]

    /// The day that belongs in the picture.
    private var wanted: SampleDay {
        taken ?? SampleHomePlan.firstDay
    }

    /// The day drawn, once it is built. Awaited before a sample page is shown, so that its first frame is the painted picture.
    func loadFirst() async {
        await draw(wanted)
    }

    /// All three, the one drawn first, so that taking one changes the picture at once; one after the other, with the page's own work
    /// between them.
    func loadAll() async {
        await loadFirst()
        for day in SampleDay.allCases {
            guard !Task.isCancelled else { return }
            _ = await session(of: day)
            await Task.yield()
        }
    }

    /// A day was tapped, or the person in the picture.
    func take(_ day: SampleDay) {
        taken = day
        if let session = built[day] {
            shown = Shown(day: day, session: session)
        } else {
            Task { await draw(day) }
        }
    }

    /// Draws `day` unless another has been taken while it was built.
    private func draw(_ day: SampleDay) async {
        let session: ExampleSession = await self.session(of: day)
        guard wanted == day, shown?.day != day else { return }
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
