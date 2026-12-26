import Foundation

/// How much of Home's picture a sheet over Home leaves in sight (D-UI-16; the figure-animation handoff, backlog item 1, the walk's
/// cost). The figure walks at 30 frames a second, the screen's largest cost, and SwiftUI keeps a view under a sheet on screen with
/// its clock running, so Home holds the walk while a sheet hides the picture (`EnvironmentValues.sceneAnimationPaused` in
/// SceneRendering). It walks on from the clock's time when the sheet goes. The renderer itself holds it while the app is not active
/// and while the figure is scrolled out of sight.
///
/// Home's sheets come one at a time (SwiftUI shows one):
/// - Settings, the full check-in, the detail pages and the paywall open at full height and hide the whole picture.
/// - The scene Home's quick note (`QuickNoteSheet`, 26 December 2026) is as high as its content, a third of the screen: the person stands in
///   sight over it, and walks on. At the largest text sizes it may reach him; it is up for one touch.
/// - The session-end sheet opens at 72 % of the full height (`SessionEndSheet`). On a 402 × 874 pt iPhone its top edge is about
///   300 pt down (the Mac round's `sessionEnd` screenshot), where the picture runs from about 110 to 540 pt: the header and the
///   top third of the picture stay in sight. The top of the figure's head stands between about 210 and 295 pt, by the slope and
///   how far along the day's road it is, so above the sheet show none of it on the flat and up to its shoulders on a steep slope
///   late in the day. The sheet is up for a tap or two, so the figure walks on rather than stop where it may be seen. Dragged up
///   to full height, or opened there at the accessibility text sizes, it hides the picture like the others.
public enum HomeSheetCover: Sendable, Equatable {
    /// No sheet.
    case none
    /// A sheet at a partial height, with the top of the picture in sight above it.
    case partial
    /// A sheet at full height, over the whole picture.
    case full

    /// Whether the figure stops walking: only a full-height sheet hides the picture.
    public var hidesPicture: Bool {
        self == .full
    }

    /// The cover now. `otherSheetPresented`: a sheet other than the session-end one is up or on its way (the screen's own state, as
    /// it keeps `SceneScreenModel.otherSheetPresented`); `quickNotePresented`: that sheet is the quick note; `endSheetPresented` and
    /// `endSheetAtFullHeight`: the session-end sheet (`SceneScreenModel.endSheet`) and whether it stands at full height.
    public static func resolve(
        otherSheetPresented: Bool, quickNotePresented: Bool = false, endSheetPresented: Bool, endSheetAtFullHeight: Bool
    ) -> HomeSheetCover {
        if quickNotePresented { return .partial }
        if otherSheetPresented { return .full }
        guard endSheetPresented else { return .none }
        return endSheetAtFullHeight ? .full : .partial
    }
}
