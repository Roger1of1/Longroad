#if DEBUG
import FigureRig
import SceneEngine
import SwiftUI

// Checking the figure (the parts lab and the walk, 28 October 2026):
// - the strips: a pose large, each strip's slice outlined in its own map (blue) and the ground point marked (red); the PSD's
//   drawn pose, the same cut into four slices per part (which must look the same: no seam, no beaded outline), and the walk's
//   contact pose with the rig's own tiles;
// - the walk at 30 fps on Home's picture, light and dark (the app screen's clock);
// - stills of the walk at four phases on each slope, light and dark, and a reading figure with its book (the drawn pose).

#Preview("Figure · strips: drawn pose, sliced, the walk's tiles") {
    ScrollView(.horizontal) {
        HStack(alignment: .top, spacing: 16) {
            FigureStripGrid(title: "Drawn pose: one strip per part", pose: RestPoseProvider.pose)
            FigureStripGrid(title: "Cut into four slices: no seams", pose: FigureStripGrid.sliced(RestPoseProvider.pose, into: 4))
            FigureStripGrid(title: "Walk set C at phase 0: the rig's tiles", pose: FigurePhasePreview.pose(phase: 0, slope: .gentle))
        }
        .padding()
    }
    .background(SceneTheme.light.paper.color)
}

#Preview("Figure · walking at 30 fps, light and dark") {
    VStack(spacing: 12) {
        ForEach([ColorScheme.light, .dark], id: \.self) { scheme in
            SceneView(parameters: SceneSamples.parameters(position: 0.6, bodyTier: 0), context: .appScreen())
                .frame(width: 354, height: 300)
                .environment(\.colorScheme, scheme)
        }
    }
    .padding()
}

#Preview("Figure · walk stills by phase and slope, light and dark") {
    ScrollView([.horizontal, .vertical]) {
        VStack(alignment: .leading, spacing: 12) {
            ForEach([false, true], id: \.self) { dark in
                ForEach(SlopeTier.allCases, id: \.self) { slope in
                    HStack(spacing: 8) {
                        ForEach([0.0, 0.25, 0.5, 0.75], id: \.self) { phase in
                            FigurePhasePreview(slope: slope, phase: phase, theme: dark ? .dark : .light)
                        }
                    }
                }
            }
            ScenePreviewCell(
                title: "Reading: the drawn pose, the book in the far hand",
                parameters: SceneSamples.parameters(position: 0.4, posture: .reading),
                context: .widget(.systemMedium)
            )
        }
        .padding()
    }
}

/// One still of the walk: the scene at `slope` with its tier's spirit, the young body, drawn by the watercolor renderer with the
/// settled walk at `phase` (`RigPoseSource`'s mapping, `FigureRig.settledPose`).
struct FigurePhasePreview: View {
    let slope: SlopeTier
    let phase: Double
    let theme: SceneTheme

    /// Always the same pose: the walk of the request's parameters at one phase.
    private struct FixedPhase: FigurePoseSource {
        let phase: Double

        func pose(for request: FigurePoseRequest) -> FigurePose {
            guard let walk = RigPoseSource.walk(for: request) else { return RestPoseProvider().pose(for: request) }
            return FigureRig.settledPose(phase: phase, parameters: walk, stripTolerance: RigPoseSource.stripTolerance)
        }
    }

    var body: some View {
        let parameters = SceneSamples.parameters(slope: slope, position: 0.55, bodyTier: 0)
        let context = SceneRenderContext.widget(.systemMedium)
        VStack(alignment: .leading, spacing: 4) {
            WatercolorRenderer(poseSource: FixedPhase(phase: phase))
                .scene(for: parameters, in: context, theme: theme)
                .frame(width: 240, height: 112)
                .clipShape(.rect(cornerRadius: 12))
            Text(verbatim: SceneVocabulary.slopeWord(slope, language: .en) + ", phase " + String(format: "%.2f", phase))
                .font(.caption2)
        }
    }

    /// The walk's settled pose at `phase` on `slope`, for the strip grid.
    static func pose(phase: Double, slope: SlopeTier) -> FigurePose {
        let parameters = SceneSamples.parameters(slope: slope, bodyTier: 0)
        let request = FigurePoseRequest(parameters: parameters, slopeDegrees: slope.degrees, time: nil)
        return FixedPhase(phase: phase).pose(for: request)
    }
}

/// The pose at 0.3 pt per PSD pixel with its strips outlined: for checking that the parts meet where the PSD has them.
struct FigureStripGrid: View {
    let title: String
    let pose: FigurePose

    private static let placement = FigurePlacement(origin: CGPoint(x: 200, y: 380), pointsPerUnit: 0.3)

    var body: some View {
        let drawing = FigureDrawing(pose: pose, images: WatercolorFigure.partImages, placement: Self.placement, book: nil)
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
            Canvas { context, _ in
                drawing.draw(in: &context)
                Self.drawGrid(pose, in: &context)
            }
            .frame(width: 400, height: 420)
            .background(Color.white.opacity(0.5))
        }
    }

    /// Each strip's slice in its map (a hairline at any scale) and a cross on the ground point.
    static func drawGrid(_ pose: FigurePose, in context: inout GraphicsContext) {
        for part in pose.parts {
            for strip in part.strips {
                let map: RigAffine = placement.map(strip)
                guard map.isDrawable else { continue }
                var stripContext = context
                stripContext.concatenate(CGAffineTransform(map))
                stripContext.stroke(Path(CGRect(strip.source)), with: .color(.blue.opacity(0.6)), lineWidth: 1 / map.linearScale)
            }
        }
        let origin: CGPoint = placement.origin
        var cross = Path()
        cross.move(to: CGPoint(x: origin.x - 8, y: origin.y))
        cross.addLine(to: CGPoint(x: origin.x + 8, y: origin.y))
        cross.move(to: CGPoint(x: origin.x, y: origin.y - 8))
        cross.addLine(to: CGPoint(x: origin.x, y: origin.y + 8))
        context.stroke(cross, with: .color(.red), lineWidth: 1)
    }

    /// Every strip cut into `count` horizontal slices with the strip's own map.
    static func sliced(_ pose: FigurePose, into count: Int) -> FigurePose {
        FigurePose(parts: pose.parts.map { part in
            PartPose(part: part.part, strips: part.strips.flatMap { strip in
                (0..<count).map { index in
                    let height: Double = strip.source.height / Double(count)
                    let source = RigRect(
                        x: strip.source.x, y: strip.source.y + height * Double(index), width: strip.source.width, height: height
                    )
                    return StripPose(source: source, transform: strip.transform)
                }
            })
        })
    }
}
#endif
