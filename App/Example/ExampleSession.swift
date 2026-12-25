import AppPresentation
import Ingestion
import SwiftUI
import VitalsCore

/// One day of sample data and Home's two models over it, for the two screens that draw Home on it: the scene Home's sample day
/// (`SampleHomeScreen`) and the classic Home's example (`ExampleHomeScreen`). Both keep the session as long as the day is on
/// screen; nothing of it reaches the composition root (`ExampleHome`).
@MainActor
struct ExampleSession {
    let home: ExampleHome
    let scene: SceneScreenModel
    let readouts: HomeReadoutsModel

    /// `day` at its moment today, on the device's civil calendar (as the composition root's), in the app's language.
    init(day: ExampleHome.Day) {
        let calendar: Calendar = CivilCalendar.gregorian(from: .current)
        let instant: Date = ExampleHome.instant(for: day, on: AppClock.now(), calendar: calendar)
        let home = ExampleHome(
            day: day, at: instant, calendar: calendar, language: AppLanguage.current, defaults: ExampleHome.appDefaults()
        )
        self.home = home
        scene = home.sceneModel()
        readouts = home.readoutsModel(calendar: calendar)
    }

    /// Reads the day into both models; until then there is no picture to draw.
    func load() async {
        await scene.load()
        await readouts.load()
    }

    /// What Home draws of the day: at the day's one moment, whatever the clock says, always open, never in a session, and it never
    /// offers itself.
    func frame(calendar: Calendar) -> HomeFrame {
        HomeFrame.make(
            scene: scene, readouts: readouts, chrome: scene.chrome, access: .open, panel: nil, calendar: calendar, at: home.now,
            offersExample: false
        )
    }

    /// The footer's part of it.
    var layout: HomeLayout.Layout {
        HomeFrame.layout(scene: scene, readouts: readouts, access: .open, panel: nil)
    }
}
