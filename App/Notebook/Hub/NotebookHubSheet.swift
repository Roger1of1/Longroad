import AppPresentation
import SwiftUI

/// The Notebook hub: a sheet over Home with every reading in one anatomy (Today) and the week's ledger (This week).
/// This is the seam; the tabs are built on top of it.
struct NotebookHubSheet: View {
    let scene: SceneScreenModel
    let readouts: HomeReadoutsModel
    @Binding var bodyAgeRevealed: Bool
    let now: @Sendable () -> Date
    /// Home's frame at a moment (layout, readouts): the hub shows the same readouts Home's Notes does.
    let homeFrame: (Date) -> HomeFrame
    let onClose: () -> Void

    var body: some View {
        DetailSheetFrame(
            mark: .page,
            label: Text("scene.notebook.button"),
            close: NotebookCloseAction(identifier: AccessibilityID.Notebook.close, action: onClose),
            identifier: AccessibilityID.Notebook.sheet
        ) {
            EmptyView()
        }
        .presentationDetents([.large])
    }
}
