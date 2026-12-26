#if LONGROAD_FREE
import Foundation
import os
import SceneRendering

/// The coast behind him in the moving widget (D-UI-27, 25 December 2026; docs/handoffs/coast-widget.md): the scene Home's bay, dunes, path
/// and grass in the widget's own small pictures (tools/coast/bake.py, `Widget/Coast/`), read once from the widget's bundle. The light
/// picture draws it standing still behind his clip (`SceneDrawnLightView`, the environment's `sceneCoast`), and the words over it take
/// their ink from it (`SceneLineInk`).
///
/// Internal and Beta alone carry the files, as they alone have this widget (project.yml, and the release harness). Where they cannot be
/// read, `coast` is nil, with a fault in the log, and the sky's wash and the hill are painted as before.
enum DrawnFigureCoast {
    static let coast: SceneCoast? = {
        guard let table = Bundle.main.url(forResource: "coast-widget", withExtension: "json"),
              let coast = SceneCoast.load(table: table, keepsOneLight: true)
        else {
            Logger(subsystem: "com.longroad.app.widget", category: "drawn-figure")
                .fault("the coast is not in the widget's bundle or cannot be read: the hill is painted instead")
            return nil
        }
        return coast
    }()
}
#endif
