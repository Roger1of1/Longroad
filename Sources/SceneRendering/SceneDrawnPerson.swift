import SwiftUI

/// Somebody on the road of the light picture (`SceneDrawnLightView`): a moving picture, and how far along the road from the place where the picture's
/// own person stands by the day it is, in pixels of its own, forward above 0. The widget's own person is at that place, always; somebody who comes or
/// goes has a place of their own in every picture of their steps (docs/plans/2027-01-01-widget-film.md, 3.5).
public struct SceneDrawnPerson: Sendable, Identifiable {
    /// What the host lays over somebody, pool of shadow and all, in a view of that size: the shutters of a picture that is there for a moment only.
    public typealias Cover = @MainActor @Sendable (_ person: AnyView, _ size: CGSize) -> AnyView

    /// The pool of shadow under somebody.
    public enum Shadow: Sendable {
        /// The one the light picture lays under its own person, behind them all.
        case scene
        /// One of this body (nil: the reference, the child) that goes with the picture: it lies under it wherever that is, and is seen as long as that is.
        case own(SceneFigureBody?)
        case none
    }

    /// Who it is among those in the picture: where a host asks for the same picture anew, the same views stay. The widget's own person needs no name.
    public let id: String
    /// nil: nothing of them but their pool of shadow.
    let motion: SceneDrawnFigure.Motion?
    let along: Double
    let shadow: Shadow
    /// How many times smaller than it is seen the picture is laid out, as the ground's layers are (`SceneDrawnGround.Layer`). Only a picture with a pool
    /// of its own or a cover is.
    let growth: Double
    let cover: Cover?

    public init(
        _ motion: SceneDrawnFigure.Motion, id: String = "", along: Double = 0, shadow: Shadow = .scene, growth: Double = 1, cover: Cover? = nil
    ) {
        self.id = id
        self.motion = motion
        self.along = along
        self.shadow = shadow
        self.growth = growth.isFinite && growth > 0 ? growth : 1
        self.cover = cover
    }

    /// The pool of shadow of `body` alone, at the place where the picture's own person stands and as the picture lays it there: for somebody whose
    /// lanes are drawn without one, because nothing may hold them.
    public init(shadowOf body: SceneFigureBody?, id: String = "shadow", cover: Cover? = nil) {
        self.id = id
        self.motion = nil
        self.along = 0
        self.shadow = .own(body)
        self.growth = 1
        self.cover = cover
    }
}

/// Somebody's pool of shadow and their picture over it, on level ground, in one view (`SceneDrawnPersonBox`).
struct SceneDrawnPersonGroup: View {
    let laid: SceneDrawnPersonBox
    /// How dark the pool is (`FigureGroundShadow.strength`).
    let strength: Double
    let picture: SceneDrawnMotionView?

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let pool = laid.pool, strength > 0 {
                WatercolorPathShadow.gradient(strength: strength)
                    .frame(width: pool.width, height: pool.height)
                    .offset(x: pool.minX, y: pool.minY)
            }
            if let picture, let tile = laid.tile {
                picture
                    .offset(x: tile.minX, y: tile.minY)
            }
        }
        .frame(width: laid.size.width, height: laid.size.height, alignment: .topLeading)
    }
}

extension View {
    /// Where one entry of a widget takes over from the one before, WidgetKit animates whatever is different: what is new comes up softly, and what lies
    /// elsewhere moves there. Of the people on the road and the ground under them nothing may. Their pictures are cut to fit their film, so the next
    /// film's lie a little elsewhere in a view of another size, and for a third of a second somebody who stands still would slide into place.
    func changesAtOnce() -> some View {
        transaction { transaction in
            transaction.animation = nil
            transaction.disablesAnimations = true
        }
        .transition(.identity)
    }
}
