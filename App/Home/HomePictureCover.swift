import SceneRendering
import SwiftUI

/// The figure under a sheet (D-UI-16): SwiftUI keeps a page on screen under its sheets, so the picture's figure would walk on
/// unseen at 30 frames a second. While a full-height sheet hides the picture (`hidesPicture`, from `HomeSheetCover`) this sets
/// `sceneAnimationPaused` on the page it modifies, once the sheet has risen over the picture (`delay`), and clears it the moment
/// the cover lifts. One task per change of cover (`task(id:)`), so a sheet closed before it has risen never stops the figure.
/// The renderer holds the walk by itself while the app is not active and while the figure is scrolled out of sight
/// (`SceneAnimationClock`).
///
/// Apply it to the page alone, before the page's sheets: a sheet presented from outside the modifier keeps its own pictures
/// walking. Home (`SceneScreenContent`) and the example Home (`ExampleHomeScreen`) use it.
struct HomePictureCover: ViewModifier {
    let hidesPicture: Bool

    @State private var covered = false

    /// How long a sheet takes to rise over the picture. Until then the figure walks on, so that it does not stop in sight.
    // Ruled value, the spec gives none (30 October 2026): a little longer than the system's sheet presentation, about half a second.
    static let delay: Duration = .milliseconds(600)

    func body(content: Content) -> some View {
        content
            .environment(\.sceneAnimationPaused, covered)
            .task(id: hidesPicture) {
                await cover(hidesPicture)
            }
    }

    private func cover(_ hides: Bool) async {
        guard hides else {
            covered = false
            return
        }
        do {
            try await Task.sleep(for: Self.delay)
        } catch {
            return
        }
        covered = true
    }
}
