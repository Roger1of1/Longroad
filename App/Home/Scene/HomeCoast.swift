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
    static let coast: SceneCoast? = Bundle.main.url(forResource: "coast", withExtension: "json")
        .flatMap { SceneCoast.load(table: $0) }

    /// What the words on the scene Home's picture of `parameters` lie on, for their ink (`SceneInk`): the coast in the builds that carry
    /// it, else the painted sky and hill. (The top of a page is `.coastCloseUp` where it is given the coast. A full sketch is neither: its
    /// words are the page's own.)
    static func lies(under parameters: SceneParameters) -> SceneInkTable.Picture {
        guard coast != nil, DrawnHome.frames != nil else { return .painted }
        return .coast(knowsRoad: !parameters.sketch.contains(.dashedGround))
    }
}
