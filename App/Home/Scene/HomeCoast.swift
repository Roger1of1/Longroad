import AppCore
import AppPresentation
import Foundation
import SceneEngine
import SceneRendering

/// The coast the drawn figure walks along on the scene Home (D-UI-27, 25 December 2026): the baked pictures and their table
/// (tools/coast/bake.py, `App/Coast/`), read once from the app's bundle. Debug, Internal and Beta carry them; Release leaves every
/// `coast*` file out (project.yml, and the release harness refuses one there), so there `coast` is nil and the hill is painted
/// as before (Release draws the classic Home, which never asks).
enum HomeCoast {
    /// The coast, or nil when the bundle carries none or it cannot be read (`SceneCoast.load` says why in the console).
    static let coast: SceneCoast? = {
        guard let table = Bundle.main.url(forResource: "coast", withExtension: "json"), let coast = SceneCoast.load(table: table) else {
            return nil
        }
        PictureMemory.lettingGo { coast.keepOnlyLast() }
        return coast
    }()

    /// Decodes the coast in the light Home opens in, off the main thread, while the rest of the app is made ready (`AppRootView`): Home's
    /// first picture finds it there, where it would hold the screen up for about a tenth of a second. `sample`: the sample day, when Home
    /// opens on that; else it is the day of `scene`'s latest snapshot.
    @MainActor
    static func decodeAhead(_ scene: any ScenePort, sample: ExampleSession?) async {
        guard let coast else { return }
        var snapshot: SceneSnapshot? = sample?.scene.snapshot
        if sample == nil { snapshot = try? await scene.latestSceneSnapshot() }
        guard let snapshot else { return }
        let date: Date = sample?.home.now ?? AppClock.now()
        let parameters: SceneParameters = SceneScreenFrame.parameters(snapshot: snapshot, at: date)
        coast.decodeAhead(for: parameters, in: SceneDaylight(at: date, calendar: .autoupdatingCurrent))
    }

    /// What the words on the scene Home's picture of `parameters` lie on, for their ink (`SceneInk`): the coast in the builds that carry
    /// it, else the painted sky and hill. (The top of a page is `.coastCloseUp` where it is given the coast. A full sketch is neither: its
    /// words are the page's own.)
    static func lies(under parameters: SceneParameters) -> SceneInkTable.Picture {
        guard coast != nil, DrawnHome.frames != nil else { return .painted }
        return .coast(knowsRoad: !parameters.sketch.contains(.dashedGround))
    }
}
