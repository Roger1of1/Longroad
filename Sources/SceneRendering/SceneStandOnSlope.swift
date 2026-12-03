import SwiftUI

/// A drawn frame bent to the slope it stands on (3 December 2026; Roger: "人在坐着和走路的时候跟地面的接触要自然一点"): the Metal function
/// `standOnSlope` (App/Home/Scene/StandOnSlope.metal, the app's default shader library: `SceneFigureFrames.slopeShaders`) as a
/// distortion, with the frame's arguments (`SceneSlopeContact.arguments`). The low body is sheared so that the soles, a seat, the
/// cane's tip and the stick on the ground follow the slope, the head and the torso stay as drawn, and a walk or a run leans into
/// the climb.
///
/// The view is padded first, so paint that moves out of the frame's box (the heel behind on an uphill, a seat's coat draping to
/// the lower ground) has pixels to land on, and the padding is taken back from its layout, so the frame stays where it was
/// placed; a seat then moves down so that its contact, not its origin, lies on the slope (`Arguments.move`). Without arguments
/// (level ground, a frame with no ground) or without the library the view is drawn as it is, pixel for pixel.
struct SceneStandOnSlope: ViewModifier {
    let arguments: SceneSlopeContact.Arguments?
    let library: ShaderLibrary?

    /// The Metal function's name in the library.
    static let function: String = "standOnSlope"

    func body(content: Content) -> some View {
        if let arguments, let library {
            let offset: CGFloat = CGFloat(arguments.maxSampleOffset)
            content
                .padding(Self.insets(arguments.padding, sign: 1))
                .distortionEffect(Self.shader(arguments, in: library), maxSampleOffset: CGSize(width: offset, height: offset))
                .padding(Self.insets(arguments.padding, sign: -1))
                .offset(y: CGFloat(arguments.move))
        } else {
            content
        }
    }

    /// The padding as insets (the figure faces right: behind is the leading side), or its opposite with `sign` -1.
    static func insets(_ padding: SceneSlopeContact.Padding, sign: Double) -> EdgeInsets {
        EdgeInsets(
            top: CGFloat(sign * padding.top), leading: CGFloat(sign * padding.behind), bottom: CGFloat(sign * padding.bottom),
            trailing: CGFloat(sign * padding.ahead)
        )
    }

    /// The Metal function with its arguments, in its parameters' order: the anchor; the slope (the shear's tangent, the lean,
    /// where the slope ends behind and ahead); w's ramp (its zero and one heights, linear); a seat's legs (all 0: none).
    static func shader(_ arguments: SceneSlopeContact.Arguments, in library: ShaderLibrary) -> Shader {
        let legs: SceneSlopeContact.Legs = arguments.legs ?? SceneSlopeContact.Legs(x0: 0, x1: 0, top: 0, bottom: 0)
        let anchor: Shader.Argument = .float2(arguments.anchor)
        let slope: Shader.Argument = .float4(arguments.tanSlope, arguments.lean, arguments.slopeBehind, arguments.slopeAhead)
        let linear: Double = arguments.rampLinear ? 1 : 0
        let ramp: Shader.Argument = .float4(arguments.rampTop, arguments.rampBottom, linear, 0)
        let box: Shader.Argument = .float4(legs.x0, legs.x1, legs.top, legs.bottom)
        return Shader(function: ShaderFunction(library: library, name: function), arguments: [anchor, slope, ramp, box])
    }
}
