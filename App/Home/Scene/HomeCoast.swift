import Foundation
import SceneRendering

/// The coast the drawn figure walks along on the scene Home (D-UI-27, 25 December 2026): the baked pictures and their table
/// (tools/coast/bake.py, `App/Coast/`), read once from the app's bundle. Debug, Internal and Beta carry them; Release leaves every
/// `coast*` file out (project.yml, and the release harness refuses one there), so there `coast` is nil and the hill is painted
/// as before (Release draws the classic Home, which never asks).
enum HomeCoast {
    /// The coast, or nil when the bundle carries none or it cannot be read (`SceneCoast.load` says why in the console).
    static let coast: SceneCoast? = Bundle.main.url(forResource: "coast", withExtension: "json")
        .flatMap { SceneCoast.load(table: $0) }
}
