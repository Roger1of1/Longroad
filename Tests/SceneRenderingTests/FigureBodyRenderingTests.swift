import FigureRig
import Foundation
import SceneEngine
import SwiftUI
import Testing
@testable import SceneRendering

/// Another body on the app screen (`SceneFigureBody`, `FigurePoseSources.source(for:)`; docs/handoffs/characters.md): its pose
/// source draws it in its own slots, its images lie where build_figure_parts.py cut them, and without one (Release) the figure is
/// the reference. The TEST-ONLY bodies are read from the repository (App/Debug/FigureBodies; tools/figure-rig/app-probe runs the
/// same checks off the Mac).
@Suite("Figure bodies")
struct FigureBodyRenderingTests {

    private static func request(posture: Posture = .walking, time: TimeInterval? = nil) -> FigurePoseRequest {
        FigurePoseRequest(parameters: SceneSamples.parameters(slope: .steady, bodyTier: 0, posture: posture), slopeDegrees: 5, time: time)
    }

    private static func testBody(_ id: String) throws -> FigureBody {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try FigureBody.load(contentsOf: root.appendingPathComponent("App/Debug/FigureBodies/figure-body-\(id).json"))
    }

    @Test("a body's image grid is the reference's rule: every part's image pixels and rect come out as the table has them")
    func imageGrid() {
        for part in FigurePart.allCases {
            let entry = FigurePartArt.entry(part)
            #expect(FigurePartArt.bodyImagePixels(box: entry.box) == entry.image, "\(part)")
            #expect(FigurePartArt.bodyImageRect(box: entry.box) == FigurePartArt.imageRect(part), "\(part)")
        }
    }

    @Test("the reference's source is Release's; another body's is its own, drawn in its own images, walking its own walk")
    func sources() throws {
        #expect(FigurePoseSources.source(for: .reference) as AnyObject === FigurePoseSources.current as AnyObject)
        let body = try Self.testBody("test_elder")
        let source = FigurePoseSources.source(for: body)
        #expect(source as AnyObject === FigurePoseSources.source(for: body) as AnyObject, "made once")
        let keys = Set(body.imageKeys)
        for (posture, time) in [(Posture.walking, 1_000.0), (.standing, 1_005.0), (.walking, nil as Double?)] {
            let pose = source.pose(for: Self.request(posture: posture, time: time))
            #expect(!pose.parts.isEmpty && pose.parts.allSatisfy { $0.image.map(keys.contains) ?? false }, "\(posture)")
        }
        let rig = try #require(source as? RigPoseSource)
        #expect(rig.walkParameters(for: Self.request()).gait == WalkGait.older)
        // The reference draws no named image.
        #expect(FigurePoseSources.current.pose(for: Self.request(time: nil)).parts.allSatisfy { $0.image == nil })
    }

    @Test("Release draws the reference: no body in the environment, the catalog resolves to the reference, a body without its images is not drawn")
    func release() throws {
        #expect(EnvironmentValues().sceneFigureBody == nil)
        for age in FigureAge.allCases {
            #expect(SceneFigureBody.resolved(family: FigureBodyCatalog.referenceFamily, age: age, catalog: .reference) == nil)
        }
        // The bundled catalog, which the wiring of the choice of body reads: the painted ages of the first family (the older man,
        // the grown-up), the reference for the others.
        let painted: [FigureAge: String] = [.old: "old", .middle: "middle"]
        for age in FigureAge.allCases {
            #expect(SceneFigureBody.resolved(family: FigureBodyCatalog.referenceFamily, age: age)?.body.id == painted[age], "\(age)")
        }
        #expect(SceneFigureBody.bundled("test_elder") == nil && SceneFigureBody.bundled("young") == nil)
        // The test runner's bundle has none of the elder's images: not whole, so not drawn.
        let elder = SceneFigureBody(body: try Self.testBody("test_elder"), imagesIn: .main)
        #expect(!elder.isComplete)
    }

    @Test("the older man ships whole: his table and every image in the bundles, his cane drawn, his calmer standing picks")
    func older() throws {
        let old = try #require(SceneFigureBody.bundled("old"))
        #expect(old.isComplete && old.body.age == "old" && old.body.imageKeys.contains("cane"))
        let source = try #require(FigurePoseSources.source(for: old.body) as? RigPoseSource)
        #expect(source.packs == FigurePoseSources.packs && source.cell(Self.request(posture: .standing, time: 2_000)).age == .old)
        #expect(source.triggers(for: Self.request(posture: .standing, time: 2_000))?.table(for: "standing")
                == FigurePacks.product.triggers(for: FigurePackCell(age: .old, energy: .steady))?.table(for: "standing"))
        let pose = source.pose(for: Self.request(posture: .standing, time: 2_000))
        #expect(pose.parts.contains { $0.image == "cane" })
    }

    @Test("the grown-up ships whole: his table and every image in the bundles, his coat's skirt drawn over the legs and under the pelvis, or right over it once seated")
    func grownUp() throws {
        let middle = try #require(SceneFigureBody.bundled("middle"))
        #expect(middle.isComplete && middle.body.age == "middle" && middle.body.imageKeys.contains("skirt"))
        #expect(SceneFigureBody.resolved(family: FigureBodyCatalog.referenceFamily, age: .middle, catalog: .bundled)?.body.id == "middle")
        let source = try #require(FigurePoseSources.source(for: middle.body) as? RigPoseSource)
        #expect(source.packs == FigurePoseSources.packs && source.cell(Self.request(posture: .standing, time: 2_000)).age == .middle)
        for posture in [Posture.walking, .standing, .resting] {
            let images = source.pose(for: Self.request(posture: posture, time: 2_000)).parts.compactMap(\.image)
            let skirt = try #require(images.firstIndex(of: "skirt"), "\(posture)")
            let pelvis = try #require(images.firstIndex(of: "pelvis"), "\(posture)")
            // (seated, the squeezed coat is drawn right over the hip part: no seam between them shows the trousers behind)
            #expect(images.firstIndex(of: "thigh_near")! < skirt && (skirt < pelvis || (posture == .resting && skirt == pelvis + 1)), "\(posture)")
        }
    }
}
