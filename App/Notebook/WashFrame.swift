import SceneRendering
import SwiftUI

/// The static masks that set a watercolor picture into the pad, made once for one frame by tools/watercolor-art
/// (build_wash_masks.py: `<name>-edge`, `<name>-rim`; build_wash_recess.py: `<name>-recess-shadow`, `<name>-recess-lip`, each
/// with a light and a dark appearance). `WashFrame` stretches them over a frame of the same aspect, so one set fits every iPhone.
struct WashMasks: Sendable {
    let edge: String
    let rim: String
    let recessShadow: String
    let recessLip: String
    /// The frame the masks were made for, in points on a 402-pt screen (the frame is the page's width less 16 at this aspect).
    let frameSize: CGSize

    init(name: String, frameSize: CGSize) {
        edge = name + "-edge"
        rim = name + "-rim"
        recessShadow = name + "-recess-shadow"
        recessLip = name + "-recess-lip"
        self.frameSize = frameSize
    }

    /// Home's picture (D-UI-14 P1, D-UI-15 v3): 386 x 428 pt.
    static let home = WashMasks(name: "wash", frameSize: CGSize(width: 386, height: 428))
    /// The onboarding tour's example (28 October 2026): 386 x 204 pt, its own set rather than Home's stretched, which would squash
    /// the ragged sides and thin the top and bottom. Inside the scene insets the scene keeps the medium widget's proportions.
    static let tourExample = WashMasks(name: "tour-wash", frameSize: CGSize(width: 386, height: 204))

    /// The pooled pigment at the wash's edge: a warm grey (#968A7E), part of the painting like the art's own colours, multiplied
    /// through the rim mask (peak alpha 0.6) in both appearances.
    static let rimPigment = Color(red: 150 / 255, green: 138 / 255, blue: 126 / 255)

    /// Where the scene is laid out inside the frame: 22 pt from the top and 16 pt from the other sides, so the ragged edge (about
    /// 9 pt in, give or take 8) only ever cuts wash and the ends of the ground line, never the sun or the figure.
    var sceneInsets: SceneLayoutInsets {
        SceneLayoutInsets(
            top: 22 / frameSize.height, leading: 16 / frameSize.width, bottom: 16 / frameSize.height, trailing: 16 / frameSize.width
        )
    }
}

/// A watercolor picture set into the pad (D-UI-14 variant P1, D-UI-15 v3): no tape and no frame. The picture ends in a ragged
/// wash edge with a slightly darker wet rim, and is sunk into the pad along that edge: with light from the top left, the wash's
/// top and leading walls throw a shadow onto it and its lower trailing lip catches the light. Home's picture and the onboarding
/// tour's example use it, each with its own masks.
///
/// - Static masks only (`WashMasks`): the rim lays a warm grey over the picture with multiply (pooled pigment), the edge masks the
///   group, and the recess's shadow and lip are drawn over it, tinted by `recess-shadow` and `recess-lip`. No image filter runs per
///   frame; while the figure walks, the masked group is composited offscreen, as any masked view is. The painting blends normally
///   in both appearances, so its colours are exact on the aged pad.
/// - `isPainted` false (a full sketch: nothing painted, `SceneParameters.paintsWash`): there is no wash, so there is no rim and no
///   recess either; the pencil is drawn on the pad itself (the scene leaves its blank sky clear, `sketchesOnPage`). The edge mask
///   stays, so the ground line's ends fade out where the wash would have been. Both overlays stay in the tree at opacity 0, so
///   the picture keeps its identity (and its figure's clock) when the first painting arrives.
/// - The frame is the proposed width at the masks' aspect; the caller gives the horizontal inset (8 pt either side on Home).
struct WashFrame<Picture: View>: View {
    let masks: WashMasks
    let isPainted: Bool
    let picture: Picture

    init(masks: WashMasks, isPainted: Bool, @ViewBuilder picture: () -> Picture) {
        self.masks = masks
        self.isPainted = isPainted
        self.picture = picture()
    }

    var body: some View {
        picture
            .overlay {
                Image(decorative: masks.rim)
                    .renderingMode(.template)
                    .resizable()
                    .foregroundStyle(WashMasks.rimPigment)
                    .blendMode(.multiply)
                    .opacity(isPainted ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .compositingGroup()
            .mask {
                Image(decorative: masks.edge)
                    .resizable()
            }
            .aspectRatio(masks.frameSize.width / masks.frameSize.height, contentMode: .fit)
            .overlay {
                recess
                    .opacity(isPainted ? 1 : 0)
            }
    }

    /// The recess along the wash edge: the walls' shadow, then the lit lip, over the picture (static masks, tinted).
    private var recess: some View {
        ZStack {
            Image(decorative: masks.recessShadow)
                .renderingMode(.template)
                .resizable()
                .foregroundStyle(NotebookColor.recessShadow.color)
            Image(decorative: masks.recessLip)
                .renderingMode(.template)
                .resizable()
                .foregroundStyle(NotebookColor.recessLip.color)
        }
        .allowsHitTesting(false)
    }
}
