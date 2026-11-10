import CoreGraphics
import FigureRig
import Foundation
import ImageIO
import SwiftUI

/// The body the watercolor figure is drawn as (FigureRig's `FigureBody`; docs/handoffs/characters.md), with its images: the
/// environment's `sceneFigureBody`, nil for the reference figure (the illustrator's first PSD), which every build draws until the
/// choice of body is wired.
///
/// **The seam.** Which body a person sees is Roger's decision, being worked out (10 November 2026): the person picks the figure's
/// family (sex and look; onboarding, then Settings, the default from Health's biological sex) and the day's age level (`child`,
/// `middle` or `old`, a daily score against their own normal) picks the age. The wiring resolves those with
/// `resolved(family:age:catalog:)` (FigureRig's `FigureBodyCatalog`: the family's body at that age, its nearest painted age, or
/// the reference) and sets `.environment(\.sceneFigureBody, …)` above the figure; nothing else changes. Until then only the app's
/// DEBUG launch argument `-DVFigureBody <id>` sets one (`named(_:bundle:)`), for screenshots of a body on Home.
///
/// A body's images: `figure-part-<id>-<key>.png` (tools/watercolor-art/build_figure_parts.py), in SceneRendering's bundle for a
/// body that ships, in the app's own bundle for a TEST-ONLY body (its Debug configuration alone bundles them). The figure draws
/// a body only while every image of it is found (`isComplete`); otherwise the reference.
public struct SceneFigureBody: Sendable, Equatable {
    public let body: FigureBody
    /// Each image's file, by key (`FigureBody.imageKeys`).
    let images: [String: URL]

    /// `body` with its images found in `bundle`.
    public init(body: FigureBody, imagesIn bundle: Bundle) {
        self.body = body
        var images: [String: URL] = [:]
        for key in body.imageKeys {
            if let url = bundle.url(forResource: FigureBody.imageResource(body.id, key), withExtension: "png") { images[key] = url }
        }
        self.images = images
    }

    /// Whether every image of the body was found.
    public var isComplete: Bool { !body.isReference && images.count == body.imageKeys.count }

    /// A body that ships (FigureRig's `FigureBody.bundled`, its images in SceneRendering's bundle), or nil: the reference, an id
    /// that is not bundled, or a body whose images are not all there.
    public static func bundled(_ id: String) -> SceneFigureBody? {
        guard let body = FigureBody.bundled(id), !body.isReference else { return nil }
        let scene = SceneFigureBody(body: body, imagesIn: .module)
        return scene.isComplete ? scene : nil
    }

    /// The body `id`: one that ships, else its table and images in `bundle` (the app's DEBUG launch argument reads a TEST-ONLY
    /// body from the app's own bundle); nil when neither has it whole.
    public static func named(_ id: String, bundle: Bundle) -> SceneFigureBody? {
        if let shipped = bundled(id) { return shipped }
        guard let url = bundle.url(forResource: FigureBody.resourceName(id), withExtension: "json"),
              let body = try? FigureBody.load(contentsOf: url), !body.isReference
        else { return nil }
        let scene = SceneFigureBody(body: body, imagesIn: bundle)
        return scene.isComplete ? scene : nil
    }

    /// The body for a figure family and an age level (`FigureBodyCatalog.resolve(family:age:)`), or nil for the reference (drawn
    /// by default): what the wiring of the choice of body sets in the environment.
    public static func resolved(family: String, age: FigureAge, catalog: FigureBodyCatalog = .bundled) -> SceneFigureBody? {
        bundled(catalog.resolve(family: family, age: age).id)
    }

    public static func == (a: SceneFigureBody, b: SceneFigureBody) -> Bool { a.body === b.body && a.images == b.images }
}

/// The environment's figure body, nil by default: the reference figure.
struct SceneFigureBodyKey: EnvironmentKey {
    static let defaultValue: SceneFigureBody? = nil
}

extension EnvironmentValues {
    /// The body the watercolor figure below is drawn as (`SceneFigureBody`); nil, the reference figure.
    public var sceneFigureBody: SceneFigureBody? {
        get { self[SceneFigureBodyKey.self] }
        set { self[SceneFigureBodyKey.self] = newValue }
    }
}

/// A body's images as the figure draws them (`FigureDrawing`): each image, and where it lies in its own space
/// (`FigurePartArt.bodyImageRect`).
struct FigureBodyImageSet: Sendable {
    let images: [String: Image]
    let rects: [String: RigRect]
}

/// Each body's images, made once per body for the process's life, as the reference's part images are
/// (`WatercolorFigure.partImages`).
@MainActor
enum FigureBodyImages {
    private static var made: [(body: FigureBody, images: FigureBodyImageSet)] = []

    static func images(for scene: SceneFigureBody) -> FigureBodyImageSet {
        if let known = made.first(where: { $0.body === scene.body }) { return known.images }
        var images: [String: Image] = [:], rects: [String: RigRect] = [:]
        for (key, url) in scene.images {
            guard let box = scene.body.imageBox(key), let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
            images[key] = Image(decorative: cgImage, scale: 1).interpolation(.high).antialiased(true)
            rects[key] = FigurePartArt.bodyImageRect(box: box)
        }
        let result = FigureBodyImageSet(images: images, rects: rects)
        made.append((scene.body, result))
        return result
    }
}
