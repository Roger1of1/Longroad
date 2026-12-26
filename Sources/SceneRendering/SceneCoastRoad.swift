import SwiftUI

/// The Recovery page's one road in the coast's own paint (D-UI-27, 25 December 2026; `SceneCoastTable.Scale`, tools/coast/bake.py): the
/// path and its grass from a good recovery on the left to a very low one on the right, steeper and steeper. A still picture of
/// 298 x 104 pt that fills the frame it is given. It lies on a page and not in the scene, so it is light or dark as the page is, whatever
/// the hour.
///
/// The picture alone: who stands on it, the words under it and what VoiceOver says of it are the page's.
public struct SceneCoastRoad: View {
    /// The colour at the picture's top, for what a host shows over it.
    public let air: Color
    private let picture: CGImage

    /// Nil without a coast and where its picture cannot be decoded: the host draws a road of its own.
    public init?(_ coast: SceneCoast?, isDark: Bool) {
        guard let road = coast?.road(isDark: isDark) else { return nil }
        picture = road.picture
        air = SceneColor(hex: road.air).color
    }

    public var body: some View {
        Image(decorative: picture, scale: 1)
            .resizable()
    }
}
