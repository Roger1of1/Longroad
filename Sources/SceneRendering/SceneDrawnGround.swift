import SceneEngine
import SwiftUI

/// The ground that goes back under him, as the host gives it to the light picture (`SceneDrawnLightView`): the strip, and the views that show it.
///
/// It lies where the coast's path and grass lie without it, and takes their place. Each layer is a view of its own under one transform that leans
/// it with the road and grows it; nothing else holds the widget's timer lanes in it, no clip, mask, opacity or group
/// (docs/handoffs/widget-animation.md): a host cuts each lane at the picture's edge itself.
public struct SceneDrawnGround: Sendable {
    /// One layer of the ground: the whole strip, laid out `growth` times smaller than it is seen. What the system keeps of a text has as many
    /// pixels a point as the screen where the text is laid out, so a layer that is laid out at two thirds of its size takes four ninths of the room.
    public struct Layer: Sendable {
        let growth: Double
        let content: @MainActor @Sendable (_ tile: CGSize, _ seen: CGFloat) -> AnyView

        /// `content`: the strip's picture in a view of the size `tile`, drawn from its left end as far as `seen`: the rest is out of the picture.
        public init(growth: Double = 1, content: @escaping @MainActor @Sendable (_ tile: CGSize, _ seen: CGFloat) -> AnyView) {
            self.growth = growth.isFinite && growth > 0 ? growth : 1
            self.content = content
        }
    }

    let strip: SceneGroundStrip
    /// From the lowest to the highest.
    let layers: [Layer]

    public init(strip: SceneGroundStrip, layers: [Layer]) {
        self.strip = strip
        self.layers = layers
    }
}

/// The ground on the light picture: what runs on under the strip, then its layers.
struct SceneDrawnGroundView: View {
    let ground: SceneDrawnGround
    let place: SceneGroundPlace
    let size: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let under = place.under {
                Self.gradient(under)
                    .frame(width: size.width, height: under.height)
                    .transformEffect(CGAffineTransform(a: 1, b: place.fall, c: 0, d: 1, tx: 0, ty: under.top))
            }
            ForEach(ground.layers.indices, id: \.self) { index in
                layer(ground.layers[index])
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private func layer(_ layer: SceneDrawnGround.Layer) -> some View {
        let growth = CGFloat(layer.growth)
        let laid: SceneGroundPlace.Laid = place.laid(growth: growth)
        let transform = CGAffineTransform(a: growth, b: growth * place.fall, c: 0, d: growth, tx: place.left, ty: place.top)
        return layer.content(laid.tile, laid.seen)
            .frame(width: laid.tile.width, height: laid.tile.height, alignment: .topLeading)
            .transformEffect(transform)
    }

    private static func gradient(_ under: SceneGroundPlace.Under) -> LinearGradient {
        let stops: [Gradient.Stop] = under.colours.map { Gradient.Stop(color: SceneColor(hex: $0.colour).color, location: $0.at) }
        return LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
    }
}
