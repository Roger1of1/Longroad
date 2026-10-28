#if DEBUG
import FigureRig
import SceneEngine
import SwiftUI

// Checking the figure's parts (the parts lab, 28 October 2026): the PSD's drawn pose large, each strip's slice outlined in its own
// map (blue) and the ground point marked (red), beside the same pose cut into four slices per part, which must look the same
// with no seam between the slices. Then the figure on Home's hill in both appearances, and a reading figure with its book.

#Preview("Figure · rest pose and strip grid") {
    ScrollView(.horizontal) {
        HStack(alignment: .top, spacing: 16) {
            FigureStripGrid(title: "Rest pose: one strip per part", pose: RestPoseProvider.pose)
            FigureStripGrid(title: "Cut into four slices: no seams", pose: FigureStripGrid.sliced(RestPoseProvider.pose, into: 4))
        }
        .padding()
    }
    .background(SceneTheme.light.paper.color)
}

#Preview("Figure · on the hill, light and dark") {
    ScrollView {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(SlopeTier.allCases, id: \.self) { slope in
                HStack(spacing: 12) {
                    ScenePreviewCell(
                        title: SceneVocabulary.slopeWord(slope, language: .en),
                        parameters: SceneSamples.parameters(slope: slope, position: 0.6),
                        context: .widget(.systemMedium)
                    )
                    ScenePreviewCell(
                        title: SceneVocabulary.slopeWord(slope, language: .en),
                        parameters: SceneSamples.parameters(slope: slope, position: 0.6),
                        context: .widget(.systemMedium)
                    )
                    .environment(\.colorScheme, .dark)
                }
            }
            ScenePreviewCell(
                title: "Reading: the book in the far hand",
                parameters: SceneSamples.parameters(position: 0.4, posture: .reading),
                context: .widget(.systemMedium)
            )
        }
        .padding()
    }
}

/// The pose at 0.3 pt per PSD pixel with its strips outlined: for checking that the parts meet where the PSD has them.
struct FigureStripGrid: View {
    let title: String
    let pose: FigurePose

    private static let placement = FigurePlacement(origin: CGPoint(x: 200, y: 380), pointsPerUnit: 0.3)

    var body: some View {
        let drawing = FigureDrawing(pose: pose, images: WatercolorFigure.partImages(), placement: Self.placement, book: nil)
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
